// Copyright (c) 2012-2013 Ludvig Strigeus
// This program is GPL Licensed. See COPYING for the full license.
`timescale 1ns / 1ps
// 4K resource-pruning trial: use JTAG ROM loading; remove UART ROM loading, SD and USB gamepad.
`define NES_4K_TRIM
// 4K video path: use nearest-neighbor pixel doubling instead of HQ2x.
`define NES_4K_SIMPLE_DOUBLER
// Remove HDMI audio packets and the audio sample clock/data path to free logic.
`define NES_4K_NO_AUDIO
`define NES_4K_JTAG_ROM
// Use the two board buttons as short/long NES controller presses.
`define NES_4K_MANUAL_BUTTONS
// Leave NES_4K_ENABLE_DIAGNOSTICS undefined in release builds. Define it in
// the compiler options to restore USER1 timing/stat snapshots and overlays.
// Leave NES_4K_HDMI_OUTPUT undefined: send DVI-compatible TMDS without HDMI packets.
`ifndef NES_4K_TRIM
`define UseSDCard
`define UseGamepad
`endif

module NES_TN4K(
        input 			clk27M,
        // VGA output vga_vo, output vga_ho, output vga_ro, output vga_go, output vga_bo,
        // HDMI
        output       	tmds_clk_n,
        output       	tmds_clk_p,
        output [2:0] 	tmds_d_n,
        output [2:0] 	tmds_d_p,
                // Tang Nano 4K integrated HyperRAM
        output wire [0:0] O_hpram_ck,
        output wire [0:0] O_hpram_ck_n,
        inout wire [0:0] IO_hpram_rwds,
        inout wire [7:0] IO_hpram_dq,
        output wire [0:0] O_hpram_reset_n,
        output wire [0:0] O_hpram_cs_n,
        // Debug.I/O
        input 			UART_RXD,
        output 			UART_TXD,
        input  [1:0]	BTN,
        output [5:0]	LED
        );

  // LED[0] is a board-visible heartbeat from the DVI pixel-clock domain; other LEDs stay inactive.
  // The two physical buttons are gameplay controls. Keep only PLL loss as a
  // system reset source; BTN[1] is no longer wired to reset the board.
  wire breset = ~pll_lock;
  wire reset  =  breset || ~ps_calib;
  wire [15:0] SW = 16'b1111111111111111;
  wire [9:0] vga_h, vga_v;
  wire vga_hsync0, vga_vsync0;
  wire [6:0] SSEG_CA; wire [7:0] SSEG_AN;
  wire SD_DAT0=1'b1; wire SD_CS, SD_SCK, SD_CMD;
  wire chr_write, prg_read, prg_write;
  wire ps_calib, clk_mctr, load_ready;

  wire clk       = clk_system;	// 18.75 MHz: HyperRAM user clock / 4 for BSRAM and control.
  reg [1:0] button_meta = 2'b11;
  reg [1:0] button_sync = 2'b11;
  always @(posedge clk) begin
    button_meta <= BTN;
    button_sync <= button_meta;
  end
  wire clk_pixel = clk27M;	// Sample transmitter: 720x480 DVI at 59.94 Hz.
  wire clk_dram  = clk_hyperram_phy; // 150MHz HyperRAM PHY clock
  wire clk_system, clk_25, clk_126, clk_hyperram_phy;	// TMDS serialization clock is five times the 27 MHz pixel clock.
  wire pll_lock1,pll_lock2;
  wire pll_lock = pll_lock1 && pll_lock2;
  wire display_pll_ready = pll_lock2;
  wire display_div_resetn = display_pll_ready;
  wire jtag_hold, jtag_rom_valid;
  wire [31:0] jtag_mapper_flags, jtag_wb_addr, jtag_wb_wdata, jtag_wb_rdata;
  wire [3:0] jtag_wb_sel;
  wire jtag_wb_we, jtag_wb_cyc, jtag_wb_ack, jtag_wb_error;
  wire jtag_prg_req, jtag_prg_we;
  wire [21:0] jtag_prg_addr;
  wire [7:0] jtag_prg_wdata, jtag_chr_wdata, jtag_chr_rdata;
  wire jtag_chr_we, jtag_chr_re;
  wire [12:0] jtag_chr_addr;
  wire dbg_access_probe_cpu_req;
  wire dbg_access_probe_cpu_advance;
  wire dbg_access_probe_response_ready;

`ifdef NES_4K_ENABLE_DIAGNOSTICS
  // Board-only diagnostic counters. Sample one in every eight CPU-owned
  // HyperRAM requests and count CPU advance opportunities missed before ACK.
  reg [2:0] access_probe_req_divider = 0;
  reg access_probe_pending = 0;
  reg access_probe_missed = 0;
  reg access_probe_ack_recorded = 0;
  reg [7:0] access_probe_ack_age = 0;
  reg [7:0] access_probe_sample_count = 0;
  reg [7:0] access_probe_first_ready_count = 0;
  reg [7:0] access_probe_missed_opportunities = 0;
  reg [7:0] access_probe_ack_min_ticks = 8'hff;
  reg [7:0] access_probe_ack_max_ticks = 0;
  reg [15:0] access_probe_ack_sum_ticks = 0;
  always @(posedge clk_nes or posedge breset) begin
    if (breset) begin
      access_probe_req_divider <= 0;
      access_probe_pending <= 0;
      access_probe_missed <= 0;
      access_probe_ack_recorded <= 0;
      access_probe_ack_age <= 0;
      access_probe_sample_count <= 0;
      access_probe_first_ready_count <= 0;
      access_probe_missed_opportunities <= 0;
      access_probe_ack_min_ticks <= 8'hff;
      access_probe_ack_max_ticks <= 0;
      access_probe_ack_sum_ticks <= 0;
    end else begin
      if (dbg_access_probe_cpu_req) begin
        access_probe_req_divider <= access_probe_req_divider + 1'b1;
        if (access_probe_req_divider == 3'b111 &&
            access_probe_sample_count < 8'd128 && !access_probe_pending) begin
          access_probe_sample_count <= access_probe_sample_count + 1'b1;
          access_probe_pending <= 1;
          access_probe_missed <= 0;
          access_probe_ack_recorded <= 0;
          access_probe_ack_age <= 0;
        end
      end

      if (access_probe_pending) begin
        if (!access_probe_ack_recorded) begin
          if (dbg_access_probe_response_ready) begin
            if (access_probe_ack_age + 1'b1 < access_probe_ack_min_ticks)
              access_probe_ack_min_ticks <= access_probe_ack_age + 1'b1;
            if (access_probe_ack_age + 1'b1 > access_probe_ack_max_ticks)
              access_probe_ack_max_ticks <= access_probe_ack_age + 1'b1;
            access_probe_ack_sum_ticks <= access_probe_ack_sum_ticks +
                                          access_probe_ack_age + 1'b1;
            access_probe_ack_recorded <= 1;
          end else if (access_probe_ack_age != 8'hff) begin
            access_probe_ack_age <= access_probe_ack_age + 1'b1;
          end
        end

        if (dbg_access_probe_cpu_advance && dbg_access_probe_response_ready) begin
          if (!access_probe_missed && access_probe_first_ready_count != 8'hff)
            access_probe_first_ready_count <= access_probe_first_ready_count + 1'b1;
          access_probe_pending <= 0;
          access_probe_missed <= 0;
        end else if (dbg_access_probe_cpu_advance) begin
          if (access_probe_missed_opportunities != 8'hff)
            access_probe_missed_opportunities <= access_probe_missed_opportunities + 1'b1;
          access_probe_missed <= 1;
        end
      end
    end
  end
`else
  wire [7:0] access_probe_sample_count = 8'b0;
  wire [7:0] access_probe_first_ready_count = 8'b0;
  wire [7:0] access_probe_missed_opportunities = 8'b0;
  wire [7:0] access_probe_ack_min_ticks = 8'b0;
  wire [7:0] access_probe_ack_max_ticks = 8'b0;
  wire [15:0] access_probe_ack_sum_ticks = 16'b0;
`endif

  GW_PLLVR cpuclk( .clkin(clk27M), .clkout(clk_hyperram_phy), .lock(pll_lock1) );
  reg [1:0] core_divider = 0;
  always @(posedge clk_mctr) begin if (breset) core_divider <= 0; else core_divider <= core_divider + 1'b1; end
  assign clk_system = core_divider[1];
  wire clk_nes, reset_nes, run_nes;
  // Declare frame state before it is used by NESClockGen.reset_request.
  reg [7:0] boot_frame = 0;
reg boot_ready = 0;
reg show_nes = 0;
  NESClockGen nes_clock_gen(
    .user_clk(clk_mctr),
    // Keep the PPU clock running once the board and memory are ready. The NES
    // core itself remains reset until show_nes is released at the HDMI frame
    // start; per-frame alignment never gates or restarts this divider.
    .divider_reset(breset || !load_ready || !ps_calib || !jtag_rom_valid || jtag_hold),
    .reset_request(reset || !load_ready || !ps_calib || !show_nes || !jtag_rom_valid || jtag_hold),
    .ppu_clk(clk_nes),
    .reset_nes(reset_nes),
    .run_nes(run_nes)
  );
  NES4K_DisplayPLL_V106 memclk( .clkin(clk27M), .clkout(clk_126), .clkoutd(), .lock(pll_lock2) );
  Gowin_CLKDIV  u_div_5( .clkout(clk_25),   .hclkin(clk_126), .resetn(display_div_resetn) );

    wire [3:0] vga_r, vga_g, vga_b;
	wire vdma_tvalid;
	wire vdma_tready;
	wire [24-1:0] vdma_tdata;	// SVO_BITS_PER_PIXEL = 24
	wire [0:0] vdma_tuser;
	wire [3:0] enc_tuser;
	wire hsync_ns,vsync_ns;
	wire hblnk;

    // ========================================================================
    // Audio
    // ========================================================================
`ifdef NES_4K_NO_AUDIO
`ifdef NES_4K_HDMI_OUTPUT
  // 25.2 MHz / 525 = 48 kHz. Alternate 262/263 pixel periods per
  // transition to produce the exact average without a wide phase accumulator.
  reg [8:0] hdmi_audio_div = 0;
  reg hdmi_audio_half_period = 0;
  reg clk_audio = 0;
  always @(posedge clk_pixel) begin
    if (hdmi_audio_div == (hdmi_audio_half_period ? 9'd262 : 9'd261)) begin
      hdmi_audio_div <= 0;
      hdmi_audio_half_period <= !hdmi_audio_half_period;
      clk_audio <= !clk_audio;
    end else begin
      hdmi_audio_div <= hdmi_audio_div + 1'b1;
    end
  end
  wire [15:0] audio_sample_word [1:0] = '{16'd0, 16'd0};
`else
  wire clk_audio = clk_pixel;
  wire [15:0] audio_sample_word [1:0] = '{16'd0, 16'd0};
`endif
`else
  logic clk_audio;		// 48.78KHz = 24.975/512; audio timing not retuned here.
  logic [8:0] audio_clk_div;
  always_comb clk_audio = audio_clk_div[8];
  always_ff @(posedge clk_pixel) begin
    if (reset) audio_clk_div <= 0;
    else       audio_clk_div <= audio_clk_div + 1;
  end

  logic [15:0] audio_sample_word [1:0] = '{16'd0, 16'd0};
  logic [12:0] tinterval;
  wire sound_on = (BTN[0] && tinterval[11]) || (~BTN[0] && tinterval[10]);
  always @(posedge clk_audio) begin
    tinterval <= tinterval + 1;
    audio_sample_word[0] <= sound_signal;
    audio_sample_word[1] <= sound_signal;
  end
`endif

logic [23:0] rgb = 24'd0;
logic [9:0] cx, cy, screen_start_x, screen_start_y, frame_width, frame_height, screen_width, screen_height;
`ifdef NES_4K_NO_AUDIO
`ifdef NES_4K_HDMI_OUTPUT
localparam bit HDMI_DVI_ONLY = 1'b0;
`else
localparam bit HDMI_DVI_ONLY = 1'b1;
`endif
`else
localparam bit HDMI_DVI_ONLY = 1'b0;
`endif
always @(posedge clk_pixel)
  rgb <= {cx == 0 ? ~8'd0 : 8'd0, cy == 0 ? ~8'd0 : 8'd0, cx == screen_width - 1'd1 || cy == screen_width - 1'd1 ? ~8'd0 : 8'd0};

// 640x480 @ 60Hz
wire [23:0] rgb_dd = {vga_r,4'h0,vga_g,4'h0,vga_b,4'h0};
`ifdef NES_4K_HDMI_TEST_PATTERN
wire [23:0] hdmi_rgb = 24'h00ff00;
wire hdmi_reset = 1'b0;
wire hdmi_hsync0 = 1'b0;
wire hdmi_vsync0 = 1'b0;
`else
always @(posedge clk_pixel) begin
  if (!boot_ready && sample_x == 719 && sample_y == 479) begin
    if (boot_frame == 239) boot_ready <= 1;
    else boot_frame <= boot_frame + 1'b1;
  end
  // Release the NES core on the same blanking-line edge that emits the PPU
  // frame event. The two-stage PPU reset release completes before the event
  // crosses FrameToggleSync and is consumed by ClockGen.
  if (reset || !load_ready || !ps_calib || !jtag_rom_valid || jtag_hold)
    show_nes <= 0;
  else if (boot_ready && sample_x == -11'sd65 && sample_y == -10'sd4)
    show_nes <= 1;
end
wire [23:0] boot_bars = sample_de ? (sample_x < 103 ? 24'hffffff : sample_x < 206 ? 24'hffff00 : sample_x < 309 ? 24'h00ffff : sample_x < 412 ? 24'h00ff00 : sample_x < 515 ? 24'hff00ff : sample_x < 618 ? 24'hff0000 : 24'h0000ff) : 24'h000000;
// Runtime diagnostics are intentionally excluded from the compact 4K build.
`ifndef NES_4K_ENABLE_DIAGNOSTICS
wire [23:0] hdmi_rgb = show_nes ? rgb_dd : boot_bars;
wire hdmi_reset = reset;
wire hdmi_hsync0 = vga_hsync0;
wire hdmi_vsync0 = vga_vsync0;
`endif
`ifdef NES_4K_ENABLE_DIAGNOSTICS
reg [15:0] cpu_addr_snapshot = 16'h0000;
reg [15:0] cpu_pc_snapshot = 16'h0000;
reg [8:0] scanline_snapshot = 9'h000;
reg [8:0] cycle_snapshot = 9'h000;
reg [5:0] runtime_flags_snapshot = 6'b0;
reg [7:0] runtime_ppumask_snapshot = 8'h00;
reg [1:0] runtime_render_enable_snapshot = 2'b00;
reg [14:0] runtime_cpu_commit_snapshot = 15'h0000;
reg [15:0] runtime_sprite_pixel_count_snapshot = 16'h0000;
`else
wire [15:0] cpu_addr_snapshot = 16'h0000;
wire [15:0] cpu_pc_snapshot = 16'h0000;
wire [8:0] scanline_snapshot = 9'h000;
wire [8:0] cycle_snapshot = 9'h000;
wire [5:0] runtime_flags_snapshot = 6'b0;
wire [7:0] runtime_ppumask_snapshot = 8'h00;
wire [1:0] runtime_render_enable_snapshot = 2'b00;
wire [14:0] runtime_cpu_commit_snapshot = 15'h0000;
wire [15:0] runtime_sprite_pixel_count_snapshot = 16'h0000;
`endif
reg [15:0] ram0f_trace_snapshot = 16'h0000;
reg diag_start_sent = 0;
reg diag_select_sent = 0;
reg [5:0] diag_start_delay = 0;
reg diag_button_probe_active = 0;
reg [1:0] diag_button_probe_kind = 0;
reg [2:0] diag_button_read_index = 0;
reg [7:0] diag_button_read_capture = 0;
reg diag_select_press_pending = 0;
reg diag_start_press_pending = 0;
reg diag_select_read_seen = 0, diag_start_read_seen = 0;
reg diag_select_read_shifted = 0, diag_start_read_shifted = 0;
`ifdef NES_4K_ENABLE_DIAGNOSTICS
reg [31:0] debug_bus_snapshot = 32'h0000_0000;
reg [31:0] debug_source_snapshot = 32'h0000_0000;
wire debug_oam_dma_match =
    (debug_bus_snapshot[7:0]   == debug_source_snapshot[7:0]) &&
    (debug_bus_snapshot[15:8]  == debug_source_snapshot[15:8]) &&
    (debug_bus_snapshot[23:16] == (debug_source_snapshot[23:16] & 8'hE3)) &&
    (debug_bus_snapshot[31:24] == debug_source_snapshot[31:24]);
`else
wire [31:0] debug_bus_snapshot = 32'h0000_0000;
wire [31:0] debug_source_snapshot = 32'h0000_0000;
`endif
reg [31:0] debug_hyper_raw_snapshot = 32'h0000_0000;
reg [31:0] debug_hyper_q_snapshot = 32'h0000_0000;
reg [31:0] debug_hyper_word_snapshot = 32'h0000_0000;
reg [31:0] debug_ram_write_snapshot = 32'h0000_0000;
reg [31:0] debug_readback_snapshot = 32'h0000_0000;
reg [41:0] debug_cpu_oam_y_snapshot = 42'h00000000000;
reg [41:0] debug_cpu_oam_dma_y_snapshot = 42'h00000000000;
reg [31:0] debug_hyper_raw = 0, debug_hyper_q = 0;
reg [3:0] debug_hyper_raw_seen = 0, debug_hyper_q_seen = 0;
wire [1:0] debug_hyper_offset = nes_hyper_addr[1:0] - 2'd3;
wire [21:0] dbg_nes_read_addr;
wire [31:0] dbg_nes_read_word;
wire [1:0] dbg_nes_read_lane;
wire dbg_nes_read_seen;
reg [21:0] last_hyper_cpu_addr = 22'h000000;
reg [7:0] last_hyper_cpu_data = 8'h00;
reg [21:0] last_hyper_addr_snapshot = 22'h000000;
reg [7:0] last_hyper_data_snapshot = 8'h00;
reg [7:0] debug_reset_vector_low = 0, debug_reset_vector_high = 0;
reg debug_reset_vector_low_seen = 0, debug_reset_vector_high_seen = 0;
reg debug_reset_vector_low_req = 0, debug_reset_vector_high_req = 0;
reg [7:0] debug_reset_vector_count = 0;
reg [14:0] debug_cpu_commit_snapshot = 0;
reg [14:0] debug_cpu_commit_pending = 0;
reg [31:0] debug_hyper_raw_pending = 0;
reg dbg_cpu_stats_toggle_meta = 0, dbg_cpu_stats_toggle_sync = 0;
reg dbg_cpu_stats_toggle_seen = 0;
wire dbg_cpu_stats_toggle;
reg [15:0] reset_vector_snapshot = 16'h0000;
reg [5:0] target_ppu_color = 0;
reg [5:0] target_color_meta = 0, target_color_sync = 0, target_color_snapshot = 0;
reg [3:0] sprite_probe_row_meta = 0, sprite_probe_row_sync = 0;
reg [1:0] ppu_reg_write_snapshot = 2'b00;
wire [15:0] sprite_pixel_count;
wire [1:0] ppu_render_enable;
wire [15:0] ppu_oam_write_count;
wire ppu_selected_sprite_seen;
wire ppu_sprite0_hit;
wire [7:0] dbg_test_result, dbg_ppumask_last;
wire [15:0] dbg_ppumask_write_count;
wire [15:0] dbg_ram0f_trace;
wire dbg_ram0f_seen;
wire dbg_case_sprite_pixel_seen, dbg_case_bg_overlap_seen, dbg_case_sprite0_hit_seen;
wire dbg_case_overflow_seen, dbg_status_read_seen, dbg_status_bit;
wire [1:0] dbg_eval_state;
wire [7:0] dbg_eval_oam_ptr;
wire [8:0] dbg_eval_scanline, dbg_eval_cycle;
wire dbg_eval_ppu_status;
wire dbg_eval_overflow_at_read;
wire ppu_sprite_in_target_window;
wire [3:0] ppu_sprite_probe_row;
reg [15:0] sprite_count_meta = 0, sprite_count_sync = 0, sprite_count_snapshot = 0;
reg [15:0] oam_write_meta = 0, oam_write_sync = 0, oam_write_snapshot = 0;
reg [1:0] render_enable_meta = 0, render_enable_sync = 0, render_enable_snapshot = 0;
reg selected_sprite_meta = 0, selected_sprite_sync = 0, selected_sprite_snapshot = 0;
reg target_sprite_meta = 0, target_sprite_sync = 0, target_sprite_snapshot = 0;
reg sprite0_hit_meta = 0, sprite0_hit_sync = 0, sprite0_hit_snapshot = 0;
reg [7:0] test_result_meta = 0, test_result_sync = 0, test_result_snapshot = 0;
reg [7:0] ppumask_meta = 0, ppumask_sync = 0, ppumask_snapshot = 0;
reg [1:0] ppu_reg_write_meta = 0, ppu_reg_write_sync = 0;
reg case_pixel_meta = 0, case_pixel_sync = 0, case_pixel_snapshot = 0;
reg case_overlap_meta = 0, case_overlap_sync = 0, case_overlap_snapshot = 0;
reg case_hit_meta = 0, case_hit_sync = 0, case_hit_snapshot = 0;
// USER1 runtime snapshots are only compiled into diagnostic builds.
`ifdef NES_4K_ENABLE_DIAGNOSTICS
always @(posedge clk_pixel) begin
  if (sample_x == -11'sd65 && sample_y == -10'sd1 &&
      load_ready && ps_calib && jtag_rom_valid && !jtag_hold) begin
    cpu_addr_snapshot <= cpu_addr;
    cpu_pc_snapshot <= cpu_pc;
    scanline_snapshot <= scanline;
    cycle_snapshot <= cycle;
    runtime_flags_snapshot <= {ps_calib, load_ready, jtag_rom_valid,
                               show_nes, reset_nes, run_nes};
    runtime_ppumask_snapshot <= dbg_ppumask_last;
    runtime_render_enable_snapshot <= ppu_render_enable;
    runtime_cpu_commit_snapshot <= dbg_cpu_commit_count;
    runtime_sprite_pixel_count_snapshot <= sprite_pixel_count;
  end
end
`endif
`ifdef NES_4K_ENABLE_DIAGNOSTICS
// Sample the PPU's palette color before it enters Simple2x's dual-clock line
// buffer. This can be correlated with the captured HDMI pixel at x≈50,y≈474.
always @(posedge clk_nes) begin
  if (reset_nes)
    target_ppu_color <= 0;
  else if (run_nes && scanline == 9'd237 && cycle == 9'd18)
    target_ppu_color <= color;
end
always @(posedge clk) begin
  if (reset) begin
    last_hyper_cpu_addr <= 0;
    last_hyper_cpu_data <= 0;
    debug_reset_vector_low <= 0;
    debug_reset_vector_high <= 0;
    debug_reset_vector_low_seen <= 0;
    debug_reset_vector_high_seen <= 0;
    debug_reset_vector_low_req <= 0;
    debug_reset_vector_high_req <= 0;
    debug_reset_vector_count <= 0;
    debug_hyper_raw <= 0;
    debug_hyper_q <= 0;
    debug_hyper_raw_seen <= 0;
    debug_hyper_q_seen <= 0;
  end else begin
    if (nes_hyper_req && !jtag_prg_req) begin
      if (nes_hyper_addr == 22'h003ffc) debug_reset_vector_low_req <= 1;
      if (nes_hyper_addr == 22'h003ffd) debug_reset_vector_high_req <= 1;
    end
    if (cart_cpu_ack_history[0] && nes_hyper_req && !jtag_prg_req) begin
      last_hyper_cpu_addr <= nes_hyper_addr;
      last_hyper_cpu_data <= mem_din_cpu_hyper;
      if (nes_hyper_addr == 22'h003ffc) begin
        debug_reset_vector_low <= mem_din_cpu_hyper;
        debug_reset_vector_low_seen <= 1;
      end
      if (nes_hyper_addr == 22'h003ffd) begin
        debug_reset_vector_high <= mem_din_cpu_hyper;
        debug_reset_vector_high_seen <= 1;
      end
      if (nes_hyper_addr == 22'h003ffc && debug_reset_vector_count != 8'hff)
        debug_reset_vector_count <= debug_reset_vector_count + 1'b1;
    end
    if (cart_cpu_ack_history[0] && nes_hyper_req && !jtag_prg_req &&
        nes_hyper_addr >= 22'h00213F && nes_hyper_addr <= 22'h002142 &&
        !debug_hyper_raw_seen[debug_hyper_offset]) begin
      debug_hyper_raw[debug_hyper_offset*8 +: 8] <= mem_din_cpu_hyper;
      debug_hyper_raw_seen[debug_hyper_offset] <= 1;
    end
    if (cart_cpu_ack_history[1] && nes_hyper_req && !jtag_prg_req &&
        nes_hyper_addr >= 22'h00213F && nes_hyper_addr <= 22'h002142 &&
        !debug_hyper_q_seen[debug_hyper_offset]) begin
      debug_hyper_q[debug_hyper_offset*8 +: 8] <= mem_din_cpu_q;
      debug_hyper_q_seen[debug_hyper_offset] <= 1;
    end
  end
end
always @(posedge clk_pixel) begin
  // Synchronize the frame event directly into the display domain. The NES
  // counters remain stable for a full PPU frame after the toggle, so sample
  // the entire multi-bit bundle only after the two-flop event synchronizer.
  dbg_cpu_stats_toggle_meta <= dbg_cpu_stats_toggle;
  dbg_cpu_stats_toggle_sync <= dbg_cpu_stats_toggle_meta;
  if (dbg_cpu_stats_toggle_sync != dbg_cpu_stats_toggle_seen) begin
    dbg_cpu_stats_toggle_seen <= dbg_cpu_stats_toggle_sync;
    debug_cpu_commit_pending <= dbg_cpu_commit_count;
    debug_hyper_raw_pending <= dbg_rom_data;
  end
  target_color_meta <= target_ppu_color;
  target_color_sync <= target_color_meta;
  sprite_probe_row_meta <= ppu_sprite_probe_row;
  sprite_probe_row_sync <= sprite_probe_row_meta;
  sprite_count_meta <= sprite_pixel_count;
  sprite_count_sync <= sprite_count_meta;
  oam_write_meta <= ppu_oam_write_count;
  oam_write_sync <= oam_write_meta;
  render_enable_meta <= ppu_render_enable;
  render_enable_sync <= render_enable_meta;
  selected_sprite_meta <= ppu_selected_sprite_seen;
  selected_sprite_sync <= selected_sprite_meta;
  target_sprite_meta <= ppu_sprite_in_target_window;
  target_sprite_sync <= target_sprite_meta;
  sprite0_hit_meta <= ppu_sprite0_hit;
  sprite0_hit_sync <= sprite0_hit_meta;
  test_result_meta <= dbg_test_result;
  test_result_sync <= test_result_meta;
  ppumask_meta <= dbg_ppumask_last;
  ppumask_sync <= ppumask_meta;
  ppu_reg_write_meta <= dbgctr;
  ppu_reg_write_sync <= ppu_reg_write_meta;
  case_pixel_meta <= dbg_case_overflow_seen;
  case_pixel_sync <= case_pixel_meta;
  case_overlap_meta <= dbg_status_read_seen;
  case_overlap_sync <= case_overlap_meta;
  case_hit_meta <= dbg_status_bit;
  case_hit_sync <= case_hit_meta;
  // PPU frame-start phase measured in the actual HDMI pixel-clock domain.
  // scanline[8] falls when the PPU wraps from pre-render line 511 to line 0.
  if (doubler_sync) begin
    ram0f_trace_snapshot <= dbg_ram0f_trace;
  end
  if (sample_x == -11'sd65 && sample_y == -10'sd1) begin
    // Publish the coherent CPU statistics bundle only at the HDMI frame
    // boundary, so every row/pixel in one captured video frame sees one PPU
    // frame's counters instead of a mid-scan update.
    debug_cpu_commit_snapshot <= debug_cpu_commit_pending;
    debug_hyper_raw_snapshot <= debug_hyper_raw_pending;
    target_color_snapshot <= target_color_sync;
    debug_cpu_oam_y_snapshot <= dbg_cpu_oam_y_trace;
    // Keep the exported DMA rows coherent. The live source/destination probe
    // changes during a transfer, so only publish all of them after the DMA
    // completion flag is set; otherwise a video-frame snapshot can pair the
    // new CPU write tag with the previous DMA tuple.
    if (dbg_ram_write[28]) begin
      debug_bus_snapshot <= dbgadr;
      debug_source_snapshot <= dbg_source;
      debug_hyper_q_snapshot <= dbg_core_read;
      debug_hyper_word_snapshot <= dbg_nes_read_word;
      debug_ram_write_snapshot <= dbg_ram_write;
      debug_readback_snapshot <= dbg_readback;
      debug_cpu_oam_dma_y_snapshot <= dbg_cpu_oam_dma_y_trace;
    end
    last_hyper_addr_snapshot <= last_hyper_cpu_addr;
    last_hyper_data_snapshot <= last_hyper_cpu_data;
    reset_vector_snapshot <= {debug_reset_vector_high, debug_reset_vector_low};
    ppu_reg_write_snapshot <= ppu_reg_write_sync;
    sprite_count_snapshot <= sprite_count_sync;
    oam_write_snapshot <= oam_write_sync;
    render_enable_snapshot <= render_enable_sync;
    selected_sprite_snapshot <= selected_sprite_sync;
    target_sprite_snapshot <= target_sprite_sync;
    sprite0_hit_snapshot <= sprite0_hit_sync;
    test_result_snapshot <= test_result_sync;
    ppumask_snapshot <= ppumask_sync;
    case_pixel_snapshot <= case_pixel_sync;
    case_overlap_snapshot <= case_overlap_sync;
    case_hit_snapshot <= case_hit_sync;
  end
end
`ifdef NES_4K_SPRITE_DIAGNOSTIC
wire marker_window = sample_x >= 0 && sample_x < 32 && sample_y >= 0 && sample_y < 32;
`else
wire marker_window = 1'b0;
`endif
// Diagnostic rows: startup/CPU state and PPU register-write evidence.
// Each bit is two pixels wide.
wire [3:0] diag_row = sample_y[5:1];
wire [15:0] diag_row_data = diag_row == 0 ? {sprite0_hit_snapshot, target_sprite_snapshot,
                            render_enable_snapshot, show_nes, reset_nes, load_ready,
                            ps_calib, jtag_rom_valid, run_nes, diag_start_sent, 5'b0} :
                            diag_row == 1 ? {1'b0, debug_readback_snapshot[22],
                                             debug_readback_snapshot[13:8],
                                             debug_readback_snapshot[7:0]} :
                            diag_row == 2 ? debug_source_snapshot[15:0] :
                            diag_row == 3 ? debug_source_snapshot[31:16] :
                            diag_row == 4 ? debug_bus_snapshot[15:0] :
                            diag_row == 5 ? debug_bus_snapshot[31:16] :
                            diag_row == 6 ? {8'b0, ppumask_snapshot} :
                            diag_row == 7 ? {1'b0, debug_cpu_commit_snapshot} :
                            diag_row == 8 ? debug_cpu_oam_y_snapshot[15:0] :
                            diag_row == 9 ? debug_cpu_oam_y_snapshot[31:16] :
                            diag_row == 10 ? {6'b0, debug_cpu_oam_y_snapshot[41:32]} :
                            diag_row == 11 ? debug_cpu_oam_dma_y_snapshot[15:0] :
                            diag_row == 12 ? debug_cpu_oam_dma_y_snapshot[31:16] :
                            diag_row == 13 ? {6'b0, debug_cpu_oam_dma_y_snapshot[41:32]} :
                            diag_row == 14 ? debug_hyper_raw_snapshot[15:0] :
                            diag_row == 15 ? debug_hyper_raw_snapshot[31:16] : 16'h0000;
wire [3:0] diag_bit_index = sample_x[4:1];
wire diag_bit = diag_row_data[15 - diag_bit_index];
wire [23:0] debug_status_rgb = diag_bit ? 24'h00ff00 : 24'hff0000;
wire [23:0] hdmi_rgb = marker_window ? debug_status_rgb :
                       (show_nes ? rgb_dd : boot_bars);
wire hdmi_reset = reset;
wire hdmi_hsync0 = vga_hsync0;
wire hdmi_vsync0 = vga_vsync0;
`endif
`endif
wire signed [10:0] sample_x;
wire signed [9:0] sample_y;
wire sample_de;
wire doubler_sync;
wire raster_sync = (sample_x == -11'sd65) && (sample_y == 10'sd0);
assign cx = sample_x[9:0];
assign cy = sample_y[9:0];
hdmi_tx sample_tx(.pixelClock(clk_pixel), .serialClock(clk_126),
.redByte(hdmi_rgb[23:16]), .greenByte(hdmi_rgb[15:8]), .blueByte(hdmi_rgb[7:0]),
.inActiveDisplay(sample_de), .hSync(), .vSync(), .hPosCounter(sample_x), .vPosCounter(sample_y),
.tmds_clk_p(tmds_clk_p), .tmds_clk_n(tmds_clk_n), .tmds_data_p(tmds_d_p), .tmds_data_n(tmds_d_n));
  wire [14:0] doubler_pixel;
  wire doubler_sync_nes, hvlnk, vblnk;
  FramePulseSync frame_sync_cdc(
    .dst_clk(clk_pixel), .reset(reset),
    .async_level(~scanline[8]), .dst_pulse(doubler_sync));
  wire ppu_frame_start;
  wire ppu_frame_line_start;
  FrameToggleSync hdmi_frame_start_cdc(
    .src_clk(clk_pixel), .dst_clk(clk_nes), .reset(reset),
    // Start four HDMI rows before active video. At the /14 PPU clock this
    // gives one pre-render row and completes visible row 0 at HDMI row 0,
    // without allowing row 1 to replace it before the duplicated row-1 read.
    .src_pulse((sample_x == -11'sd65) && (sample_y == -10'sd4)),
    .dst_pulse(ppu_frame_start));
  wire [9:0] vga_hcounter;
  wire [10:0] doubler_x;
  // next_pixel_x is look-ahead; hcounter 63 corresponds to the next line's x=0.
  wire read_line_start = (vga_hcounter == 63);
  wire [9:0] vga_vcounter, vga_ch, vga_cv;

  VgaDriver vga(
    .clk(clk), .clk_pixel(clk_pixel), .cx(cx),
    .vga_ch(vga_ch), .vga_cv(vga_cv), .vga_h(vga_h), .vga_v(vga_v),
    .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b),
    .vga_hcounter(vga_hcounter), .vga_vcounter(vga_vcounter),
    .next_pixel_x(doubler_x), .hblnk(hblnk), .vblnk(vblnk),
    .pixel(doubler_pixel), .sync(raster_sync),
    .hsync0(vga_hsync0), .vsync0(vga_vsync0),
    .border(1'b0));

  // ROM contents are loaded through JTAG USER1. The UART ROM loader and its
  // HyperRAM write queue are removed from this 4K build.
  wire [21:0] prg_linaddr;
  wire [31:0] mapper_flags = jtag_mapper_flags;
  wire load_done = jtag_rom_valid;
  wire cart_cpu_ack;
  wire [7:0] cart_cpu_req_rdata;
  wire [31:0] cart_cpu_req_word;
  wire [3:0] cart_cpu_req_word_mask;
  // Keep an ACK history for diagnostics and the delayed comparison sample.
  // This is not on the CPU read-data/ACK path.
  reg [1:0] cart_cpu_ack_history;
  assign load_ready = load_done && !jtag_hold && !jtag_wb_cyc;
  assign LED = load_ready ? 6'b111110 : 6'b111111;
  always @(posedge clk) begin
    cart_cpu_ack_history <= {cart_cpu_ack_history[0], cart_cpu_ack};
    if (breset) begin
      cart_cpu_ack_history <= 0;
    end
  end

  // NES Palette -> RGB332 conversion
  //reg [14:0] pallut[0:63];
  //initial $readmemh("nes_palette.txt", pallut);
  reg [0:63][14:0] pallut = {
	15'h3def,15'h7c00,15'h5c00,15'h5ca8,15'h4012,15'h1015,15'h0055,15'h0051,15'h00ca,15'h01e0,15'h01a0,15'h0160,15'h2d00,15'h0000,15'h0000,15'h0000,
	15'h5ef7,15'h7de0,15'h7d60,15'h7d0d,15'h641b,15'h2c1c,15'h00ff,15'h097c,15'h01f5,15'h02e0,15'h02a0,15'h22a0,15'h4620,15'h0000,15'h0000,15'h0000,
	15'h7fff,15'h7ee7,15'h7e2d,15'h7df3,15'h7dff,15'h4d7f,15'h2dff,15'h229f,15'h02ff,15'h0ff7,15'h2b6b,15'h4feb,15'h6fa0,15'h3def,15'h0000,15'h0000,
	15'h7fff,15'h7f94,15'h7ef7,15'h7efb,15'h7eff,15'h629f,15'h5b5e,15'h579f,15'h3f7f,15'h3ffb,15'h5ff7,15'h6ff7,15'h7fe0,15'h7f7f,15'h0000,15'h0000};

  // LED Display
  reg [31:0] led_value;
  reg [7:0] led_enable;
  LedDriver led_driver(clk, led_value, led_enable, SSEG_CA, SSEG_AN);

  wire [8:0] cycle;
  wire [8:0] scanline;
  wire [15:0] sample;
  wire [5:0] color;
  wire joypad_strobe;
  wire [1:0] joypad_clock;
  wire [7:0] virtual_pad_state;
  wire mem_read_cpu, mem_read_ppu;
  wire mem_write;
  reg prg_read_seen = 0, ppu_read_seen = 0;
  reg [7:0] cpu_addr_change_count = 0;
  reg [15:0] cpu_addr_previous = 16'h0000;
  always @(posedge clk_nes) begin
    if (reset_nes) begin
      prg_read_seen <= 0;
      ppu_read_seen <= 0;
      cpu_addr_previous <= 16'h0000;
      cpu_addr_change_count <= 0;
    end
    else begin
      if (prg_read) prg_read_seen <= 1;
      if (mem_read_ppu) ppu_read_seen <= 1;
      if (cpu_addr != cpu_addr_previous && cpu_addr_change_count != 8'hff)
        cpu_addr_change_count <= cpu_addr_change_count + 1'b1;
      cpu_addr_previous <= cpu_addr;
    end
  end
  wire [7:0] mem_din_cpu, mem_din_cpu_hyper;
  reg [7:0] mem_din_cpu_q;
  // The controller registers the returned HyperRAM byte on the same
  // user_clk edge as raw ACK. Feed that register directly to the NES so the
  // byte consumed when raw ACK releases the CPU is the matching response.
  // mem_din_cpu_q remains only as a delayed diagnostic sample below.
  assign mem_din_cpu = mem_din_cpu_hyper;
  always @(posedge clk) begin
    if (reset) mem_din_cpu_q <= 0;
    // Preserve the old delayed sample for diagnostics; it is not on the CPU
    // data path because raw ACK is the CPU transaction handshake.
    else if (cart_cpu_ack_history[0]) mem_din_cpu_q <= mem_din_cpu_hyper;
  end
  wire [7:0] mem_din_ppu;
  wire [7:0] chr_dout;
  wire [7:0] joypad_bits, joypad_bits2;
  wire [1:0] last_joypad_clock;
  localparam [17:0] BUTTON_TICK_LAST = 18'd187499; // 10 ms at clk_system = 18.75 MHz; used only for long-press timing.
  reg [17:0] button_tick_divider = 0;
  wire button_tick = (button_tick_divider == BUTTON_TICK_LAST);
  wire [1:0] button_pressed_sync = ~button_sync; // BTN pins have pull-ups; pressed is low.
  reg [1:0] button_pressed = 2'b00;
  reg [1:0] button_long_sent = 2'b00;
  reg [6:0] button_hold_ticks0 = 7'd0;
  reg [6:0] button_hold_ticks1 = 7'd0;
  reg [7:0] button_event_bits = 8'h00;
  reg joypad_strobe_previous = 1'b0;

  // Follow the synchronized button level immediately; do not filter contact
  // bounce. Short actions are emitted on release, while long actions are
  // emitted after about 1 second and suppress the short action. Events remain
  // latched until the NES strobes the controller and begins shifting its snapshot.
  always @(posedge clk) begin
    if (reset) begin
      button_tick_divider <= 0;
      button_pressed <= 2'b00;
      button_long_sent <= 2'b00;
      button_hold_ticks0 <= 0;
      button_hold_ticks1 <= 0;
      button_event_bits <= 0;
      joypad_strobe_previous <= 0;
    end else begin
      joypad_strobe_previous <= joypad_strobe;
      if (button_tick) button_tick_divider <= 0;
      else button_tick_divider <= button_tick_divider + 1'b1;

      if (joypad_strobe_previous && !joypad_strobe)
        button_event_bits <= 8'h00;

      if (button_pressed_sync[0] != button_pressed[0]) begin
        button_pressed[0] <= button_pressed_sync[0];
        if (button_pressed_sync[0]) begin
          button_hold_ticks0 <= 0;
          button_long_sent[0] <= 0;
        end else begin
          button_hold_ticks0 <= 0;
          if (!button_long_sent[0]) button_event_bits[0] <= 1'b1; // BTN[0] short = A.
          button_long_sent[0] <= 0;
        end
      end

      if (button_pressed_sync[1] != button_pressed[1]) begin
        button_pressed[1] <= button_pressed_sync[1];
        if (button_pressed_sync[1]) begin
          button_hold_ticks1 <= 0;
          button_long_sent[1] <= 0;
        end else begin
          button_hold_ticks1 <= 0;
          if (!button_long_sent[1]) button_event_bits[1] <= 1'b1; // BTN[1] short = B.
          button_long_sent[1] <= 0;
        end
      end

      if (button_tick) begin
        if (button_pressed[0] && button_pressed_sync[0] && !button_long_sent[0]) begin
          if (button_hold_ticks0 == 7'd99) begin
            button_hold_ticks0 <= 7'd100;
            button_long_sent[0] <= 1'b1;
            button_event_bits[2] <= 1'b1; // BTN[0] long = Select.
          end else begin
            button_hold_ticks0 <= button_hold_ticks0 + 1'b1;
          end
        end
        if (button_pressed[1] && button_pressed_sync[1] && !button_long_sent[1]) begin
          if (button_hold_ticks1 == 7'd99) begin
            button_hold_ticks1 <= 7'd100;
            button_long_sent[1] <= 1'b1;
            button_event_bits[3] <= 1'b1; // BTN[1] long = Start.
          end else begin
            button_hold_ticks1 <= button_hold_ticks1 + 1'b1;
          end
        end
      end
    end
  end

  // Diagnostic-only delayed SELECT then START presses: let the menu process
  // its player-count selection before starting the game.
  wire [31:0] dbgadr;
  wire [1:0] dbgctr;
  wire [31:0] dbg_source;
  wire [31:0] dbg_rom_data;
  wire [31:0] dbg_ram_write;
  wire [31:0] dbg_readback;
  wire [41:0] dbg_cpu_oam_y_trace;
  wire [41:0] dbg_cpu_oam_dma_y_trace;
  assign dbg_cpu_oam_y_trace = 42'b0;
  assign dbg_cpu_oam_dma_y_trace = 42'b0;
  wire dbg_oam_dma_start;
  wire [7:0] dbg_oam_dma_page;
  wire [14:0] dbg_cpu_commit_count;
  wire dbg_ppu_frame_start = run_nes && (scanline == 9'd0) && (cycle == 9'd0);
  wire [31:0] dbg_core_read;
  wire [1:0] cpu_cycle_counter; ////
  wire [21:0] chr_linaddr;
  wire [7:0]  prg_din;
  wire [15:0] cpu_addr;
  wire [15:0] cpu_pc;

  always @(posedge clk) begin
    if (reset) begin
      diag_start_sent <= 0;
      diag_select_sent <= 0;
      diag_start_delay <= 0;
      diag_button_probe_active <= 0;
      diag_button_probe_kind <= 0;
      diag_button_read_index <= 0;
      diag_button_read_capture <= 0;
      diag_select_press_pending <= 0;
      diag_start_press_pending <= 0;
      diag_select_read_seen <= 0;
      diag_start_read_seen <= 0;
      diag_select_read_shifted <= 0;
      diag_start_read_shifted <= 0;
    end else begin
      if (joypad_strobe) begin
`ifndef NES_4K_MANUAL_BUTTONS
        if (!diag_select_sent && show_nes && diag_start_delay == 6'd59) begin
          diag_select_press_pending <= 1;
          diag_button_probe_active <= 1;
          diag_button_probe_kind <= 1;
          diag_button_read_index <= 0;
          diag_button_read_capture <= 0;
        end else if (diag_select_sent && !diag_start_sent && show_nes &&
                     diag_start_delay == 6'd59) begin
          diag_start_press_pending <= 1;
          diag_button_probe_active <= 1;
          diag_button_probe_kind <= 2;
          diag_button_read_index <= 0;
          diag_button_read_capture <= 0;
        end
        if (show_nes && !diag_start_sent) begin
          if (!diag_select_sent && diag_start_delay == 6'd59) begin
            diag_select_sent <= 1;
            // Give the game time to process Select and settle the player
            // count before issuing the one-shot Start press.
            diag_start_delay <= 0;
          end else if (diag_select_sent && diag_start_delay == 6'd59)
            diag_start_sent <= 1;
          else
            diag_start_delay <= diag_start_delay + 1'b1;
        end
`endif
      end
      if (diag_button_probe_active && !joypad_clock[0] && last_joypad_clock[0]) begin
        diag_button_read_capture[diag_button_read_index] <= joypad_bits[0];
        if (diag_button_probe_kind == 1 && diag_button_read_index == 1)
          diag_select_read_shifted <= joypad_bits[0];
        if (diag_button_probe_kind == 1 && diag_button_read_index == 2)
          diag_select_read_seen <= joypad_bits[0];
        if (diag_button_probe_kind == 2 && diag_button_read_index == 2)
          diag_start_read_shifted <= joypad_bits[0];
        if (diag_button_probe_kind == 2 && diag_button_read_index == 3)
          diag_start_read_seen <= joypad_bits[0];
        if (diag_button_read_index == 7) begin
          diag_button_probe_active <= 0;
          if (diag_button_probe_kind == 1)
            diag_select_press_pending <= 0;
          else if (diag_button_probe_kind == 2)
            diag_start_press_pending <= 0;
        end else
          diag_button_read_index <= diag_button_read_index + 1'b1;
      end
    end
  end

`ifdef NES_4K_TRIM
  wire [31:0] core_mapper_flags = {mapper_flags[31:8], 8'h00}; // Mapper 0 only.
`else
  wire [31:0] core_mapper_flags = mapper_flags;
`endif
  wire nes_hyper_req;
  wire [21:0] nes_hyper_addr;
  wire [7:0] nes_hyper_data;
  wire nes_hyper_we;
NES #(.USE_LOGIC_MICROCODE(1), .USE_HYPERRAM_HANDSHAKE(1),
       .USE_CPU_PRG_WORD_CACHE(1), .BG_TILE_PROBE(0),
       .SPRITE_MAP_PROBE(0), .BG_TILE_ROW_PROBE(0), .SPRITE_WINDOW_PROBE(0),
       .SPRITE_FRAME_COUNT_PROBE(0)) nes(clk_nes, reset_nes, run_nes,
          core_mapper_flags,
          sample, color,
          joypad_strobe, joypad_clock, {joypad_bits2[0], joypad_bits[0]},
`ifdef NES_4K_TRIM
          5'b00000, // Mute APU output; keep its bus/status behavior for now.
`else
          SW[4:0],
`endif
          chr_linaddr,
          mem_read_cpu, mem_din_cpu,
          mem_read_ppu, mem_din_ppu,
          chr_write, chr_dout,
          cycle, scanline,
          cpu_addr,
          prg_linaddr, prg_din, prg_read, prg_write,
          cpu_cycle_counter,
          dbgadr, dbgctr, dbg_source, dbg_rom_data, dbg_ram_write, dbg_readback,
          UART_TXD, UART_RXD,
          cart_cpu_ack, nes_hyper_req, nes_hyper_addr, nes_hyper_data, nes_hyper_we,
          sprite_pixel_count, ppu_render_enable, ppu_oam_write_count,
          ppu_selected_sprite_seen, dbg_core_read, ppu_sprite0_hit,
          dbg_test_result, dbg_ppumask_last, dbg_ppumask_write_count,
          dbg_ram0f_trace, dbg_ram0f_seen,
          dbg_case_sprite_pixel_seen, dbg_case_bg_overlap_seen,
          dbg_case_sprite0_hit_seen, dbg_case_overflow_seen,
          dbg_status_read_seen, dbg_status_bit, dbg_eval_state,
          dbg_eval_oam_ptr, dbg_eval_scanline, dbg_eval_cycle,
          dbg_eval_ppu_status, dbg_eval_overflow_at_read,
         ppu_sprite_in_target_window, ppu_sprite_probe_row,
         dbg_cpu_oam_y_trace, dbg_cpu_oam_dma_y_trace, dbg_oam_dma_start,
         dbg_oam_dma_page, dbg_cpu_commit_count, dbg_cpu_stats_toggle,
         cart_cpu_req_word, cart_cpu_req_word_mask,
         dbg_access_probe_cpu_req, dbg_access_probe_cpu_advance,
       dbg_access_probe_response_ready,
       ppu_frame_start, ppu_frame_line_start, cpu_pc );

  // Single-port HyperRAM memory controller
  wire [23:0] cart_cpu_addr = {2'b00, prg_linaddr};
  wire [23:0] ppu_addr = {2'b00, chr_linaddr};
  wire [7:0] ppu_din = chr_dout;
  wire [7:0] cart_cpu_din = prg_din;
  wire cart_cpu_we = prg_write;
  wire ppu_write = chr_write;
  wire cart_cpu_req = jtag_prg_req || nes_hyper_req;
  wire [21:0] cart_cpu_req_addr = jtag_prg_req ? jtag_prg_addr : nes_hyper_addr;
  wire [7:0] cart_cpu_req_data = jtag_prg_req ? jtag_prg_wdata : nes_hyper_data;
  wire cart_cpu_req_we = jtag_prg_req ? jtag_prg_we : nes_hyper_we;

  gw_jtag_user1_word_loader #(.MEM_BYTES(32'h00012020), .WORD_ADDR_WIDTH(16), .USE_SYSCLK_TCK(1), .USER1_LOOPBACK(0), .DEBUG_ADDR(0)) jtag_rom_loader(
    .i_sys_clk(clk), .i_rst(breset), .tck_pad_i(1'b0), .tms_pad_i(1'b0), .tdi_pad_i(1'b0), .tdo_pad_o(),
    .o_wb_adr(jtag_wb_addr), .o_wb_dat(jtag_wb_wdata), .o_wb_sel(jtag_wb_sel), .o_wb_we(jtag_wb_we), .o_wb_cyc(jtag_wb_cyc),
    .i_wb_rdt(jtag_wb_rdata), .i_wb_ack(jtag_wb_ack), .i_wb_error(jtag_wb_error),
    .o_serv_hold(jtag_hold), .o_pad_state(virtual_pad_state), .o_status());
  // The shipping image keeps USER1 ROM loading and virtual-pad commands but
  // omits optional USER1 diagnostics unless explicitly enabled at compile time.
`ifdef NES_4K_ENABLE_DIAGNOSTICS
  localparam ENABLE_USER1_DIAGNOSTICS = 1;
`else
  localparam ENABLE_USER1_DIAGNOSTICS = 0;
`endif
  NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(ENABLE_USER1_DIAGNOSTICS)) jtag_rom_bridge(
    .clk(clk), .reset(breset), .wb_cyc(jtag_wb_cyc), .wb_we(jtag_wb_we), .wb_addr(jtag_wb_addr), .wb_wdata(jtag_wb_wdata),
    .wb_rdata(jtag_wb_rdata), .wb_ack(jtag_wb_ack), .wb_error(jtag_wb_error),
    .prg_req(jtag_prg_req), .prg_addr(jtag_prg_addr), .prg_wdata(jtag_prg_wdata), .prg_we(jtag_prg_we),
    .prg_ack_async(cart_cpu_ack), .prg_rdata_async(cart_cpu_req_rdata),
    .chr_we(jtag_chr_we), .chr_re(jtag_chr_re), .chr_addr(jtag_chr_addr), .chr_wdata(jtag_chr_wdata), .chr_rdata(jtag_chr_rdata),
    .mapper_flags(jtag_mapper_flags), .rom_valid(jtag_rom_valid),
    .probe_sample_count(access_probe_sample_count),
    .probe_first_ready_count(access_probe_first_ready_count),
    .probe_missed_opportunities(access_probe_missed_opportunities),
    .probe_ack_min_ticks(access_probe_ack_min_ticks),
    .probe_ack_max_ticks(access_probe_ack_max_ticks),
    .probe_ack_sum_ticks(access_probe_ack_sum_ticks),
    .diag_cpu_pc(cpu_pc_snapshot), .diag_cpu_addr(cpu_addr_snapshot),
    .diag_scanline(scanline_snapshot), .diag_cycle(cycle_snapshot),
    .diag_ppumask(runtime_ppumask_snapshot),
    .diag_render_enable(runtime_render_enable_snapshot),
    .diag_cpu_commit(runtime_cpu_commit_snapshot),
    .diag_sprite_pixel_count(runtime_sprite_pixel_count_snapshot),
    .diag_runtime_flags(runtime_flags_snapshot));
 NES4KMemoryController memory(clk, clk27M, cycle,
         mem_read_cpu, mem_read_ppu, ppu_write, ppu_addr, ppu_din,
         mem_din_cpu_hyper, mem_din_ppu, cart_cpu_addr, cart_cpu_din, cart_cpu_we, cart_cpu_req,
         reset, breset, clk_dram, pll_lock,
         cart_cpu_req_addr, cart_cpu_req_data, cart_cpu_req_we, cart_cpu_ack, cart_cpu_req_rdata,
         jtag_chr_we, jtag_chr_re, jtag_chr_addr, jtag_chr_wdata, jtag_chr_rdata,
         ps_calib, clk_mctr,
         O_hpram_ck, O_hpram_ck_n, IO_hpram_rwds, IO_hpram_dq,
         O_hpram_reset_n, O_hpram_cs_n,
         1'b0, , , , , 1'b0, 1'b0, 8'b0, , ,
         cart_cpu_req_word, cart_cpu_req_word_mask, clk_nes);
  /*
  reg ramfail;
  always @(posedge clk) begin
    if (load_reset)
      ramfail <= 0;
    else
      ramfail <= ram_busy && load_write || ramfail;
  end
*/
  wire [14:0] pixel_in = pallut[color];
`ifdef NES_4K_SIMPLE_DOUBLER
  Simple2x simple2x(clk_nes, clk_pixel, pixel_in,
            ppu_frame_line_start, // reset writer at visible line 0 after pre-render fetch
            (cycle[8:3] == 42), // reset_line
            doubler_x,
            read_line_start,
            doubler_sync_nes,
            doubler_pixel);
`else
  Hq2x hq2x(clk_nes, clk_pixel, pixel_in, SW[5],
            scanline[8],        // reset_frame
            (cycle[8:3] == 42), // reset_line
            doubler_x[9:0],     // legacy 2x path coordinate
            doubler_sync_nes,   // new frame has just started
            doubler_pixel);     // pixel is outputted
`endif

`ifndef NES_4K_NO_AUDIO
  wire [15:0] sound_signal = {sample[15] ^ 1'b1, sample[14:0]};
//  wire [15:0] sound_signal_fir;
//  wire sample_now_fir;
//  FirFilter fir(clk, sound_signal, sound_signal_fir, sample_now_fir);
  // Display mapper info on screen
  always @(posedge clk) begin
    led_enable <= 255;
    led_value <= sound_signal;
  end
`else
  always @(posedge clk) begin
    led_enable <= 255;
    led_value <= 0;
  end
`endif

//  reg [7:0] sound_ctr;
//  always @(posedge clk)
//    sound_ctr <= sound_ctr + 1;
//  wire sound_load = /*SW[6] ? sample_now_fir : */(sound_ctr == 0);
//  SoundDriver sound_driver(clk,
//      /*SW[6] ? sound_signal_fir : */sound_signal,
//      sound_load,
//      sound_load,
//      AUD_MCLK, AUD_LRCK, AUD_SCK, AUD_SDIN, DACout);
   //

	//-----------------------------
	// SD-CARD Reader
	//-----------------------------
	reg  sdrun = 0;
	reg  sdrd;
	reg  [7:0]  sdohld;
`ifdef UseSDCard
	reg  [2:0]  rseq,aseq,aseqc;
	reg  		sdwr,sdcbsy,sdinitd;
	reg  [23:0] sdadr;
	reg  [2:0]  sdra;
	reg  [7:0]  sdin,sdout;
	wire [7:0]  sdout;
	reg  [9:0]  sdbbcnt;

	reg  [7:0]  ineshd [0:7];
	wire [15:0] sdsecdl = {3'b000,{ineshd[4],1'b0} + {1'b0,ineshd[5]},4'h1};	// x512byte
	reg  [15:0] sdsecct;

	wire clk_spi = clk;	// 21.6MHz
always @(posedge reset or posedge clk_spi) begin
	if(reset) begin
		rseq <= 3'h0; aseq <= 3'h0;	sdcbsy <= 0;
		sdadr <= 0; sdra <= 3'b000; sdrd <= 0; sdwr <= 0;
		sdinitd <= 0; sdrun <= 0; ineshd[4] <= 8'hff; sdsecct <= 0;
	end else begin
		if(sdinit) sdinitd <= 1;
		if(sdsecdl>=sdsecct) begin
			if(~sdinit && ~sdcbsy && sdinitd) begin
				sdsecct <= sdsecct + 1; sdcbsy <= 1; sdrun <= 1; aseq <= 1;
			end
		end else sdrun <= 0;
		//
		case(rseq)
			3'h1: begin sdbbcnt <= -1; sdcbsy <= 1; rseq <= 3'h2; end
			3'h2: if(sdbkbsy && !sdinit) rseq <= 3'h3; // INIT & BLOCK Not.Busy
			3'h3: begin sdra <= 3'b000; sdrd <= 1'b0; sdbbcnt <= sdbbcnt + 1; rseq <= 3'h4; end
			3'h4: if(sdbbcnt[9:0]==10'h200) begin
					if(!sdbkbsy) begin sdcbsy <= 0; rseq <= 0; sdadr <= sdadr + 23'd1; end // Read(512B).End
				  end else
					if(sdrdrdy) begin
						sdohld <= sdout; sdrd <= 1; rseq <= 3'h3;
						if(sdsecct==1 && sdbbcnt<6) ineshd[sdbbcnt[2:0]] <= sdout;
						//if(sdsecct==sdsecdl && sdbbcnt>=16) sdrun <= 0;
					end
		endcase;
		//
		case(aseq)
			3'h1: begin sdra <= 3'b010; aseqc <= 3'h0; aseq <= 3'h2; end
			3'h2: begin  aseq <= 3'h3; end
			3'h3: begin
					case(aseqc)
						3'h0: begin sdcbsy <= 1; sdra <= 3'b010; sdin <= sdadr[ 7: 0]; end
						3'h1: begin sdra <= 3'b011; sdin <= sdadr[15: 8]; end
						3'h2: begin sdra <= 3'b100; sdin <= sdadr[23:16]; end
						3'h3: begin sdra <= 3'b001; sdin <= 8'h00; end
						default: ;
					endcase
					aseq <= 3'h4;
				end
			3'h4: begin sdwr <= 1'b1; aseq <= 3'h5; end
			3'h5: begin
					sdwr <= 1'b0; aseqc <= aseqc + 3'h1;
					if(aseqc<3'h3) aseq <= 3'h2;
					else           aseq <= 3'h7; // Address Set.End
				end
			3'h7: begin rseq <= 1; aseq <= 3'h0; end
			default: ;
		endcase

	end
end

// regAddr dataOut   n_rd(Rise)   n_wr(Rise)
//  000    <= sdout  Data.Read    Data.Write
//  001    <= status              Start.Read(0)/Write(1)  0/1=DataIn/Out
//  010 - 100 Block.Adr SDHC(7:0-15:8-23:16) SDSC(16:9-24:17-31:25)
//	status(7) <= '1' tx empty  status(6) <= '0' rx ready
//	status(5) <= block_busy;   status(4) <= init_busy;
	wire [7:0]  stout;
	wire sdinit  = stout[4];
	wire sdbkbsy = stout[5];
	wire sdrdrdy = stout[6];
sd_controller	sd1 (
	.clk(clk_spi), .n_reset(!reset), .regAddr(sdra),
	.n_wr(!sdwr), .n_rd(!sdrd),
	.dataIn(sdin), .dataOut(sdout), .status(stout),
	.sdCS(SD_CS), .sdMOSI(SD_CMD), .sdMISO(SD_DAT0), .sdSCLK(SD_SCK),
	.driveLED()
);
`endif

	//-----------------------------
	// USB_KB
	//-----------------------------
	wire [7:0] btn_nes;
	wire       conerr;
`ifdef UseGamepad
	wire usbclk = uclko; // 125.875MHz/10.5=11.988MHz
	reg  [3:0] uclkct;
	reg        uclkcta, uclko;
	always @(posedge clk_126) begin
		if(uclkct<={3'b100,uclkcta}) uclkct <= uclkct + 1;
		else begin uclkct <=0; uclkcta <= ~uclkcta; end
		if(uclkct>=5) uclko <= 1;
		else          uclko <= 0;
	end

	ukp2nes ukp2nes(
		.usbclk(usbclk),		// 12MHz
		.usbrst_n(~reset),		// reset
		.usb_dm(usb_dm),
		.usb_dp(usb_dp),
		.btn_nes(btn_nes),
		.conerr(conerr) );
`else
  assign btn_nes = button_event_bits;
  assign conerr = 1'b0;
`endif

  wire [7:0] controller1_live_buttons;
`ifdef NES_4K_MANUAL_BUTTONS
  assign controller1_live_buttons = btn_nes | virtual_pad_state;
`else
  assign controller1_live_buttons = btn_nes | virtual_pad_state |
      (diag_select_press_pending ? 8'h04 : 8'h00) |
      (diag_start_press_pending ? 8'h08 : 8'h00) |
      ((!diag_select_sent && show_nes &&
        diag_start_delay == 6'd59) ? 8'h04 : 8'h00) |
      ((diag_select_sent && !diag_start_sent && show_nes &&
        diag_start_delay == 6'd59) ? 8'h08 : 8'h00);
`endif

  NES4KJoypadPort joypad_port(
      .clk(clk), .reset(reset), .joypad_strobe(joypad_strobe),
      .joypad_clock(joypad_clock), .controller1_buttons(controller1_live_buttons),
      .joypad_bits(joypad_bits), .joypad_bits2(joypad_bits2),
      .last_joypad_clock(last_joypad_clock));
endmodule



//`include "encoder_serializer.v"

//RGB888
//720x480@59.94Hz, 858x525 incl blanking, TODO make generalized parameters later?
//Timings defined by CEA-861, handy calculator: https://tomverbeure.github.io/video_timings_calculator

module hdmi_tx #(
//tweak parameters to get custom resolutions, get parameters from the calculator linked above
				horizontalResolution = 720,
				verticalResolution = 480,

				horizontalFrontPorch = 16,
				horizontalSyncPulse = 62,
				horizontalBackPorch = 60,

				verticalFrontPorch = 9,
				verticalSyncPulse = 6,
				verticalBackPorch = 30
				)(
                   input pixelClock,
                   input serialClock, //5x pixel clock
                   output wire inActiveDisplay,
				   output wire hSync,
				   output wire vSync,

                   input [7:0] redByte,
                   input [7:0] greenByte,
                   input [7:0] blueByte,



				//one bit extra because of signed coordinates
                   output reg signed[$clog2(horizontalResolution):0] hPosCounter, //default is 11-bit wide
                   output reg signed[$clog2(verticalResolution):0] vPosCounter, //default is 10-bit wide

                   output tmds_clk_p,
                   output tmds_clk_n,
//Three transition-minimized (8b10b) differential signaling data channels, 2x the serialClock (10x the pixelClock)
                   output [2:0] tmds_data_p,
                   output [2:0] tmds_data_n
              );
    // horizontal timings
    localparam signed H_START  = 0 - horizontalFrontPorch - horizontalSyncPulse - horizontalBackPorch; // horizontal start
    localparam signed HSYNC_START = H_START + horizontalFrontPorch;    // sync start
    localparam signed HSYNC_END = HSYNC_START + horizontalSyncPulse;  // sync end
    localparam signed HACTIVE_START = 0;                           // active start
    localparam signed HACTIVE_END = horizontalResolution - 1;      // active end

    // vertical timings
    localparam signed V_START  = 0 - verticalFrontPorch - verticalSyncPulse - verticalBackPorch; // vertical start
    localparam signed VSYNC_START = V_START + verticalFrontPorch;     // sync start
    localparam signed VSYNC_END = VSYNC_START + verticalSyncPulse;  // sync end
    localparam signed VACTIVE_START = 0;                           // active start
    localparam signed VACTIVE_END = verticalResolution - 1;      // active end
    assign inActiveDisplay = (hPosCounter >= HACTIVE_START && hPosCounter <= HACTIVE_END)
						&& (vPosCounter >= VACTIVE_START && vPosCounter <= VACTIVE_END);


    assign hSync = (hPosCounter > HSYNC_START) && (hPosCounter <= HSYNC_END);
    assign vSync = (vPosCounter > VSYNC_START) && (vPosCounter <= VSYNC_END);
    //assign hSync = (hPosCounter >= (720 + 16)) && (hPosCounter <= (858 - 60));
    //assign vSync = (vPosCounter >= (480 + 9)) && (vPosCounter <= (525 - 30));


    //Control bus "CTL" as defined in the DVI/HDMI spec {CTL3, CTL2, CTL1, CTL0}
    reg[3:0] CTL;

    wire [2:0] tmds_buff;

    synchronous_encoder_serializer blue_tmds(
        .tmdsChannelNumber(2'd0),
        .pixelComponent(blueByte),
        .controlBus({vSync, hSync}),
        .DE(inActiveDisplay),
        .pixelClock(pixelClock),
        .encoderSerialClock(serialClock),
        .tmdsSerialOut(tmds_buff[0])
    );

    synchronous_encoder_serializer green_tmds(
        .tmdsChannelNumber(2'd1),
        .pixelComponent(greenByte),
        .controlBus(CTL[1:0]),
        .DE(inActiveDisplay),
        .pixelClock(pixelClock),
        .encoderSerialClock(serialClock),
        .tmdsSerialOut(tmds_buff[1])
    );

    synchronous_encoder_serializer red_tmds(
        .tmdsChannelNumber(2'd2),
        .pixelComponent(redByte),
        .controlBus(CTL[3:2]),
        .DE(inActiveDisplay),
        .pixelClock(pixelClock),
        .encoderSerialClock(serialClock),
        .tmdsSerialOut(tmds_buff[2])
    );

	//rederive pixel clock from serial clock by recreating the waveform
	//this helps resynchronize the tmds data stream and tmds clock channel
	wire pClock;
	OSER10 pclock_serializer(
        .Q(pClock),
        .D0(1'b1),
        .D1(1'b1),
        .D2(1'b1),
        .D3(1'b1),
        .D4(1'b1),
        .D5(1'b0),
        .D6(1'b0),
        .D7(1'b0),
        .D8(1'b0),
        .D9(1'b0),
        .PCLK(pixelClock),
        .FCLK(serialClock)
    );
    defparam pclock_serializer.GSREN = "false";
    defparam pclock_serializer.LSREN = "false";


    TLVDS_OBUF clockLVDS(
        .I(pClock),
        .O(tmds_clk_p),
        .OB(tmds_clk_n)
    );

    genvar channelNum;
    generate
        for(channelNum = 0; channelNum <= 2; channelNum = channelNum + 1)
        begin: tlvds_buffer_gen
            TLVDS_OBUF tlvds_inst (
                .I(tmds_buff[channelNum]),
                .O(tmds_data_p[channelNum]),
                .OB(tmds_data_n[channelNum])
            );
        end
    endgenerate

    initial begin
        CTL <= 4'b0;
        hPosCounter <= H_START;
        vPosCounter <= V_START;
    end

    always@(posedge pixelClock) begin
        if (hPosCounter == HACTIVE_END) begin
            hPosCounter <= H_START;
            vPosCounter <= (vPosCounter == VACTIVE_END) ? V_START : vPosCounter + 1;
        end else begin
            hPosCounter <= hPosCounter + 1;
        end
    end
endmodule
module synchronous_encoder_serializer(input [1:0] tmdsChannelNumber,
 input [7:0] pixelComponent, input [1:0] controlBus, input DE,
 input pixelClock, input encoderSerialClock, output tmdsSerialOut);
wire [9:0] encoded;
tmds_channel encoder(.clk_pixel(pixelClock), .video_data(pixelComponent),
 .data_island_data(4'd0), .control_data(controlBus), .mode(DE ? 3'd1 : 3'd0), .tmds(encoded));
OSER10 serializer(.Q(tmdsSerialOut), .D0(encoded[0]), .D1(encoded[1]),
 .D2(encoded[2]), .D3(encoded[3]), .D4(encoded[4]), .D5(encoded[5]),
 .D6(encoded[6]), .D7(encoded[7]), .D8(encoded[8]), .D9(encoded[9]),
 .PCLK(pixelClock), .FCLK(encoderSerialClock));
defparam serializer.GSREN = "false";
defparam serializer.LSREN = "false";
endmodule
module num_of_ones(input wire[7:0] onesFrom,
                   output wire[3:0] result);
    wire [3:0] nibbleSum1;
    wire [3:0] nibbleSum2;

    assign nibbleSum1 = onesFrom[3] + onesFrom[2] +
                         onesFrom[1] + onesFrom[0];
    assign nibbleSum2 = onesFrom[7] + onesFrom[6] +
                         onesFrom[5] + onesFrom[4];

    assign result = nibbleSum1 + nibbleSum2;
endmodule
