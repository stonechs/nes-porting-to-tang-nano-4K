`timescale 1ns/1ps
module nes4k_jtag_debug_trim_tb;
  reg clk = 0;
  reg reset = 1;
  reg wb_cyc = 0;
  reg wb_we = 0;
  reg [31:0] wb_addr = 0;
  reg [31:0] wb_wdata = 0;
  wire [31:0] wb_rdata;
  wire wb_ack, wb_error;
  wire [31:0] mapper_flags;
  wire rom_valid;

  always #5 clk = ~clk;

  NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(0)) dut(
    .clk(clk), .reset(reset), .wb_cyc(wb_cyc), .wb_we(wb_we),
    .wb_addr(wb_addr), .wb_wdata(wb_wdata), .wb_rdata(wb_rdata),
    .wb_ack(wb_ack), .wb_error(wb_error),
    .prg_ack_async(1'b0), .prg_rdata_async(8'h00), .chr_rdata(8'h00),
    .probe_sample_count(8'h00), .probe_first_ready_count(8'h00),
    .probe_missed_opportunities(8'h00), .probe_ack_min_ticks(8'h00),
    .probe_ack_max_ticks(8'h00), .probe_ack_sum_ticks(16'h0000),
    .diag_cpu_pc(16'h0000), .diag_cpu_addr(16'h0000),
    .diag_scanline(9'h000), .diag_cycle(9'h000), .diag_ppumask(8'h00),
    .diag_render_enable(2'b00), .diag_cpu_commit(15'h0000),
    .diag_sprite_pixel_count(16'h0000), .diag_runtime_flags(6'h00),
    .mapper_flags(mapper_flags), .rom_valid(rom_valid)
  );

  task automatic access_word(input [31:0] address, input write_enable,
                             input [31:0] write_data,
                             output reg [31:0] read_data,
                             output reg error);
    begin
      @(negedge clk);
      wb_addr = address;
      wb_we = write_enable;
      wb_wdata = write_data;
      wb_cyc = 1;
      do @(posedge clk); while (wb_ack !== 1'b1 && wb_error !== 1'b1);
      #1;
      read_data = wb_rdata;
      error = wb_error;
      @(negedge clk);
      wb_cyc = 0;
      wb_we = 0;
      @(posedge clk);
    end
  endtask

  reg [31:0] value;
  reg error;
  initial begin
    repeat (3) @(posedge clk);
    @(negedge clk);
    reset = 0;

    access_word(32'h0040_0000, 1'b1, 32'hdeadbeef, value, error);
    if (!error) $fatal(1, "HyperRAM overrun must not alias CHR");
    access_word(32'h00c0_2004, 1'b1, 32'h4c53454e, value, error);
    if (!error || rom_valid) $fatal(1, "high address alias");
    access_word(32'h0080_2020, 1'b0, 0, value, error);
    if (!error) $fatal(1, "unused metadata must fail");
    access_word(32'h003f_fffd, 1'b0, 0, value, error);
    if (!error) $fatal(1, "unaligned PRG address");
    access_word(32'h0080_2008, 1'b0, 0, value, error);
    if (!error) $fatal(1, "access probe metadata must be disabled");
    access_word(32'h0080_2010, 1'b0, 0, value, error);
    if (!error) $fatal(1, "runtime debug metadata must be disabled");

    access_word(32'h0080_2000, 1'b1, 32'h0000_00A5, value, error);
    if (error) $fatal(1, "mapper metadata write must remain available");
    access_word(32'h0080_2000, 1'b0, 0, value, error);
    if (error || value !== 32'h0000_00A5)
      $fatal(1, "mapper metadata read mismatch: %08X", value);
    access_word(32'h0080_2004, 1'b1, 32'h4C53_454E, value, error);
    if (error) $fatal(1, "ROM valid metadata write must remain available");
    access_word(32'h0080_2004, 1'b0, 0, value, error);
    if (error || !rom_valid || value !== 32'h4C53_454E)
      $fatal(1, "ROM valid metadata mismatch: %08X", value);

    $display("PASS: runtime debug metadata removed; ROM metadata access retained");
    $finish;
  end
endmodule
