// Copyright (c) 2012-2013 Ludvig Strigeus
// This program is GPL Licensed. See COPYING for the full license.

//`include "cpu.v"
//`include "apu.v"
//`include "ppu.v"
//`include "mmu.v"

// Sprite DMA Works as follows.
// When the CPU writes to $4014 DMA is initiated ASAP.
// DMA runs for 512 cycles, the first cycle it reads from address
// xx00 - xxFF, into a latch, and the second cycle it writes to $2004.

// Facts:
// 1) Sprite DMA always does reads on even cycles and writes on odd cycles.
// 2) There are 1-2 cycles of cpu_read=1 after cpu_read=0 until Sprite DMA starts (pause_cpu=1, aout_enable=0)
// 3) Sprite DMA reads the address value on the last clock of cpu_read=0

/*

=== DMC State Machine ===

// 
if (dmc_state == 0 && dmc_trigger && cpu_read && !odd_cycle) dmc_state <= 1;
if (dmc_state == 1) dmc_state <= (spr_state[1] ? 3 : 2);
pause_cpu = dmc_state[1] && cpu_read;
if (dmc_state == 2 && cpu_read && !odd_cycle) dmc_state <= 3;
aout_enable = (dmc_state == 3 && !odd_cycle)
dmc_ack     = (dmc_state == 3 && !odd_cycle)
read        = 1
if (dmc_state == 3 && !odd_cycle) dmc_state <= 0;

== Sprite State Machine ==
if (sprite_trigger) { sprite_dma_addr <= data_from_cpu; spr_state <= 1; }
pause_cpu = spr_state[0] && cpu_read;
if (spr_state == 1 && cpu_read && odd_cycle) spr_state <= 3;
if (spr_state == 3 && !odd_cycle) { if (dmc_state == 3) spr_state <= 1; else DO_READ; }
if (spr_state == 3 && odd_cycle) { DO_WRITE; }


// 4) If DMC interrupts Sprite, then it runs on the even cycle, and the odd cycle will be idle (pause_cpu=1, aout_enable=0)
// 5) When DMC triggers && interrupts CPU, there will be 2-3 cycles (pause_cpu=1, aout_enable=0) before DMC DMA starts.
*/


module DmaController(input clk, input ce, input reset,
                     input odd_cycle,               // Current cycle even or odd?
                     input sprite_trigger,          // Sprite DMA trigger?
                     input dmc_trigger,             // DMC DMA trigger?
                     input cpu_read,                // CPU is in a read cycle?
                     input [7:0] data_from_cpu,     // Data written by CPU?
                     input [7:0] data_from_ram,     // Data read from RAM?
                     input [15:0] dmc_dma_addr,     // DMC DMA Address
                     output [15:0] aout,            // Address to access
                     output aout_enable,            // DMA controller wants bus control
                     output read,                   // 1 = read, 0 = write
                     output [7:0] data_to_ram,      // Value to write to RAM
                     output dmc_ack,                // ACK the DMC DMA
                     output pause_cpu,              // CPU is paused
                     output reg [15:0] sprite_dma_addr);
  reg dmc_state;
  reg [1:0] spr_state;
  reg [7:0] sprite_dma_lastval;
  wire [8:0] new_sprite_dma_addr = sprite_dma_addr[7:0] + 8'h01;
  always @(posedge clk) if (reset) begin
    dmc_state <= 0;
    spr_state <= 0;    
    sprite_dma_lastval <= 0;
    sprite_dma_addr <= 0;
  end else if (ce) begin
    if (dmc_state == 0 && dmc_trigger && cpu_read && !odd_cycle) dmc_state <= 1;
    if (dmc_state == 1 && !odd_cycle) dmc_state <= 0;
    
    if (sprite_trigger) begin sprite_dma_addr <= {data_from_cpu, 8'h00}; spr_state <= 1; end
    if (spr_state == 1 && cpu_read && odd_cycle) spr_state <= 3;
    if (spr_state[1] && !odd_cycle && dmc_state == 1) spr_state <= 1;
    if (spr_state[1] && odd_cycle) sprite_dma_addr[7:0] <= new_sprite_dma_addr[7:0];
    if (spr_state[1] && odd_cycle && new_sprite_dma_addr[8]) spr_state <= 0;
    if (spr_state[1]) sprite_dma_lastval <= data_from_ram;
  end
  assign pause_cpu = (spr_state[0] || dmc_trigger) && cpu_read;
  assign dmc_ack   = (dmc_state == 1 && !odd_cycle);
  assign aout_enable = dmc_ack || spr_state[1];
  assign read = !odd_cycle;
  assign data_to_ram = sprite_dma_lastval;
  assign aout = dmc_ack ? dmc_dma_addr : !odd_cycle ? sprite_dma_addr : 16'h2004;
endmodule

// Multiplexes accesses by the PPU and the PRG into a single memory, used for both
// ROM and internal memory.
// PPU has priority, its read/write will be honored asap, while the CPU's reads
// will happen only every second cycle when the PPU is idle.
// Data read by PPU will be available on the next clock cycle.
// Data read by CPU will be available within at most 2 clock cycles.

module MemoryMultiplex(input clk, input ce,
                       input [21:0] prg_addr, input prg_read, input prg_write, input [7:0] prg_din,
                       input [21:0] chr_addr, input chr_read, input chr_write, input [7:0] chr_din,
                       // Access signals for the SRAM.
                       output [21:0] memory_addr,   // address to access
                       output memory_read_cpu,      // read into CPU latch
                       output memory_read_ppu,      // read into PPU latch
                       output memory_write,         // is a write operation
                       output [7:0] memory_dout);
  reg saved_prg_read, saved_prg_write;
  assign memory_addr = (chr_read || chr_write) ? chr_addr : prg_addr;
  assign memory_write = (chr_read || chr_write) ? chr_write : saved_prg_write;
  assign memory_read_ppu = chr_read;
  assign memory_read_cpu = !(chr_read || chr_write) && (prg_read || saved_prg_read);
  assign memory_dout = chr_write ? chr_din : prg_din;
  always @(posedge clk) if (ce) begin
    if (chr_read || chr_write) begin
      saved_prg_read <= prg_read || saved_prg_read;
      saved_prg_write <= prg_write || saved_prg_write;
    end else begin
      saved_prg_read <= 0;
      saved_prg_write <= prg_write;
    end
  end
endmodule


module NES #(parameter USE_LOGIC_MICROCODE = 0, parameter USE_HYPERRAM_HANDSHAKE = 0,
            parameter USE_CPU_PRG_WORD_CACHE = 0,
            parameter BG_TILE_PROBE = 0, parameter SPRITE_MAP_PROBE = 0,
            parameter BG_TILE_ROW_PROBE = 0, parameter SPRITE_WINDOW_PROBE = 0,
            parameter [8:0] SPRITE_WINDOW_START_Y = 9'd118,
            parameter [8:0] SPRITE_WINDOW_START_X = 9'd60,
            parameter SPRITE_WINDOW_ROW_ROTATE = 1,
            parameter [3:0] SPRITE_WINDOW_FIXED_ROW = 4'd8,
            parameter SPRITE_FRAME_COUNT_PROBE = 0, parameter ENABLE_DMC = 1,
            parameter ENABLE_UART = 1, parameter ENABLE_APU = 1, parameter SHARE_OAM_TND = 0)(input clk, input reset, input ce,
           input [31:0] mapper_flags,
           output [15:0] sample, // sample generated from APU
           output [5:0] color,  // pixel generated from PPU
           output joypad_strobe,// Set to 1 to strobe joypads. Then set to zero to keep the value.
           output [1:0] joypad_clock, // Set to 1 for each joypad to clock it.
           input [1:0] joypad_data, // Data for each joypad.
           input [4:0] audio_channels, // Enabled audio channels

           
           // Access signals for the SRAM.
           output [21:0] chr_linaddr,   // address to access
           output memory_read_cpu,      // read into CPU latch
           input [7:0] memory_din_cpu,  // next cycle, contents of latch A (CPU's data)
           output memory_read_ppu,      // read into CPU latch
           input [7:0] memory_din_ppu,  // next cycle, contents of latch B (PPU's data)
           output chr_write,	        // is a write operation
           output [7:0] chr_from_ppu,   //memory_dout,
           
           output [8:0] cycle,
           output [8:0] scanline,

           output [15:0] addr,			// cpu/dma.addr
           output [21:0] prg_linaddr,	// psr_maddr
           output [7:0] prg_din,
           output prg_read,
           output prg_write,
           output reg [1:0] cpu_cycle_counter,
           output reg [31:0] dbgadr,
           output [1:0] dbgctr,
           output reg [31:0] dbg_source,
           output reg [31:0] dbg_rom_data,
           output reg [31:0] dbg_ram_write,
           output reg [31:0] dbg_readback,

           output txs,
           input  rxs,
           input hyperram_ack,
           output reg hyperram_req,
           output reg [21:0] hyperram_addr,
           output reg [7:0] hyperram_data,
           output reg hyperram_we,
           output [15:0] sprite_pixel_count,
           output [1:0] ppu_render_enable,
           output [15:0] ppu_oam_write_count,
           output ppu_selected_sprite_seen,
           output reg [31:0] dbg_core_read,
           output ppu_sprite0_hit,
           output reg [7:0] dbg_test_result,
           output reg [7:0] dbg_ppumask_last,
           output reg [15:0] dbg_ppumask_write_count,
           output reg [15:0] dbg_ram0f_trace,
           output reg dbg_ram0f_seen,
           output reg dbg_case_sprite_pixel_seen,
           output reg dbg_case_bg_overlap_seen,
           output reg dbg_case_sprite0_hit_seen,
           output reg dbg_case_overflow_seen,
           output reg dbg_status_read_seen,
           output reg dbg_status_bit,
           output reg [1:0] dbg_eval_state,
           output reg [7:0] dbg_eval_oam_ptr,
           output reg [8:0] dbg_eval_scanline,
           output reg [8:0] dbg_eval_cycle,
           output reg dbg_eval_ppu_status,
           output reg dbg_eval_overflow_at_read,
           output ppu_sprite_in_target_window,
           output [3:0] ppu_sprite_probe_row,
           input [41:0] dbg_cpu_oam_y_trace,
           input [41:0] dbg_cpu_oam_dma_y_trace,
           output dbg_oam_dma_start,
           output reg [7:0] dbg_oam_dma_page,
           output reg [14:0] dbg_cpu_commit_count,
           output reg dbg_cpu_stats_toggle,
           input [31:0] hyperram_word,
           input [3:0] hyperram_word_mask,
           output dbg_access_probe_cpu_req,
           output dbg_access_probe_cpu_advance,
           output dbg_access_probe_response_ready,
           input ppu_frame_start,
           output ppu_frame_line_start,
           output [15:0] debug_cpu_pc,
           input ram_clk, input oam_slot
`ifdef NES_4K_AUDIO_SLOTS
           , input user_clk, input shared_ce
`endif
           );
  reg [7:0] from_data_bus;
  wire [7:0] cpu_dout;
  wire odd_or_even; // Is this an odd or even clock cycle?

  // The CPU runs at one third the speed of the PPU.
  // CPU is clocked at cycle #2. PPU is clocked at cycle #0, #1, #2.
  // CPU does its memory I/O on cycle #0. It will be available in time for cycle #2.
  always @(posedge clk) begin
    if (reset)
      cpu_cycle_counter <= 0;
    else if (ce)
      cpu_cycle_counter <= (cpu_cycle_counter == 2) ? 0 : cpu_cycle_counter + 1;
  end

  // Sample the NMI flag on cycle #0, otherwise if NMI happens on cycle #0 or #1,
  // the CPU will use it even though it shouldn't be used until the next CPU cycle.
  wire nmi;
  reg nmi_active;
  always @(posedge clk) begin
    if (reset)
      nmi_active <= 0;
    else if (ce && cpu_cycle_counter == 0)
      nmi_active <= nmi;
  end

  wire apu_ce =        ce && (cpu_cycle_counter == 2);
  reg hyperram_ack_seen;
  reg hyperram_busy;
  reg dma_hyper_read_pending;
  // Only DMC can supply a second DMA source. With it disabled the sprite
  // counter already holds the requested byte until the $2004 write phase.
  wire [15:0] sprite_dma_addr;
  reg [15:0] saved_dma_addr;
  wire [15:0] dma_hyper_read_addr = ENABLE_DMC ? saved_dma_addr : sprite_dma_addr;
  reg [31:0] cpu_prg_word_cache;
  reg [19:0] cpu_prg_word_tag;
  reg [3:0] cpu_prg_word_valid;
  reg [7:0] cpu_prg_cached_read_data;
  reg cpu_prg_cached_read_pending;
  always @(posedge clk) begin
    if (reset) begin
      hyperram_ack_seen<=0;
      cpu_prg_word_valid<=0;
      cpu_prg_cached_read_pending<=0;
    end else begin
      // The controller holds ACK and its response bundle until this side drops
      // REQ. Use raw ACK throughout this related-clock handshake. Keep only a
      // previous-value bit to make cache fill a one-shot on ACK's rising edge.
      hyperram_ack_seen<=hyperram_ack;
      if (USE_CPU_PRG_WORD_CACHE && hyperram_busy && hyperram_req &&
          hyperram_ack && !hyperram_ack_seen && !hyperram_we) begin
        if (cpu_prg_word_tag != hyperram_addr[21:2])
          cpu_prg_word_valid<=hyperram_word_mask;
        else
          cpu_prg_word_valid<=cpu_prg_word_valid | hyperram_word_mask;
        cpu_prg_word_tag<=hyperram_addr[21:2];
        if (hyperram_word_mask[0]) cpu_prg_word_cache[7:0]<=hyperram_word[7:0];
        if (hyperram_word_mask[1]) cpu_prg_word_cache[15:8]<=hyperram_word[15:8];
        if (hyperram_word_mask[2]) cpu_prg_word_cache[23:16]<=hyperram_word[23:16];
        if (hyperram_word_mask[3]) cpu_prg_word_cache[31:24]<=hyperram_word[31:24];
      end
      if (external_cpu_request && prg_write)
        cpu_prg_word_valid<=0;
      if (ce && cpu_cycle_counter==0 && cpu_prg_word_cache_hit) begin
        cpu_prg_cached_read_data<=cpu_prg_word_cache[prg_linaddr[1:0]*8 +: 8];
        cpu_prg_cached_read_pending<=1;
      end
      if (apu_ce) cpu_prg_cached_read_pending<=0;
    end
  end
  // Do not launch the halted CPU read used to align OAM/DMC DMA. If it were
  // outstanding when the DMA mux takes the bus, its HyperRAM response could
  // be mistaken for the first OAM source byte. DMA-owned reads still pass.
  wire cpu_prg_word_cache_hit = USE_CPU_PRG_WORD_CACHE && prg_read && prg_allow &&
      !prg_write && (prg_linaddr[21:18] != 4'hE) &&
      (cpu_prg_word_tag == prg_linaddr[21:2]) && cpu_prg_word_valid[prg_linaddr[1:0]];
  // In the 4K NROM configuration, only CPU addresses $8000-$FFFF
  // require external PRG reads. The CPU work RAM is local BSRAM.
  wire external_cpu_request = addr[15] && !mw_int && !cpu_prg_word_cache_hit &&
                              !dma_hyper_read_pending && (dma_aout_enable || !pause_cpu);
  always @(posedge clk) begin
    if (reset || !USE_HYPERRAM_HANDSHAKE) begin
      hyperram_req<=0; hyperram_busy<=0; hyperram_we<=0;
      dma_hyper_read_pending<=0; saved_dma_addr<=0;
    end else begin
      // Keep the CPU request pending while the previous level ACK returns low.
      // The memory controller clears ACK only after it observes REQ low, so a
      // new CPU access must be captured before issuing the next REQ pulse.
      if (!hyperram_busy && ce && cpu_cycle_counter==0 && external_cpu_request) begin
        hyperram_addr<=prg_linaddr;
        hyperram_data<=prg_din;
        // external_cpu_request only selects NROM reads, including DMA.
        hyperram_we<=1'b0;
        // Start immediately when the previous level ACK has retired. If an
        // ACK is still high, keep REQ low until it falls to avoid reusing it.
        hyperram_req<=!hyperram_ack;
        hyperram_busy<=1;
        if (dma_aout_enable && dma_read) begin
          dma_hyper_read_pending<=1;
          saved_dma_addr<=dma_aout;
        end
      end
      else if (hyperram_busy && !hyperram_req && !hyperram_ack)
        hyperram_req<=1;
      if (apu_ce && hyperram_busy && hyperram_req && hyperram_ack) begin
        hyperram_req<=0;
        hyperram_busy<=0;
      end
      // Retire the saved DMA read only on an even transfer phase. If ACK lands
      // on an odd phase, keep the source read on the bus until the next even
      // phase so the pending HyperRAM byte cannot turn into a premature $2004
      // write while the DMA engine is stalled.
      if (dma_ce && dma_hyper_read_pending && !odd_or_even)
        dma_hyper_read_pending<=0;
    end
  end
  wire hyperram_wait = USE_HYPERRAM_HANDSHAKE && hyperram_busy &&
                       (!hyperram_req || !hyperram_ack);
  // Unused probe outputs are optimized away in builds without counters.
  assign dbg_access_probe_cpu_req = !hyperram_busy && !dma_bus_active && !pause_cpu && ce &&
      (cpu_cycle_counter == 0) && external_cpu_request;
  assign dbg_access_probe_cpu_advance = apu_ce && !pause_cpu;
  assign dbg_access_probe_response_ready = hyperram_busy && hyperram_req && hyperram_ack;

  // -- CPU
  wire [15:0] cpu_addr;
  wire cpu_mr, cpu_mw;
  wire [15:0] cpu_debug_pc;
  assign debug_cpu_pc = cpu_debug_pc;
  wire pause_cpu;
  reg apu_irq_delayed;
  reg mapper_irq_delayed;
`ifdef NES_4K_DECODE_SLOT
  wire [7:0] opcode;
  wire [15:0] decoded;
`endif
  CPU #(.USE_LOGIC_MICROCODE(USE_LOGIC_MICROCODE)) cpu(
    clk, apu_ce && !pause_cpu && !hyperram_wait, reset, from_data_bus,
    apu_irq_delayed | mapper_irq_delayed, nmi_active,
    cpu_dout, cpu_addr, cpu_mr, cpu_mw, cpu_debug_pc
`ifdef NES_4K_DECODE_SLOT
    , opcode, decoded
`endif
    );

  // -- DMA
  wire [15:0] dma_aout;
  wire dma_aout_enable;
  wire dma_read;
  wire [7:0] dma_data_to_ram;
  wire apu_dma_request, apu_dma_ack;
  wire [15:0] apu_dma_addr;

  // Determine the values on the bus outgoing from the CPU chip (after DMA / APU)
  wire dma_bus_active = dma_aout_enable || dma_hyper_read_pending;
  wire dma_bus_read = dma_hyper_read_pending ? 1'b1 : dma_read;
  wire [15:0] dma_bus_addr = ENABLE_DMC ?
      (dma_hyper_read_pending ? dma_hyper_read_addr : dma_aout) :
      (dma_bus_read ? sprite_dma_addr : 16'h2004);
  assign addr = dma_bus_active ? dma_bus_addr : cpu_addr;
  wire [7:0]  dbus = dma_bus_active ? dma_data_to_ram : cpu_dout;
  wire mr_int      = dma_bus_active ? dma_bus_read : cpu_mr;
  wire mw_int      = dma_bus_active ? !dma_bus_read : cpu_mw;

  wire dma_ce = apu_ce && !(hyperram_wait && dma_bus_active) &&
                !(dma_hyper_read_pending && hyperram_req && hyperram_ack && odd_or_even);
  DmaController dma(clk, dma_ce, reset,
                    odd_or_even,                    // Even or odd cycle
                    (addr == 'h4014 && mw_int),     // Sprite trigger
                    apu_dma_request,                // DMC Trigger
                    cpu_mr,                         // CPU in a read cycle?
                    cpu_dout,                       // Data from cpu
                    from_data_bus,                  // Data from RAM etc.
                    apu_dma_addr,                   // DMC addr
                    dma_aout,
                    dma_aout_enable, 
                    dma_read,
                    dma_data_to_ram,
                    apu_dma_ack,
                    pause_cpu, sprite_dma_addr);

  // Focused board probe: page $06 entry 52 is the mirror of the balloon
  // source entry captured in page $07 entry 0 by the prior probe version.
`ifdef NES_4K_ENABLE_DIAGNOSTICS
  reg [5:0] dma_diag_entry_index;
  reg [7:0] dma_diag_source_page;
  reg [7:0] dma_diag_dest_index;
  reg [3:0] dbg_rom_read_seen, dbg_ram_write_seen;
  reg [3:0] dbg_core_read_seen;
  wire [1:0] dbg_core_read_offset = hyperram_addr[1:0] - 2'd3;
`endif
`ifdef NES_4K_ENABLE_DIAGNOSTICS
  wire cpu_transfer_commit = apu_ce && !pause_cpu && !hyperram_wait;
`endif
  //
  wire [7:0]  iodt, rxdt, sardt;
  wire sarcs;
  wire CPU_RESET = reset;
  assign sarcs = ENABLE_UART && addr[15: 4]==12'h402; // UART register window
  assign sardt = addr[1:0]==2'b00 ? {rxdten,rxdt[6:0]} : 
				 addr[1:0]==2'b10 ? {txbusy,7'h00}     :
				 8'h00;
  wire [7:0] txdt = cpu_dout;
  wire txbusy,rxen,rxbusy; 
  wire txen = sarcs && (addr[1:0]==2'b10) && mw_int;
  reg rxdten;
  generate if (ENABLE_UART) begin : gen_uart
    always @(posedge clk) begin
      if(rxen) rxdten <= 1;
      else if(sarcs && addr[1:0]==2'b01) rxdten <= 0;
    end
    rs232c_tx_rx uart(
	.RESETB(~CPU_RESET), .CLK(clk),
	.TXD(txs),	.RXD(rxs),
	.TX_DATA(txdt),	.TX_DATA_EN(txen),	.TX_BUSY(txbusy),
	.RX_DATA(rxdt),	.RX_DATA_EN(rxen),	.RX_BUSY(rxbusy));
  end else begin : gen_no_uart
    assign txs = 1'b1;
  end endgenerate
  // -- Audio Processing Unit  
  wire apu_cs = addr >= 'h4000 && addr < 'h4018;
  wire [7:0] apu_dout;
  wire apu_irq;
  localparam SHARED_RAM = SHARE_OAM_TND && ENABLE_APU && !ENABLE_DMC;
  wire [6:0] tnd_index;
  wire [15:0] tnd_value;
  wire [4:0] secondary_addr;
  wire [7:0] secondary_din, secondary_dout;
  wire secondary_we;

`ifdef NES_4K_AUDIO_SLOTS
  wire [31:0] state_hi, state_next;
  wire [1:0] state_addr;
  wire state_we, state_clear;
`endif
  generate if (SHARED_RAM) begin : shared
    OamTndRam storage(
        .clk(clk), .ram_clk(ram_clk), .oam_slot(oam_slot),
        .oam_addr(secondary_addr), .oam_we(secondary_we),
        .oam_din(secondary_din), .oam_dout(secondary_dout),
        .tnd_index(tnd_index), .tnd_value(tnd_value)
`ifdef NES_4K_AUDIO_SLOTS
        , .user_clk(user_clk), .shared_ce(shared_ce), .state_hi(state_hi),
          .state_next(state_next), .state_addr(state_addr),
          .state_we(state_we), .state_clear(state_clear)
`endif
`ifdef NES_4K_DECODE_SLOT
        , .opcode(opcode), .opcode_slot(cpu_cycle_counter==0), .decoded(decoded)
`endif
        );
  end else begin : separate
    assign secondary_dout = 8'd0;
    assign tnd_value = 16'd0;
  end endgenerate
  generate if (ENABLE_APU) begin : gen_apu
  APU #(.ENABLE_DMC(ENABLE_DMC), .EXTERNAL_TND(SHARED_RAM)) apu(clk, apu_ce, reset,
          addr[4:0], dbus, apu_dout, 
          mw_int && apu_cs, mr_int && apu_cs,
          audio_channels,
          sample,
          apu_dma_request,
          apu_dma_ack,
          apu_dma_addr,
          from_data_bus,
          odd_or_even,
          apu_irq, tnd_index, tnd_value
`ifdef NES_4K_AUDIO_SLOTS
          , ram_clk, oam_slot, state_hi, state_next, state_addr, state_we, state_clear
`endif
          );
  end else begin : gen_no_apu
    assign apu_dout = 8'h00, sample = 16'h0000;
    assign apu_dma_request = 1'b0, apu_dma_addr = 16'h0000, apu_irq = 1'b0;
    // OAM DMA still requires the APU's CPU-cycle parity when audio is absent.
    reg dma_cycle_parity = 1'b0;
    always @(posedge clk) begin
      if (reset) dma_cycle_parity <= 1'b0;
      else if (apu_ce) dma_cycle_parity <= ~dma_cycle_parity;
    end
    assign odd_or_even = dma_cycle_parity;
  end endgenerate

  // Joypads are mapped into the APU's range.
  wire joypad1_cs = (addr == 'h4016);
  wire joypad2_cs = (addr == 'h4017);
  assign joypad_strobe = (joypad1_cs && mw_int && cpu_dout[0]);
  assign joypad_clock =  {joypad2_cs && mr_int, joypad1_cs && mr_int};

      
  // -- PPU
  // PPU _reads_ need to happen on the same cycle the cpu runs on, to guarantee we
  // see proper values of register $2002.
  wire mr_ppu     = mr_int && (cpu_cycle_counter == 2);
  wire mw_ppu     = mw_int && (cpu_cycle_counter == 0);
  wire ppu_cs = addr >= 'h2000 && addr < 'h4000;
  wire [7:0] ppu_dout;           // Data from PPU to CPU
  wire ppu_chr_write;
  // Apply mapper write permission at the external PPU memory port.
  assign chr_write = ppu_chr_write && (chr_allow || vram_ce);
  wire chr_read;                 // If PPU reads/writes from VRAM
  wire [13:0] chr_addr;          // Address PPU accesses in VRAM
  wire [7:0] chr_to_ppu;
  wire [19:0] mapper_ppu_flags;  // PPU flags for mapper cheating
  wire [7:0] ppu_sprite_oam_ptr_internal;
`ifdef NES_4K_ENABLE_DIAGNOSTICS
  // Board diagnostic: keep the last $4014 transfer's timing and flag any
  // DMA OAM write outside this RTL's scanline-241..260 VBlank interval.
  reg dma_timing_active = 0;
  reg [8:0] dma_timing_write_count = 0;
  reg dma_timing_bad = 0;
  wire ppu_vblank_phase = (scanline >= 9'd241) && (scanline <= 9'd260);
  wire dma_timing_trigger = (addr == 16'h4014) && mw_int;
  assign dbg_oam_dma_start = dma_timing_trigger;
  wire dma_timing_oam_write = dma_aout_enable && !dma_bus_read &&
                              ppu_cs && mw_ppu && (addr == 16'h2004);
`else
  assign dbg_oam_dma_start = 1'b0;
`endif
`ifdef NES_4K_ENABLE_DIAGNOSTICS
  // Per-PPU-frame CPU commits, HyperRAM wait cycles, and OAM-DMA pause cycles
  // are diagnostic counters only; they never participate in emulation flow.
  reg [14:0] dbg_cpu_commit_accum, dbg_hyper_wait_accum;
  reg [9:0] dbg_dma_pause_accum;
  always @(posedge clk) begin
    if (reset) begin
      dbg_cpu_commit_accum <= 0;
      dbg_hyper_wait_accum <= 0;
      dbg_dma_pause_accum <= 0;
      dbg_cpu_commit_count <= 0;
      dbg_cpu_stats_toggle <= 0;
      dbg_rom_data <= 0;
    end else if (ce) begin
      if (scanline == 9'd0 && cycle == 9'd0) begin
        dbg_cpu_commit_count <= dbg_cpu_commit_accum;
        dbg_rom_data <= {7'b0, dbg_dma_pause_accum, dbg_hyper_wait_accum};
        dbg_cpu_stats_toggle <= ~dbg_cpu_stats_toggle;
        dbg_cpu_commit_accum <= 0;
        dbg_hyper_wait_accum <= 0;
        dbg_dma_pause_accum <= 0;
      end
      if (apu_ce) begin
        if (hyperram_wait)
          dbg_hyper_wait_accum <= dbg_hyper_wait_accum + 1'b1;
        else if (pause_cpu)
          dbg_dma_pause_accum <= dbg_dma_pause_accum + 1'b1;
        else
          dbg_cpu_commit_accum <= dbg_cpu_commit_accum + 1'b1;
      end
    end
  end
`else
  always @* begin
    dbg_cpu_commit_count = 15'b0;
    dbg_cpu_stats_toggle = 1'b0;
    dbg_rom_data = 32'b0;
  end
`endif

`ifdef NES_4K_ENABLE_DIAGNOSTICS
  always @(posedge clk) begin
    if (reset) begin
      dma_timing_active <= 0;
      dma_timing_write_count <= 0;
      dma_timing_bad <= 0;
      dbg_oam_dma_page <= 0;
      dbgadr <= 0;
      dbg_source <= 0;
      dbg_readback <= 0;
      dbg_core_read <= 0;
      dbg_core_read_seen <= 0;
      dbg_rom_read_seen <= 0;
      dbg_ram_write_seen <= 0;
      dma_diag_entry_index <= 6'd52;
      dma_diag_source_page <= 0;
      dma_diag_dest_index <= 0;
      dbg_ram_write <= 0;
    end else if (ce) begin
      if (apu_ce && hyperram_busy && hyperram_req && hyperram_ack &&
          hyperram_addr >= 22'h00213F && hyperram_addr <= 22'h002142 &&
          !dbg_core_read_seen[dbg_core_read_offset]) begin
        dbg_core_read[dbg_core_read_offset*8 +: 8] <= from_data_bus;
        dbg_core_read_seen[dbg_core_read_offset] <= 1;
      end

      if (dma_timing_trigger && !dma_timing_active) begin
        dma_timing_active <= 1;
        dma_timing_write_count <= 0;
        dma_timing_bad <= 0;
        dma_diag_source_page <= cpu_dout;
        dbg_oam_dma_page <= cpu_dout;
        dma_diag_entry_index <= (cpu_dout == 8'h06) ? 6'd52 : 6'd0;
        dbg_ram_write <= 0;
      end

      if (dma_timing_active && dma_ce && dma_aout_enable && dma_read &&
          dma_diag_source_page == 8'h06 && dma_diag_entry_index == 6'd52 &&
          dma_aout[15:8] == 8'h06 && dma_aout[7:2] == 6'd52)
        dbg_source[dma_aout[1:0]*8 +: 8] <= from_data_bus;

      if (dma_timing_active && dma_timing_oam_write) begin
        dma_timing_write_count <= dma_timing_write_count + 1'b1;
        if (dma_diag_source_page == 8'h06 && dma_diag_entry_index == 6'd52 &&
            dma_timing_write_count[7:2] == 6'd52) begin
          dbgadr[dma_timing_write_count[1:0]*8 +: 8] <= dbus;
          if (dma_timing_write_count[1:0] == 0)
            dma_diag_dest_index <= ppu_sprite_oam_ptr_internal;
        end
        if (!ppu_vblank_phase) begin
          dma_timing_bad <= 1;
          dbg_ram_write[27] <= 1;
        end
        if (dma_timing_write_count == 9'd255) begin
          dma_timing_active <= 0;
          if (dma_diag_source_page == 8'h06 && dma_diag_entry_index == 6'd52) begin
            dbg_readback[7:0] <= dma_diag_source_page;
            dbg_readback[13:8] <= 6'd52;
            dbg_readback[21:14] <= dma_diag_dest_index;
            dbg_readback[22] <= 1'b1;
          end
          // {reserved, complete, outside-VBlank, write count,
          //  end cycle, end scanline}
          dbg_ram_write[8:0] <= scanline;
          dbg_ram_write[17:9] <= cycle;
          dbg_ram_write[26:18] <= 9'd256;
          dbg_ram_write[27] <= dma_timing_bad || !ppu_vblank_phase;
          dbg_ram_write[28] <= 1;
        end
      end
    end
  end
`else
  always @* begin
    dbg_oam_dma_page = 8'b0;
    dbgadr = 32'b0;
    dbg_source = 32'b0;
    dbg_readback = 32'b0;
    dbg_core_read = 32'b0;
    dbg_ram_write = 32'b0;
  end
`endif
  wire [15:0] ppu_sprite_pixel_count;
  wire [1:0] ppu_render_enable_internal;
  wire [15:0] ppu_oam_write_count_internal;
  wire ppu_selected_sprite_seen_internal;
  wire ppu_sprite0_hit_internal;
  wire ppu_sprite0_pixel_active_internal;
  wire ppu_sprite0_bg_overlap_internal;
  wire ppu_sprite_overflow_internal;
  wire [1:0] ppu_sprite_eval_state_internal;
  wire ppu_sprite_in_target_window_internal;
  wire [3:0] ppu_sprite_probe_row_internal;
  PPU #(.BG_TILE_PROBE(BG_TILE_PROBE), .SPRITE_MAP_PROBE(SPRITE_MAP_PROBE),
        .BG_TILE_ROW_PROBE(BG_TILE_ROW_PROBE),
        .SPRITE_WINDOW_PROBE(SPRITE_WINDOW_PROBE),
        .SPRITE_WINDOW_START_Y(SPRITE_WINDOW_START_Y),
        .SPRITE_WINDOW_START_X(SPRITE_WINDOW_START_X),
        .SPRITE_WINDOW_ROW_ROTATE(SPRITE_WINDOW_ROW_ROTATE),
        .SPRITE_WINDOW_FIXED_ROW(SPRITE_WINDOW_FIXED_ROW),
        .SPRITE_FRAME_COUNT_PROBE(SPRITE_FRAME_COUNT_PROBE), .EXTERNAL_OAM(SHARED_RAM),
        .SHARE_PALETTE(SHARED_RAM)) ppu(clk, ce, reset, color, dbus, ppu_dout, addr[2:0],
          ppu_cs && mr_ppu, ppu_cs && mw_ppu,
          nmi,
          chr_read, ppu_chr_write, chr_addr, chr_to_ppu, chr_from_ppu,
          scanline, cycle, mapper_ppu_flags, ppu_sprite_pixel_count,
          ppu_render_enable_internal, ppu_oam_write_count_internal,
          ppu_selected_sprite_seen_internal, ppu_sprite0_hit_internal,
          ppu_sprite0_pixel_active_internal, ppu_sprite0_bg_overlap_internal,
          ppu_sprite_overflow_internal, ppu_sprite_eval_state_internal,
          ppu_sprite_oam_ptr_internal, ppu_sprite_in_target_window_internal,
          ppu_sprite_probe_row_internal, ppu_frame_start, ppu_frame_line_start,
          secondary_addr, secondary_we, secondary_din, secondary_dout, ram_clk, oam_slot);
  assign sprite_pixel_count = ppu_sprite_pixel_count;
  assign ppu_render_enable = ppu_render_enable_internal;
  assign ppu_oam_write_count = ppu_oam_write_count_internal;
  assign ppu_selected_sprite_seen = ppu_selected_sprite_seen_internal;
  assign ppu_sprite0_hit = ppu_sprite0_hit_internal;
  assign ppu_sprite_in_target_window = ppu_sprite_in_target_window_internal;
  assign ppu_sprite_probe_row = ppu_sprite_probe_row_internal;

`ifdef NES_4K_ENABLE_DIAGNOSTICS
  // Track events only after the ROM writes a new test number to $F8. If it
  // later leaves that number unchanged, these flags describe the failing
  // sprite-hit case that led to the terminal result.
  always @(posedge clk) begin
    if (reset) begin
      dbg_case_sprite_pixel_seen <= 0;
      dbg_case_bg_overlap_seen <= 0;
      dbg_case_sprite0_hit_seen <= 0;
      dbg_case_overflow_seen <= 0;
      dbg_status_read_seen <= 0;
      dbg_status_bit <= 0;
      dbg_eval_state <= 0;
      dbg_eval_oam_ptr <= 0;
      dbg_eval_scanline <= 0;
      dbg_eval_cycle <= 0;
      dbg_eval_ppu_status <= 0;
      dbg_eval_overflow_at_read <= 0;
    end else if (cpu_transfer_commit && cpu_mw && cpu_addr == 16'h00F8) begin
      dbg_case_sprite_pixel_seen <= 0;
      dbg_case_bg_overlap_seen <= 0;
      dbg_case_sprite0_hit_seen <= 0;
      dbg_case_overflow_seen <= 0;
      dbg_status_read_seen <= 0;
      dbg_status_bit <= 0;
      dbg_eval_state <= 0;
      dbg_eval_oam_ptr <= 0;
      dbg_eval_scanline <= 0;
      dbg_eval_cycle <= 0;
      dbg_eval_ppu_status <= 0;
      dbg_eval_overflow_at_read <= 0;
    end else if (ce && dbg_test_result != 0) begin
      if (ppu_sprite0_pixel_active_internal)
        dbg_case_sprite_pixel_seen <= 1;
      if (ppu_sprite0_bg_overlap_internal)
        dbg_case_bg_overlap_seen <= 1;
      if (ppu_sprite0_hit_internal)
        dbg_case_sprite0_hit_seen <= 1;
      if (dbg_test_result == 8'd2 && ppu_sprite_overflow_internal)
        dbg_case_overflow_seen <= 1;
      // Keep the first $2002 read after result=2. The ROM's failure handler
      // may read status again after the tested scanline, which would hide a
      // too-early first read or a late overflow assertion.
      if (dbg_test_result == 8'd2 && !dbg_status_read_seen &&
          ppu_cs && mr_ppu && addr == 16'h2002) begin
        dbg_status_read_seen <= 1;
        dbg_status_bit <= from_data_bus[5];
        dbg_eval_state <= ppu_sprite_eval_state_internal;
        dbg_eval_oam_ptr <= ppu_sprite_oam_ptr_internal;
        dbg_eval_scanline <= scanline;
        dbg_eval_cycle <= cycle;
        dbg_eval_ppu_status <= ppu_dout[5];
        dbg_eval_overflow_at_read <= ppu_sprite_overflow_internal;
      end
    end
  end

  // Board probe for blargg's sprite-hit result ($F8), plus writes to PPUMASK.
  // The ROM ends in a self-jump for both pass and fail, so its result byte is
  // needed to distinguish a completed test from a sprite-hit polling loop.
  always @(posedge clk) begin
    if (reset) begin
      dbg_test_result <= 0;
      dbg_ppumask_last <= 0;
      dbg_ppumask_write_count <= 0;
      dbg_ram0f_trace <= 0;
      dbg_ram0f_seen <= 0;
    end else if (ce) begin
      if (cpu_transfer_commit && cpu_mw && cpu_addr == 16'h00F8)
        dbg_test_result <= cpu_dout;
      if (cpu_transfer_commit && cpu_mw && cpu_addr == 16'h000F) begin
        dbg_ram0f_trace <= {cpu_debug_pc[7:0], cpu_dout};
        dbg_ram0f_seen <= 1'b1;
      end
      if (ppu_cs && mw_ppu && addr == 16'h2001) begin
        dbg_ppumask_last <= dbus;
        if (dbg_ppumask_write_count != 16'hFFFF)
          dbg_ppumask_write_count <= dbg_ppumask_write_count + 1'b1;
      end
    end
  end

  // Sticky startup probe: tell the video diagnostic whether the CPU actually
  // committed writes to PPUCTRL ($2000) and PPUMASK ($2001). The existing
  // PPUMASK counter supplies the second flag without another counter.
  reg dbg_ppuctrl_write_seen;
  always @(posedge clk) begin
    if (reset)
      dbg_ppuctrl_write_seen <= 1'b0;
    else if (cpu_transfer_commit && cpu_mw && cpu_addr == 16'h2000)
      dbg_ppuctrl_write_seen <= 1'b1;
  end
  assign dbgctr = {dbg_ppuctrl_write_seen, (dbg_ppumask_write_count != 0)};
`else
  always @* begin
    dbg_test_result = 8'b0;
    dbg_ppumask_last = 8'b0;
    dbg_ppumask_write_count = 16'b0;
    dbg_ram0f_trace = 16'b0;
    dbg_ram0f_seen = 1'b0;
    dbg_case_sprite_pixel_seen = 1'b0;
    dbg_case_bg_overlap_seen = 1'b0;
    dbg_case_sprite0_hit_seen = 1'b0;
    dbg_case_overflow_seen = 1'b0;
    dbg_status_read_seen = 1'b0;
    dbg_status_bit = 1'b0;
    dbg_eval_state = 2'b0;
    dbg_eval_oam_ptr = 8'b0;
    dbg_eval_scanline = 9'b0;
    dbg_eval_cycle = 9'b0;
    dbg_eval_ppu_status = 1'b0;
    dbg_eval_overflow_at_read = 1'b0;
  end
  assign dbgctr = 2'b0;
`endif

  // -- Memory mapping logic
  wire [15:0] prg_addr = addr;
  assign prg_din = dbus;
  assign prg_read = mr_int && (cpu_cycle_counter == 0) && !apu_cs && !ppu_cs;
  assign prg_write = mw_int && (cpu_cycle_counter == 0) && !apu_cs && !ppu_cs;
  wire prg_allow, vram_a10, vram_ce, chr_allow;
  wire [21:0] memory_addr;
  wire [7:0] memory_dout;
  wire memory_write;
  wire [7:0] prg_dout_mapper, chr_from_ppu_mapper;
  wire cart_ce = (cpu_cycle_counter == 0) && ce;
  wire mapper_irq;
  wire has_chr_from_ppu_mapper;
  MultiMapper multi_mapper(clk, cart_ce, ce, reset, mapper_ppu_flags, mapper_flags, 
                           prg_addr, prg_linaddr, prg_read, prg_write, prg_din, prg_dout_mapper, from_data_bus, prg_allow,
                           chr_read, chr_addr, chr_linaddr, chr_from_ppu_mapper, has_chr_from_ppu_mapper, chr_allow, vram_a10, vram_ce, mapper_irq);
  assign chr_to_ppu = has_chr_from_ppu_mapper ? chr_from_ppu_mapper : memory_din_ppu;
                             
  // Mapper IRQ seems to be delayed by one PPU clock.   
  // APU IRQ seems delayed by one APU clock.
  always @(posedge clk) if (reset) begin
    mapper_irq_delayed <= 0;
    apu_irq_delayed <= 0;
  end else begin
    if (ce)
      mapper_irq_delayed <= mapper_irq;
    if (apu_ce)
      apu_irq_delayed <= apu_irq;
  end
   
  // -- Multiplexes CPU and PPU accesses into one single RAM
  MemoryMultiplex mem(clk, ce, prg_linaddr, prg_read && prg_allow, prg_write && prg_allow, prg_din, 
                               chr_linaddr, chr_read,              chr_write && (chr_allow || vram_ce), chr_from_ppu,
                               memory_addr, memory_read_cpu, memory_read_ppu, memory_write, memory_dout);

  always @* begin
    if (apu_cs) begin
      if (joypad1_cs)
        from_data_bus = {7'b0100000, joypad_data[0]};
      else if (joypad2_cs)
        from_data_bus = {7'b0100000, joypad_data[1]};
      else
        from_data_bus = apu_dout;
    end else if (ppu_cs) begin
      from_data_bus = ppu_dout;
    end else if(sarcs) begin
      from_data_bus = sardt;
    end else if (prg_allow) begin
      from_data_bus = cpu_prg_word_cache_hit ?
                      cpu_prg_word_cache[prg_linaddr[1:0]*8 +: 8] :
                      cpu_prg_cached_read_pending ? cpu_prg_cached_read_data : memory_din_cpu;
    end else begin
      from_data_bus = prg_dout_mapper;
    end
  end
  
endmodule

// Read the new secondary OAM address three user clocks after the PPU rise.
// Read the four-channel TND table three user clocks after the PPU fall.
// Each result has four user clocks to reach its original sampling edge.
module OamTndRam(input clk, input ram_clk, input oam_slot,
                 input [4:0] oam_addr, input oam_we, input [7:0] oam_din,
                 output reg [7:0] oam_dout,
                 input [6:0] tnd_index, output reg [15:0] tnd_value
`ifdef NES_4K_AUDIO_SLOTS
                 , input user_clk, input shared_ce, output [31:0] state_hi,
                 input [31:0] state_next, input [1:0] state_addr,
                 input state_we, input state_clear
`endif
`ifdef NES_4K_DECODE_SLOT
                 , input [7:0] opcode, input opcode_slot, output reg [15:0] decoded
`endif
                 );
  // Original 16-bit word map: secondary OAM (128..159) and three lookups:
  // opcode (256..511), pulse (96..126), TND (0..75).
  wire [31:0] q;
  wire [7:0] read_addr = oam_slot ? {3'b100, oam_addr} : {1'b0, tnd_index};
`ifdef NES_4K_DECODE_SLOT
  wire [8:0] word_addr = !oam_slot && opcode_slot ? {1'b1,opcode} : {1'b0,read_addr};
  always @(posedge clk) if (opcode_slot) decoded <= q[15:0];
`else
  wire [8:0] word_addr = {1'b0,read_addr};
`endif
`ifdef NES_4K_AUDIO_SLOTS
  // At ticks 0/7 fetch APU state and commit the secondary OAM write
  // (tick 0 only). At 3/10 commit APU and fetch OAM or a lookup.
  // ram_clk is high before 0/7, low before 3/10. Read/write banks
  // are disjoint at every enabled edge. Rows below use 32-bit units.
  wire [31:0] raw;
  wire [8:0] read_row = ram_clk ? {6'b100000, state_clear, state_addr} :
                                  {1'b0, word_addr[8:1]};
  wire [8:0] write_row = ram_clk ? {5'b00100, oam_addr[4:1]} :
                                   {7'b1000000, state_addr};
  wire [3:0] lanes = !ram_clk ? 4'hf : oam_addr[0] ? 4'hc : 4'h3;
  wire [31:0] payload = ram_clk ? {2{8'd0, oam_din}} : state_next;
  wire wr = ram_clk ? (!oam_slot && oam_we) : state_we;
  assign state_hi = raw;
  // Save the half selector on the same edge as the lookup address.
  reg upper;
  always @(posedge user_clk) if (shared_ce && !ram_clk) upper <= word_addr[0];
  assign q = {16'd0, upper ? raw[31:16] : raw[15:0]};
  SDPB #(.READ_MODE(1'b0), .BIT_WIDTH_0(32), .BIT_WIDTH_1(32),
`else
  SDPB #(.READ_MODE(1'b0), .BIT_WIDTH_0(16), .BIT_WIDTH_1(16),
`endif
      .INIT_RAM_00(256'h185516CC154013B1121F108A0EF20D560BB70A15087006C7051A036A01B70000),
      .INIT_RAM_01(256'h2F5A2DFE2C9F2B3E29DA2874270B259F243022BF214A1FD31E591CDD1B5D19DA),
      .INIT_RAM_02(256'h43D6429F4166402B3EEE3DAF3C6D3B2939E2389A374F360134B23360320B30B4),
      .INIT_RAM_03(256'h562E551753FE52E351C750A84F884E654D414C1B4AF349C8489C476E463D450B),
      .INIT_RAM_04(256'h66B465B864BA63BB62BA61B860B45FAE5EA75D9E5C935B875A78596958575743)
`ifdef NES_4K_AUDIO_SLOTS
      ,.INIT_RAM_06(256'h261823EE21B71F751D261ACA186015E9136310CF0E2B0B7808B405DF02F80000),
      .INIT_RAM_07(256'h000041EC404D3EA73CF93B43398537BE35EF3416323430492E542C552A4C2838)
`endif
`ifdef NES_4K_DECODE_SLOT
      // B[18:9,7:5,2:0] from MicroCode.v, indexed by the registered opcode.
      ,.INIT_RAM_10(256'h1011110108110800081121110811000010111101081108001011110108110002)
      ,.INIT_RAM_11(256'h1011110108110000101111010811000510111101081100001011110108110000)
      ,.INIT_RAM_12(256'h1251130108510841085123110851000412511301085108411251130108510000)
      ,.INIT_RAM_13(256'h1251130108510000125113010851000512511301085100001251130108510000)
      ,.INIT_RAM_14(256'h1491150108910001089125110891290014911501089108801491150108910004)
      ,.INIT_RAM_15(256'h1491150108910000149115010891000614911501089100001491150108910000)
      ,.INIT_RAM_16(256'h16D1170108D1000108D1271108D1091116D1170108D108C016D1170108D10000)
      ,.INIT_RAM_17(256'h16D1170108D1000016D1170108D1000616D1170108D1000016D1170108D10000)
      ,.INIT_RAM_18(256'hE900A90029006900E900A91129006D21E900A90029006900E900A90029006900)
      ,.INIT_RAM_19(256'hE900A90029006900E900A90029006911E900A90029006900E900A90029006900)
      ,.INIT_RAM_1A(256'h0919090909110921091929090911292109190909091109210919090909110921)
      ,.INIT_RAM_1B(256'h0919090909110921090039090911390309190909091109210919090009110900)
      ,.INIT_RAM_1C(256'h1D811D01098149810981AD0909816F211D811D01098149811D811D0109814981)
      ,.INIT_RAM_1D(256'h1D811D01098100001D811D01098100071D811D01098100001D811D0109810000)
      ,.INIT_RAM_1E(256'h1FD11F0109D1898109D11F0109D1AF091FD11F0109D189811FD11F0109D18981)
      ,.INIT_RAM_1F(256'h1FD11F0109D100001FD11F0109D100071FD11F0109D100001FD11F0109D10000)
`endif
  ) ram (
`ifdef NES_4K_AUDIO_SLOTS
    .CLKA(user_clk), .CLKB(user_clk), .CEA(shared_ce && wr), .CEB(shared_ce), .OCE(1'b1),
    .RESETA(1'b0), .RESETB(1'b0), .BLKSELA(3'b000), .BLKSELB(3'b000),
    .ADA({write_row, 1'b0, lanes}), .ADB({read_row, 5'b0}),
    .DI(payload), .DO(raw));
`else
    .CLKA(clk), .CLKB(ram_clk), .CEA(oam_we), .CEB(1'b1), .OCE(1'b1),
    .RESETA(1'b0), .RESETB(1'b0), .BLKSELA(3'b000), .BLKSELB(3'b000),
    .ADA({5'b00100, oam_addr, 4'b0011}), .ADB({1'b0, word_addr, 4'b0000}),
    .DI({24'd0, oam_din}), .DO(q));
`endif
  always @(negedge clk) oam_dout <= q[7:0];
`ifdef NES_4K_AUDIO_SLOTS
  // Apply both contributions atomically. TND addresses never exceed 75.
  reg [15:0] first_term;
  always @(posedge clk) begin
    if (tnd_index[6:5] == 2'b11) first_term <= q[15:0];
    else tnd_value <= first_term + q[15:0];
  end
`else
  always @(posedge clk) tnd_value <= q[15:0];
`endif
endmodule
