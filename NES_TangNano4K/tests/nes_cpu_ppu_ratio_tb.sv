`timescale 1ns/1ps

module nes_cpu_ppu_ratio_tb;
  reg user_clk = 0;
  reg divider_reset = 1;
  reg reset_request = 1;
  wire ppu_clk;
  wire reset_nes;
  wire run_nes;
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
  integer cpu_enables = 0;
  integer ppu_ticks = 0;

  always #6.666667 user_clk = ~user_clk; // 75 MHz HyperRAM user clock

  NESClockGen clock_gen(
    .user_clk(user_clk),
    .divider_reset(divider_reset),
    .reset_request(reset_request),
    .ppu_clk(ppu_clk),
    .reset_nes(reset_nes),
    .run_nes(run_nes)
  );

  NES #(.USE_LOGIC_MICROCODE(1), .USE_HYPERRAM_HANDSHAKE(1)) dut(
    .clk(ppu_clk), .reset(reset_nes), .ce(run_nes), .ppu_frame_start(1'b0),
    .mapper_flags(32'b0), .sample(sample), .color(color),
    .joypad_strobe(joypad_strobe), .joypad_clock(joypad_clock),
    .joypad_data(2'b0), .audio_channels(5'b0),
    .chr_linaddr(chr_linaddr), .memory_read_cpu(memory_read_cpu),
    .memory_din_cpu(8'hEA), .memory_read_ppu(memory_read_ppu),
    .memory_din_ppu(8'h00), .chr_write(chr_write), .chr_from_ppu(chr_from_ppu),
    .cycle(ppu_cycle), .scanline(scanline), .addr(addr),
    .prg_linaddr(prg_linaddr), .prg_din(prg_din),
    .prg_read(prg_read), .prg_write(prg_write),
    .cpu_cycle_counter(cpu_cycle_counter), .dbgadr(dbgadr), .dbgctr(dbgctr),
    .txs(txs), .rxs(1'b1), .hyperram_ack(1'b0),
    .hyperram_req(hyperram_req), .hyperram_addr(hyperram_addr),
    .hyperram_data(hyperram_data), .hyperram_we(hyperram_we),
    .sprite_pixel_count(), .ppu_render_enable(), .ppu_oam_write_count(),
    .ppu_selected_sprite_seen(), .dbg_core_read(), .ppu_sprite0_hit(),
    .dbg_test_result(), .dbg_ppumask_last(), .dbg_ppumask_write_count(),
    .dbg_case_sprite_pixel_seen(), .dbg_case_bg_overlap_seen(),
    .dbg_case_sprite0_hit_seen(), .dbg_case_overflow_seen(),
    .dbg_status_read_seen(), .dbg_status_bit(), .dbg_eval_state(),
    .dbg_eval_oam_ptr(), .dbg_eval_scanline(), .dbg_eval_cycle(),
    .dbg_eval_ppu_status(), .dbg_eval_overflow_at_read()
  );

  initial begin
    repeat (4) @(posedge user_clk);
    #2 divider_reset = 0;
    repeat (4) @(posedge ppu_clk);
    reset_request = 0;
    wait (reset_nes == 1'b0);

    // First active PPU edge after reset; then check the 1:3 CPU schedule.
    @(posedge ppu_clk);
    #2;
    if (cpu_cycle_counter !== 2'd1 || ppu_cycle !== 9'd1)
      $fatal(1, "Unexpected first active NES tick: CPU phase=%0d PPU cycle=%0d", cpu_cycle_counter, ppu_cycle);
    ppu_ticks = 1;

    repeat (119) begin
      @(negedge ppu_clk);
      if (dut.apu_ce)
        cpu_enables = cpu_enables + 1;
      @(posedge ppu_clk);
      #2;
      ppu_ticks = ppu_ticks + 1;
      if (cpu_cycle_counter !== (ppu_ticks % 3))
        $fatal(1, "CPU phase did not advance once per three PPU ticks at tick %0d", ppu_ticks);
      if (ppu_cycle !== ppu_ticks[8:0])
        $fatal(1, "PPU did not advance once per clock edge at tick %0d (cycle=%0d)", ppu_ticks, ppu_cycle);
    end

    if (cpu_enables != 40)
      $fatal(1, "Observed %0d CPU enables across 120 PPU ticks, expected 40", cpu_enables);
    if (run_nes !== 1'b1)
      $fatal(1, "NES clock enable was not continuously asserted");

    $display("PASS: PPU advances every 5.357 MHz tick; CPU enable is once per 3 PPU ticks");
    $finish;
  end
endmodule
