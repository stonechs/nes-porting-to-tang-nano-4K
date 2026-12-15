`timescale 1ns/1ps
module nes4k_jtag_runtime_meta_tb;
  reg clk = 0;
  reg reset = 1;
  reg wb_cyc = 0;
  reg wb_we = 0;
  reg [31:0] wb_addr = 0;
  reg [31:0] wb_wdata = 0;
  wire [31:0] wb_rdata;
  wire wb_ack, wb_error;
  wire prg_req;
  wire [21:0] prg_addr;
  wire [7:0] prg_wdata;
  wire prg_we;
  wire chr_we, chr_re;
  wire [12:0] chr_addr;
  wire [7:0] chr_wdata;
  wire [31:0] mapper_flags;
  wire rom_valid;
  reg [15:0] diag_cpu_pc = 16'hC123, diag_cpu_addr = 16'h8000;
  reg [8:0] diag_scanline = 9'd239, diag_cycle = 9'd321;
  reg [7:0] diag_ppumask = 8'h1E;
  reg [1:0] diag_render_enable = 2'b11;
  reg [14:0] diag_cpu_commit = 15'h1234;
  reg [15:0] diag_sprite_pixel_count = 16'hCAFE;
  reg [5:0] diag_runtime_flags = 6'b101101;

  always #5 clk = ~clk;

  NES4KJtagRomBridge dut(
    .clk(clk), .reset(reset), .wb_cyc(wb_cyc), .wb_we(wb_we),
    .wb_addr(wb_addr), .wb_wdata(wb_wdata), .wb_rdata(wb_rdata),
    .wb_ack(wb_ack), .wb_error(wb_error), .prg_req(prg_req),
    .prg_addr(prg_addr), .prg_wdata(prg_wdata), .prg_we(prg_we),
    .prg_ack_async(1'b0), .prg_rdata_async(8'h00),
    .chr_we(chr_we), .chr_re(chr_re), .chr_addr(chr_addr),
    .chr_wdata(chr_wdata), .chr_rdata(8'h00),
    .mapper_flags(mapper_flags), .rom_valid(rom_valid),
    .probe_sample_count(8'd0), .probe_first_ready_count(8'd0),
    .probe_missed_opportunities(8'd0), .probe_ack_min_ticks(8'd0),
    .probe_ack_max_ticks(8'd0), .probe_ack_sum_ticks(16'd0),
    .diag_cpu_pc(diag_cpu_pc), .diag_cpu_addr(diag_cpu_addr),
    .diag_scanline(diag_scanline), .diag_cycle(diag_cycle),
    .diag_ppumask(diag_ppumask), .diag_render_enable(diag_render_enable),
    .diag_cpu_commit(diag_cpu_commit),
    .diag_sprite_pixel_count(diag_sprite_pixel_count),
    .diag_runtime_flags(diag_runtime_flags)
  );

  task automatic read_word(input [31:0] address, output reg [31:0] value);
    begin
      @(negedge clk);
      wb_addr = address;
      wb_we = 0;
      wb_cyc = 1;
      do @(posedge clk); while (wb_ack !== 1'b1);
      #1 value = wb_rdata;
      @(negedge clk);
      wb_cyc = 0;
      @(posedge clk);
    end
  endtask

  task automatic write_word(input [31:0] address, input [31:0] value);
    begin
      @(negedge clk);
      wb_addr = address;
      wb_wdata = value;
      wb_we = 1;
      wb_cyc = 1;
      do @(posedge clk); while (wb_ack !== 1'b1);
      #1;
      if (!wb_error) $fatal(1, "runtime metadata write was not rejected");
      @(negedge clk);
      wb_cyc = 0;
      wb_we = 0;
      @(posedge clk);
    end
  endtask

  reg [31:0] value;
  initial begin
    repeat (3) @(posedge clk);
    @(negedge clk);
    reset = 0;

    read_word(32'h0001_2010, value);
    if (value !== 32'hC123_8000)
      $fatal(1, "CPU runtime metadata mismatch: %08X", value);
    read_word(32'h0001_2014, value);
    if (value !== {9'd239, 9'd321, 8'h1E, 2'b11, 4'b1101})
      $fatal(1, "PPU runtime metadata mismatch: %08X", value);
    read_word(32'h0001_2018, value);
    if (value !== {1'b0, 15'h1234, 16'hCAFE})
      $fatal(1, "runtime stats metadata mismatch: %08X", value);
    read_word(32'h0001_201C, value);
    if (value !== {26'b0, 6'b101101})
      $fatal(1, "runtime flags metadata mismatch: %08X", value);
    write_word(32'h0001_2010, 32'h0);

    $display("PASS: USER1 reads CPU/PPU runtime snapshots and rejects writes");
    $finish;
  end
endmodule
