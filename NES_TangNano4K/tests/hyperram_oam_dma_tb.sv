`timescale 1ns/1ps

module hyperram_oam_dma_tb #(parameter bit ENABLE_DMC=1);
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
  wire [31:0] dbg_source;
  wire [31:0] dbg_readback;
  wire txs, hyperram_req, hyperram_we;
  wire [21:0] hyperram_addr;
  wire [7:0] hyperram_data;
  wire [15:0] sprite_pixel_count, oam_write_count;
  wire [1:0] render_enable;
  wire selected_sprite_seen;

  logic [7:0] prg_rom [0:16383];
  logic [7:0] cpu_ram [0:2047];
  logic [7:0] cpu_ram_q = 0;
  logic [7:0] hyper_read_data = 0;
  logic hyperram_ack = 0;
  logic [21:0] active_addr = 0;
  logic [1:0] req_sync = 0;
  logic request_active = 0;
  integer service_delay = 0;
  integer accepted_requests = 0;
  integer dma_hyper_reads = 0;
  integer dma_oam_writes = 0;
  integer waited_user_cycles = 0;
  integer dma_ack_even_phase = 0;
  integer dma_ack_odd_phase = 0;
  logic saw_dma = 0;
  logic [7:0] memory_din_cpu;
  integer boot_trace_lines = 0;

  logic [1:0] mem_divider = 0;
  logic core_reset = 1;
  always @(posedge user_clk) begin
    if (core_reset) mem_divider <= 0;
    else mem_divider <= mem_divider + 1'b1;
  end
  wire mem_clk = mem_divider[1];

  NESClockGen clock_gen(
    .user_clk(user_clk), .divider_reset(divider_reset),
    .reset_request(reset_request), .ppu_clk(ppu_clk),
    .reset_nes(reset_nes), .run_nes(run_nes)
  );

  wire cpu_local = prg_linaddr[21:18] == 4'hE;
  // Match NES4KMemoryController: its registered response byte and level ACK
  // are both updated on the HyperRAM user_clk edge. Do not add a /4 capture
  // stage here; the board top feeds this byte directly to the NES PRG mux.
  assign memory_din_cpu = cpu_local ? cpu_ram_q : hyper_read_data;

  // Small synchronous model for the CPU-local BSRAM window. The DMA source
  // page under test is $80, so its reads must use the HyperRAM request path.
  always @(posedge mem_clk) begin
    if (cpu_local) begin
      if (prg_write) cpu_ram[prg_linaddr[10:0]] <= prg_din;
      cpu_ram_q <= cpu_ram[prg_linaddr[10:0]];
    end
  end

  // Behavioral single-outstanding HyperRAM service. REQ is synchronized into
  // the memory clock, data is returned after a variable latency, and ACK stays
  // high until the NES side drops REQ, matching the real level handshake.
  always @(posedge user_clk) begin
    if (reset_nes) begin
      req_sync <= 0;
      request_active <= 0;
      service_delay <= 0;
      active_addr <= 0;
      hyperram_ack <= 0;
      hyper_read_data <= 0;
      accepted_requests <= 0;
      dma_hyper_reads <= 0;
      waited_user_cycles <= 0;
    end else begin
      req_sync <= {req_sync[0], hyperram_req};

      if (saw_dma && hyperram_req && !hyperram_ack && dut.hyperram_wait)
        waited_user_cycles <= waited_user_cycles + 1;

      if (!req_sync[1]) begin
        request_active <= 0;
        hyperram_ack <= 0;
        service_delay <= 0;
      end else if (!request_active && !hyperram_ack) begin
        active_addr <= hyperram_addr;
        request_active <= 1;
        accepted_requests <= accepted_requests + 1;
        // Give successive transfers different response delays to expose any
        // stale-data or ACK/address alignment errors in the DMA read path.
        service_delay <= 39 + ((accepted_requests % 5) * 11);

        if (saw_dma && accepted_requests < 12)
          $display("Hyper request #%0d addr=%06x cpu=%04x dma=%04x enable/read=%b/%b state=%b",
                   accepted_requests, hyperram_addr, dut.cpu_addr,
                   dut.dma_aout, dut.dma_aout_enable, dut.dma_read,
                   dut.dma.spr_state);
        if (saw_dma && dut.dma_aout_enable && dut.dma_read) begin
          if (dut.dma_aout[15:8] !== 8'h80)
            $fatal(1, "DMA source page changed: %04x", dut.dma_aout);
          if (hyperram_addr[21:8] !== 0 ||
              hyperram_addr[7:0] !== dma_hyper_reads[7:0])
            $fatal(1, "DMA HyperRAM address[%0d]=%06x, expected physical %06x",
                   dma_hyper_reads, hyperram_addr, dma_hyper_reads[7:0]);
          dma_hyper_reads <= dma_hyper_reads + 1;
        end else if (saw_dma && accepted_requests < 32) begin
          $display("Non-DMA HyperRAM request during DMA setup/after transfer: addr=%06x cpu=%04x dma_enable=%b dma_read=%b state=%b",
                   hyperram_addr, dut.cpu_addr, dut.dma_aout_enable,
                   dut.dma_read, dut.dma.spr_state);
        end
      end else if (request_active && !hyperram_ack) begin
        if (service_delay > 0)
          service_delay <= service_delay - 1;
        else begin
          hyper_read_data <= prg_rom[active_addr[13:0]];
          hyperram_ack <= 1;
          request_active <= 0;
          if (saw_dma && accepted_requests < 12)
            $display("Hyper ACK addr=%06x data=%02x dma=%04x enable/read=%b/%b",
                     active_addr, prg_rom[active_addr[13:0]], dut.dma_aout,
                     dut.dma_aout_enable, dut.dma_read);
        end
      end
    end
  end

  NES #(.USE_LOGIC_MICROCODE(1), .USE_HYPERRAM_HANDSHAKE(1), .ENABLE_DMC(ENABLE_DMC)) dut(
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
    .dbg_source(dbg_source), .dbg_rom_data(), .dbg_ram_write(), .dbg_readback(dbg_readback),
    .txs(txs), .rxs(1'b1), .hyperram_ack(hyperram_ack),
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
    if (!reset_nes && dut.apu_ce && boot_trace_lines < 96 &&
        (addr >= 16'hfffc || addr == 16'hc000 || addr == 16'hc001 || addr == 16'h4014)) begin
      $display("CPU_BOOT t=%0t pc=%04x addr=%04x cpu_din=%02x resp=%02x req=%b haddr=%06x busy=%b ack=%b ack_seen=%b wait=%b cpu_ce=%b",
               $time, dut.cpu_debug_pc, addr, dut.from_data_bus,
               hyper_read_data, hyperram_req, hyperram_addr,
               dut.hyperram_busy, hyperram_ack, dut.hyperram_ack_seen,
               dut.hyperram_wait, dut.apu_ce && !dut.pause_cpu && !dut.hyperram_wait);
      boot_trace_lines = boot_trace_lines + 1;
    end
    if (dut.apu_ce && dut.dma_hyper_read_pending && dut.hyperram_busy &&
        dut.hyperram_req && hyperram_ack) begin
      if (dut.odd_or_even) dma_ack_odd_phase = dma_ack_odd_phase + 1;
      else dma_ack_even_phase = dma_ack_even_phase + 1;
    end
    if (!reset_nes && addr == 16'h4014 && dut.mw_int) begin
      if (!saw_dma) begin
        if (dut.cpu_dout !== 8'h80)
          $fatal(1, "test ROM setup failed: $4014 page=%02x, expected $80", dut.cpu_dout);
        saw_dma = 1;
        $display("DMA trigger: page=%02x at %0t", dut.cpu_dout, $time);
      end
    end
    if (saw_dma && dut.ppu_cs && dut.mw_ppu && addr == 16'h2004) begin
      if (dma_oam_writes >= 256)
        $fatal(1, "unexpected extra OAM DMA write");
      if (dma_oam_writes < 4)
        $display("OAM[%0d] write=%02x expected=%02x source=%04x data_bus=%02x ack=%b/%b wait=%b",
                 dma_oam_writes, dut.dbus, prg_rom[dma_oam_writes], dut.dma_aout,
                 dut.from_data_bus, dut.hyperram_req, hyperram_ack,
                 dut.hyperram_wait);
      if (dut.dbus !== prg_rom[dma_oam_writes])
        $fatal(1, "OAM write[%0d]=%02x expected HyperRAM byte %02x",
               dma_oam_writes, dut.dbus, prg_rom[dma_oam_writes]);
      dma_oam_writes = dma_oam_writes + 1;
    end
  end

  initial begin
    for (int i = 0; i < 16384; i++)
      prg_rom[i] = 8'((i * 37) + 11);
    for (int i = 0; i < 2048; i++) cpu_ram[i] = 0;

    // NROM-128 reset code: trigger DMA from page $80, then stay in a loop.
    prg_rom[0] = 8'hA9; prg_rom[1] = 8'h80;       // LDA #$80
    prg_rom[2] = 8'h8D; prg_rom[3] = 8'h14; prg_rom[4] = 8'h40; // STA $4014
    prg_rom[5] = 8'h4C; prg_rom[6] = 8'h05; prg_rom[7] = 8'h80; // JMP $8005
    prg_rom[14'h1FFC] = 8'h00; prg_rom[14'h1FFD] = 8'hC0;
    prg_rom[14'h3FFC] = 8'h00; prg_rom[14'h3FFD] = 8'hC0;

    repeat (8) @(posedge user_clk);
    @(negedge user_clk) core_reset = 0;
    // Model clk_21 running during ROM preparation while NESClockGen is held
    // reset, as it is on the board before show_nes releases the PPU clock.
    repeat (13) @(posedge user_clk);
    @(negedge user_clk) begin divider_reset = 0; reset_request = 0; end

    wait (dma_oam_writes == 256);
    repeat (12) @(posedge ppu_clk);
    if (dma_hyper_reads != 256)
      $fatal(1, "expected 256 HyperRAM DMA reads, got %0d", dma_hyper_reads);
    if (waited_user_cycles < 256)
      $fatal(1, "HyperRAM wait path was not exercised sufficiently: %0d", waited_user_cycles);
    if (dma_ack_even_phase == 0 || dma_ack_odd_phase == 0)
      $fatal(1, "expected DMA HyperRAM ACKs in both phases; even=%0d odd=%0d",
             dma_ack_even_phase, dma_ack_odd_phase);
    if (dut.dma_aout_enable)
      $fatal(1, "DMA bus was not released after the 256-byte transfer");
    for (int i = 0; i < 256; i++) begin
      if (dut.ppu.sprite_ram.oam[i] !== (((i & 3) == 2) ? (prg_rom[i] & 8'hE3) : prg_rom[i]))
        $fatal(1, "OAM storage[%0d]=%02x expected %02x",
               i, dut.ppu.sprite_ram.oam[i],
               ((i & 3) == 2) ? (prg_rom[i] & 8'hE3) : prg_rom[i]);
    end
    $display("PASS: HyperRAM-backed $80 page DMA read 256 bytes with variable ACK latency; OAM contents match; HyperRAM wait cycles=%0d requests=%0d ACK phases even/odd=%0d/%0d",
             waited_user_cycles, accepted_requests, dma_ack_even_phase, dma_ack_odd_phase);
    $finish;
  end

  initial begin
    #5ms;
    $fatal(1, "timeout: DMA writes=%0d HyperRAM DMA reads=%0d requests=%0d",
           dma_oam_writes, dma_hyper_reads, accepted_requests);
  end
endmodule
