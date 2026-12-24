`timescale 1ns/1ps

module sprite_dma_tb;
  logic clk = 0;
  always #5 clk = ~clk;

  logic reset = 1;
  logic [1:0] cpu_cycle = 0;
  logic odd_cycle = 0;
  logic trigger = 0;
  wire apu_ce = cpu_cycle == 2;
  always @(posedge clk) begin
    if (reset) begin
      cpu_cycle <= 0;
      odd_cycle <= 0;
    end else if (apu_ce) begin
      cpu_cycle <= 0;
      odd_cycle <= !odd_cycle;
    end else begin
      cpu_cycle <= cpu_cycle + 1'b1;
    end
  end

  logic [7:0] cpu_ram [0:2047];
  logic [7:0] cpu_ram_q = 0;
  logic [7:0] extra_read_q = 0;
  wire [15:0] old_addr, fixed_addr;
  wire old_enable, fixed_enable, old_read, fixed_read;
  wire [7:0] old_write_data, fixed_write_data;
  wire old_pause, fixed_pause, old_ack, fixed_ack;
  wire old_source_local = old_enable && old_addr < 16'h2000;
  wire fixed_source_local = fixed_enable && fixed_addr < 16'h2000;
  wire [21:0] old_prg_addr = old_source_local ? {11'b11100000000, old_addr[10:0]} : {7'b0, old_addr[14:0]};
  wire [21:0] fixed_prg_addr = fixed_source_local ? {11'b11100000000, fixed_addr[10:0]} : {7'b0, fixed_addr[14:0]};
  logic [7:0] old_oam [0:255];
  logic [7:0] fixed_oam [0:255];
  int old_count = 0;
  int fixed_count = 0;

  DmaController old_dma(
    .clk(clk), .ce(apu_ce), .reset(reset), .odd_cycle(odd_cycle),
    .sprite_trigger(trigger), .dmc_trigger(1'b0), .cpu_read(1'b1),
    .data_from_cpu(8'h02), .data_from_ram(extra_read_q), .dmc_dma_addr(16'h0000),
    .aout(old_addr), .aout_enable(old_enable), .read(old_read),
    .data_to_ram(old_write_data), .dmc_ack(old_ack), .pause_cpu(old_pause), .sprite_dma_addr()
  );

  DmaController fixed_dma(
    .clk(clk), .ce(apu_ce), .reset(reset), .odd_cycle(odd_cycle),
    .sprite_trigger(trigger), .dmc_trigger(1'b0), .cpu_read(1'b1),
    .data_from_cpu(8'h02), .data_from_ram(cpu_ram_q), .dmc_dma_addr(16'h0000),
    .aout(fixed_addr), .aout_enable(fixed_enable), .read(fixed_read),
    .data_to_ram(fixed_write_data), .dmc_ack(fixed_ack), .pause_cpu(fixed_pause), .sprite_dma_addr()
  );

  initial begin
    for (int i = 0; i < 2048; i++) cpu_ram[i] = 8'(i * 37 + 11);
    repeat (2) @(posedge clk);
    @(negedge clk) reset = 0;

    // Trigger the same $4014 write both cycles before CPU read resumes.
    wait (apu_ce);
    @(negedge clk) trigger = 1;
    @(posedge clk);
    @(negedge clk) trigger = 0;

    // Model the synchronous 2 KiB Gowin BSRAM read port and the old extra
    // top-level capture, which was enabled only on cpu_cycle == 0.
    repeat (10000) begin
      @(posedge clk);
      if (old_source_local) cpu_ram_q <= cpu_ram[old_prg_addr[10:0]];
      if (old_source_local && cpu_cycle == 0 && old_read) extra_read_q <= cpu_ram_q;

      if (cpu_cycle == 0 && old_enable && old_addr == 16'h2004 && !old_read) begin
        if (old_count < 256) old_oam[old_count] = old_write_data;
        old_count++;
      end
      if (cpu_cycle == 0 && fixed_enable && fixed_addr == 16'h2004 && !fixed_read) begin
        if (fixed_count < 256) fixed_oam[fixed_count] = fixed_write_data;
        fixed_count++;
      end

      if (old_count == 256 && fixed_count == 256) break;
    end

    if (old_count != 256 || fixed_count != 256)
      $fatal(1, "DMA transaction count mismatch: old=%0d fixed=%0d", old_count, fixed_count);

    for (int i = 0; i < 256; i++) begin
      if (fixed_oam[i] !== cpu_ram[i])
        $fatal(1, "direct BSRAM path mismatch at OAM[%0d]: got %02x expected %02x", i, fixed_oam[i], cpu_ram[i]);
    end
    if (old_oam[1] === cpu_ram[1])
      $fatal(1, "legacy extra capture unexpectedly passed the DMA data check");
    $display("PASS: direct synchronous BSRAM output copies all 256 DMA bytes; legacy extra capture is one byte stale (first=%02x, expected=%02x)", old_oam[0], cpu_ram[0]);
    $finish;
  end
endmodule
