`timescale 1ns/1ps
module nes4k_jtag_rom_reset_tb;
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
  wire [31:0] prg_wdata;
  wire prg_we;
  reg prg_ack_async = 0;
  reg [31:0] prg_rdata_async = 0;
  wire chr_we, chr_re;
  wire [12:0] chr_addr;
  wire [7:0] chr_wdata;
  reg [7:0] chr_rdata = 0;
  wire [31:0] mapper_flags;
  wire rom_valid;

  always #5 clk = ~clk;

  NES4KJtagRomBridge dut(
    .clk(clk), .reset(reset), .wb_cyc(wb_cyc), .wb_we(wb_we),
    .wb_addr(wb_addr), .wb_wdata(wb_wdata), .wb_rdata(wb_rdata),
    .wb_ack(wb_ack), .wb_error(wb_error), .prg_req(prg_req),
    .prg_addr(prg_addr), .prg_wdata(prg_wdata), .prg_we(prg_we),
    .prg_ack_async(prg_ack_async), .prg_rdata_async(prg_rdata_async),
    .chr_we(chr_we), .chr_re(chr_re), .chr_addr(chr_addr),
    .chr_wdata(chr_wdata), .chr_rdata(chr_rdata),
    .mapper_flags(mapper_flags), .rom_valid(rom_valid),
    .probe_sample_count(8'd0), .probe_first_ready_count(8'd0),
    .probe_missed_opportunities(8'd0), .probe_ack_min_ticks(8'd0),
    .probe_ack_max_ticks(8'd0), .probe_ack_sum_ticks(16'd0),
    .diag_cpu_pc(16'd0), .diag_cpu_addr(16'd0), .diag_scanline(9'd0),
    .diag_cycle(9'd0), .diag_ppumask(8'd0), .diag_render_enable(2'd0),
    .diag_cpu_commit(15'd0), .diag_sprite_pixel_count(16'd0), .diag_runtime_flags(6'd0)
  );

  task automatic write_word(input [31:0] address, input [31:0] value);
    begin
      @(negedge clk);
      wb_addr = address;
      wb_wdata = value;
      wb_we = 1;
      wb_cyc = 1;
      do @(posedge clk); while (wb_ack !== 1'b1);
      @(negedge clk);
      wb_cyc = 0;
      wb_we = 0;
      @(posedge clk);
    end
  endtask

  initial begin
    repeat (3) @(posedge clk);
    @(negedge clk);
    reset = 0;

    write_word(32'h0001_2004, 32'h4c53_454e);
    if (rom_valid !== 1'b1) $fatal(1, "ROM_VALID did not assert after final metadata write");

    @(negedge clk);
    reset = 1;
    repeat (3) @(posedge clk);
    #1;
    if (rom_valid !== 1'b1) $fatal(1, "ROM_VALID was lost on user reset");
    @(negedge clk);
    reset = 0;

    @(negedge clk);
    wb_addr = 0;
    wb_wdata = 32'h1234_5678;
    wb_we = 1;
    wb_cyc = 1;
    wait (prg_req === 1'b1);
    #1;
    if (rom_valid !== 1'b0) $fatal(1, "new PRG write did not invalidate the old ROM");

    $display("PASS: reset retains loaded ROM; a new PRG load invalidates it");
    $finish;
  end
endmodule
