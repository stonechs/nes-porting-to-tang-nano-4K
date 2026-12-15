`timescale 1ns/1ps

module sprite_ram_system_tb;
  logic user_clk = 0;
  always #6.289308 user_clk = ~user_clk;

  logic divider_reset = 1;
  logic reset_request = 1;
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
  wire [15:0] sprite_pixel_count, oam_write_count;
  wire [1:0] render_enable;
  wire selected_sprite_seen;

  logic [7:0] prg_rom [0:16383];
  logic [7:0] cpu_ram [0:2047];
  logic [7:0] cpu_ram_q = 0;
  logic [7:0] cpu_read_q = 0;
  logic capture_dma = 0;
  integer dma_writes = 0;
  integer local_ram_writes = 0;
  integer oam_reads = 0;
  logic saw_dma = 0;
  logic [7:0] read_values [0:3];

  // Match the actual board clock relationship: BSRAM and the top-level data
  // capture use clk_mctr/4 (19.875 MHz); the NES state machine runs from the
  // independent fractional PPU clock (about 5.355 MHz).
  logic [1:0] mem_divider = 0;
  always @(posedge user_clk) mem_divider <= mem_divider + 1'b1;
  wire mem_clk = mem_divider[1];

  NESClockGen clock_gen(
    .user_clk(user_clk), .divider_reset(divider_reset),
    .reset_request(reset_request), .ppu_clk(ppu_clk),
    .reset_nes(reset_nes), .run_nes(run_nes)
  );

  wire cpu_local = prg_linaddr[21:18] == 4'hE;
  wire [7:0] cpu_local_data = cpu_ram_q;
  wire [7:0] cart_data = prg_rom[prg_linaddr[13:0]];
  wire [7:0] memory_din_cpu = cpu_local ? cpu_local_data : cart_data;

  always @(posedge mem_clk) begin
    if (cpu_local) begin
      if (prg_write) begin
        cpu_ram[prg_linaddr[10:0]] <= prg_din;
        if (prg_linaddr[10:0] >= 11'h200 && prg_linaddr[10:0] <= 11'h203)
          local_ram_writes <= local_ram_writes + 1;
      end
      cpu_ram_q <= cpu_ram[prg_linaddr[10:0]];
      if (memory_read_cpu) cpu_read_q <= cpu_ram_q;
    end else if (memory_read_cpu) begin
      cpu_read_q <= cart_data;
    end
  end

  NES #(.USE_LOGIC_MICROCODE(1), .USE_HYPERRAM_HANDSHAKE(0)) dut(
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
    .txs(txs), .rxs(1'b1), .hyperram_ack(1'b0),
    .hyperram_req(hyperram_req), .hyperram_addr(hyperram_addr),
    .hyperram_data(hyperram_data), .hyperram_we(hyperram_we),
    .sprite_pixel_count(sprite_pixel_count), .ppu_render_enable(render_enable),
    .ppu_oam_write_count(oam_write_count), .ppu_selected_sprite_seen(selected_sprite_seen),
    .dbg_source(), .dbg_rom_data(), .dbg_ram_write(), .dbg_readback(),
    .dbg_core_read(), .ppu_sprite0_hit(), .dbg_test_result(),
    .dbg_ppumask_last(), .dbg_ppumask_write_count(),
    .dbg_case_sprite_pixel_seen(), .dbg_case_bg_overlap_seen(),
    .dbg_case_sprite0_hit_seen(), .dbg_case_overflow_seen(),
    .dbg_status_read_seen(), .dbg_status_bit(), .dbg_eval_state(),
    .dbg_eval_oam_ptr(), .dbg_eval_scanline(), .dbg_eval_cycle(),
    .dbg_eval_ppu_status(), .dbg_eval_overflow_at_read()
  );

  always @(posedge ppu_clk) begin
    if (!reset_nes && addr == 16'h4014 && dut.mw_int) begin
      saw_dma <= 1;
      capture_dma <= 1;
      $display("DMA trigger at %0t; page=%02x", $time, dut.cpu_dout);
    end
    if (capture_dma && dut.ppu_cs && dut.mw_ppu && addr == 16'h2004) begin
      if (dma_writes < 4)
        $display("DMA OAM write[%0d]=%02x source_addr=%04x phase=%0d", dma_writes,
                 dut.dbus, dut.dma_aout, cpu_cycle_counter);
      dma_writes <= dma_writes + 1;
    end
  end

  always @(negedge ppu_clk) begin
    if (saw_dma && !dut.dma_aout_enable && dut.ppu_cs && dut.mr_ppu && addr == 16'h2004) begin
      if (oam_reads < 4) begin
        read_values[oam_reads] = dut.from_data_bus;
        $display("CPU $2004 read[%0d]=%02x oam_ptr=%02x raw_oam=%02x",
                 oam_reads, dut.from_data_bus, dut.ppu.sprite_ram.oam_ptr,
                 dut.ppu.sprite_ram.oam[dut.ppu.sprite_ram.oam_ptr]);
      end
      oam_reads = oam_reads + 1;
    end
  end

  initial begin
    $readmemh("sprite_ram_prg.hex", prg_rom);
    for (int i = 0; i < 2048; i++) cpu_ram[i] = 0;
    repeat (8) @(posedge user_clk);
    @(negedge user_clk) divider_reset = 0;
    repeat (12) @(posedge user_clk);
    reset_request = 0;

    // The ROM waits 50 ms and one vblank before running its tests.
    wait (saw_dma);
    wait (dma_writes >= 256);
    wait (oam_reads >= 4);
    repeat (6) @(posedge ppu_clk);
    $display("RESULT: source=%02x,%02x,%02x,%02x oam=%02x,%02x,%02x,%02x reads=%0d writes=%0d local_writes=%0d dma_busy=%b",
      cpu_ram[11'h200], cpu_ram[11'h201], cpu_ram[11'h202], cpu_ram[11'h203],
      dut.ppu.sprite_ram.oam[0], dut.ppu.sprite_ram.oam[1],
      dut.ppu.sprite_ram.oam[2], dut.ppu.sprite_ram.oam[3],
      oam_reads, dma_writes, local_ram_writes, dut.dma_aout_enable);
    if (dma_writes != 256)
      $fatal(1, "expected 256 actual PPU $2004 writes, got %0d", dma_writes);
    if (cpu_ram[11'h200] !== 8'h12 || cpu_ram[11'h201] !== 8'h82 ||
        cpu_ram[11'h202] !== 8'he3 || cpu_ram[11'h203] !== 8'h78)
      $fatal(1, "ROM did not initialize expected CPU RAM source bytes");
    if (read_values[0] !== 8'h12 || read_values[1] !== 8'h82 ||
        read_values[2] !== 8'he3 || read_values[3] !== 8'h78)
      $fatal(1, "CPU reads after DMA did not return expected OAM bytes");
    $finish;
  end
endmodule
