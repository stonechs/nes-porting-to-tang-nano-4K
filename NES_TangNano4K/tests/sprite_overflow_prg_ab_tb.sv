`timescale 1ns/1ps

module sprite_overflow_prg_ab_tb #(
  parameter integer WAIT_MODE = 0,
  parameter integer RESPONSE_USER_CYCLES = 42
);
  logic user_clk = 0;
  always #6.289308 user_clk = ~user_clk;

  logic divider_reset = 1;
  logic reset_request = 1;
  wire ppu_clk, reset_nes, run_nes;
  wire [15:0] sample;
  wire [5:0] color;
  wire joypad_strobe;
  wire [1:0] joypad_clock;
  wire [21:0] chr_linaddr;
  wire memory_read_cpu, memory_read_ppu, chr_write;
  wire [7:0] chr_from_ppu;
  wire [8:0] ppu_cycle, scanline;
  wire [15:0] addr;
  wire [21:0] prg_linaddr;
  wire [7:0] prg_din;
  wire prg_read, prg_write;
  wire [1:0] cpu_cycle_counter, dbgctr;
  wire [31:0] dbgadr;
  wire txs, hyperram_req, hyperram_we;
  wire [21:0] hyperram_addr;
  wire [7:0] hyperram_data;
  wire [15:0] sprite_pixel_count, oam_write_count;
  wire [1:0] render_enable;
  wire selected_sprite_seen;

  logic [7:0] prg_rom [0:16383];
  logic [7:0] cpu_ram [0:2047];
  logic [7:0] cpu_ram_q = 0;
  logic [7:0] hyper_data_q = 0;
  logic [7:0] hyper_pending_data = 0;
  logic [7:0] local_data_q = 0;
  logic host_ack = 0;
  logic host_pending = 0;
  logic [1:0] ack_sync = 0;
  logic [7:0] cpu_data_capture = 0;
  integer response_countdown = 0;
  integer ppu_wait_ticks = 0;
  integer prg_request_count = 0;
  logic first_status_seen = 0;
  logic [8:0] first_status_scanline = 0, first_status_cycle = 0;
  logic first_status_overflow = 0, first_status_cpu_bit = 0;
  logic [7:0] first_status_result = 0;

  NESClockGen clock_gen(
    .user_clk(user_clk), .divider_reset(divider_reset),
    .reset_request(reset_request), .ppu_clk(ppu_clk),
    .reset_nes(reset_nes), .run_nes(run_nes)
  );

  wire cpu_local = prg_linaddr[21:18] == 4'hE;
  wire [7:0] direct_prg_data = prg_rom[prg_linaddr[13:0]];
  wire [7:0] memory_din_cpu = cpu_local ? local_data_q :
                               ((WAIT_MODE != 0) ? cpu_data_capture : direct_prg_data);

  // Model the board's user-clock response and first-stage data capture. The
  // response payload comes from the same NROM bytes as the zero-wait path.
  always @(posedge user_clk) begin
    if (reset_nes) begin
      host_ack <= 0;
      host_pending <= 0;
      response_countdown <= 0;
      hyper_data_q <= 0;
      ack_sync <= 0;
      cpu_data_capture <= 0;
    end else begin
      ack_sync <= {ack_sync[0], host_ack};
      if (ack_sync[0]) cpu_data_capture <= hyper_data_q;

      if (!hyperram_req) host_ack <= 0;
      if ((WAIT_MODE != 0) && hyperram_req && !host_pending && !host_ack) begin
        host_pending <= 1;
        response_countdown <= RESPONSE_USER_CYCLES;
        hyper_pending_data <= prg_rom[hyperram_addr[13:0]];
        prg_request_count <= prg_request_count + 1;
      end else if (host_pending) begin
        if (response_countdown == 0) begin
          hyper_data_q <= hyper_pending_data;
          host_ack <= 1;
          host_pending <= 0;
        end else response_countdown <= response_countdown - 1;
      end

      if (cpu_local) begin
        if (prg_write) cpu_ram[prg_linaddr[10:0]] <= prg_din;
        local_data_q <= cpu_ram[prg_linaddr[10:0]];
      end
    end
  end

  NES #(.USE_LOGIC_MICROCODE(1), .USE_HYPERRAM_HANDSHAKE(WAIT_MODE)) dut(
    .clk(ppu_clk), .reset(reset_nes), .ce(run_nes), .ppu_frame_start(1'b0),
    .mapper_flags(32'h00008100), .sample(sample), .color(color),
    .joypad_strobe(joypad_strobe), .joypad_clock(joypad_clock),
    .joypad_data(2'b0), .audio_channels(5'b0),
    .chr_linaddr(chr_linaddr), .memory_read_cpu(memory_read_cpu),
    .memory_din_cpu(memory_din_cpu), .memory_read_ppu(memory_read_ppu),
    .memory_din_ppu(8'h00), .chr_write(chr_write), .chr_from_ppu(chr_from_ppu),
    .cycle(ppu_cycle), .scanline(scanline), .addr(addr),
    .prg_linaddr(prg_linaddr), .prg_din(prg_din),
    .prg_read(prg_read), .prg_write(prg_write),
    .cpu_cycle_counter(cpu_cycle_counter), .dbgadr(dbgadr), .dbgctr(dbgctr),
    .dbg_source(), .dbg_rom_data(), .dbg_ram_write(), .dbg_readback(),
    .txs(txs), .rxs(1'b1), .hyperram_ack(ack_sync[1]),
    .hyperram_req(hyperram_req), .hyperram_addr(hyperram_addr),
    .hyperram_data(hyperram_data), .hyperram_we(hyperram_we),
    .sprite_pixel_count(sprite_pixel_count), .ppu_render_enable(render_enable),
    .ppu_oam_write_count(oam_write_count), .ppu_selected_sprite_seen(selected_sprite_seen),
    .dbg_core_read(), .ppu_sprite0_hit(),
    .dbg_test_result(), .dbg_ppumask_last(), .dbg_ppumask_write_count(),
    .dbg_case_sprite_pixel_seen(), .dbg_case_bg_overlap_seen(),
    .dbg_case_sprite0_hit_seen(), .dbg_case_overflow_seen(),
    .dbg_status_read_seen(), .dbg_status_bit(), .dbg_eval_state(),
    .dbg_eval_oam_ptr(), .dbg_eval_scanline(), .dbg_eval_cycle(),
    .dbg_eval_ppu_status(), .dbg_eval_overflow_at_read()
  );

  always @(posedge ppu_clk) begin
    if (!reset_nes && run_nes && dut.hyperram_wait)
      ppu_wait_ticks <= ppu_wait_ticks + 1;
    if (!first_status_seen && dut.dbg_status_read_seen &&
        dut.dbg_test_result == 8'd2) begin
      first_status_seen <= 1;
      first_status_scanline <= dut.dbg_eval_scanline;
      first_status_cycle <= dut.dbg_eval_cycle;
      first_status_overflow <= dut.dbg_eval_overflow_at_read;
      first_status_cpu_bit <= dut.dbg_status_bit;
      first_status_result <= dut.dbg_test_result;
      $display("TRACE wait_mode=%0d response_user_cycles=%0d first_$2002 scanline=%0d cycle=%0d overflow=%0d cpu_bit5=%0d result=%0d wait_ticks=%0d requests=%0d",
        WAIT_MODE, RESPONSE_USER_CYCLES, dut.dbg_eval_scanline,
        dut.dbg_eval_cycle, dut.dbg_eval_overflow_at_read,
        dut.dbg_status_bit, dut.dbg_test_result, ppu_wait_ticks, prg_request_count);
      if (dut.dbg_eval_scanline >= 262 || dut.dbg_eval_cycle >= 341)
        $fatal(1, "invalid captured PPU coordinate");
      $finish;
    end
  end

  initial begin
    $readmemh("sprite_overflow_prg.hex", prg_rom);
    for (int i=0; i<2048; i++) cpu_ram[i]=0;
    repeat (8) @(posedge user_clk);
    @(negedge user_clk) divider_reset=0;
    repeat (12) @(posedge user_clk);
    reset_request=0;
  end

  initial begin
    #100ms;
    $fatal(1, "timeout: test did not read $2002 in case #2; result=%0d", dut.dbg_test_result);
  end
endmodule
