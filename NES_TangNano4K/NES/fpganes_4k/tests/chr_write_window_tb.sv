`timescale 1ns/1ps

module chr_write_window_tb;
  reg clk = 0;
  reg ref_clk = 0;
  reg memory_clk = 0;
  // Experimental clock plan: clk_system = 75 MHz / 2.
  always #13.333333 clk = ~clk;
  always #18.5 ref_clk = ~ref_clk;
  always #6.666667 memory_clk = ~memory_clk; // 75 MHz

  reg reset = 1;
  reg raw_reset = 1;
  reg pll_lock = 1;
  reg read_cpu = 0, read_ppu = 0, write_ppu = 0;
  reg [8:0] cycle = 0;
  reg [23:0] addr_ppu = 0;
  reg [7:0] din_ppu = 0;
  reg [23:0] cart_cpu_addr = 0;
  reg [7:0] cart_cpu_din = 0;
  reg cart_cpu_we = 0, cart_cpu_req = 0;
  reg [21:0] cart_cpu_req_addr = 0;
  reg [7:0] cart_cpu_req_data = 0;
  reg cart_cpu_req_we = 0;
  wire cart_cpu_ack;
  reg loader_chr_we = 0, loader_chr_re = 0;
  reg [12:0] loader_chr_addr = 0;
  reg [7:0] loader_chr_wdata = 0;
  wire [7:0] loader_chr_rdata;
  wire [7:0] dout_cpu, dout_ppu;
  wire ps_calib, clk_mctr;
  wire [0:0] hck, hck_n, hrst_n, hcs_n;
  tri [0:0] hrwds;
  tri [7:0] hdq;
  integer ppu_commit_count = 0;

  NES4KMemoryController dut(
    .clk(clk), .ref_clk(ref_clk), .cycle(cycle),
    .read_cpu(read_cpu), .read_ppu(read_ppu), .write_ppu(write_ppu),
    .addr_ppu(addr_ppu), .din_ppu(din_ppu),
    .dout_cpu(dout_cpu), .dout_ppu(dout_ppu),
    .cart_cpu_addr(cart_cpu_addr), .cart_cpu_din(cart_cpu_din),
    .cart_cpu_we(cart_cpu_we), .cart_cpu_req(cart_cpu_req),
    .cart_cpu_req_addr(cart_cpu_req_addr), .cart_cpu_req_data(cart_cpu_req_data),
    .cart_cpu_req_we(cart_cpu_req_we), .cart_cpu_ack(cart_cpu_ack),
    .loader_chr_we(loader_chr_we), .loader_chr_re(loader_chr_re),
    .loader_chr_addr(loader_chr_addr), .loader_chr_wdata(loader_chr_wdata),
    .loader_chr_rdata(loader_chr_rdata),
    .reset(reset), .raw_reset(raw_reset), .clk_dram(memory_clk), .pll_lock(pll_lock),
    .ps_calib(ps_calib), .clk_mctr(clk_mctr),
    .O_hpram_ck(hck), .O_hpram_ck_n(hck_n),
    .IO_hpram_rwds(hrwds), .IO_hpram_dq(hdq),
    .O_hpram_reset_n(hrst_n), .O_hpram_cs_n(hcs_n));

  always @(posedge clk)
    if (dut.chr_ppu_write_commit)
      ppu_commit_count <= ppu_commit_count + 1;

  task automatic loader_write(input [12:0] address, input [7:0] value);
    begin
      @(negedge clk);
      loader_chr_addr = address;
      loader_chr_wdata = value;
      loader_chr_we = 1;
      @(posedge clk); #1;
      loader_chr_we = 0;
    end
  endtask

  task automatic loader_read_check(input [12:0] address,
                                   input [7:0] expected);
    begin
      @(negedge clk);
      loader_chr_addr = address;
      loader_chr_re = 1;
      @(posedge clk); #1;
      if (loader_chr_rdata !== expected)
        $fatal(1, "CHR readback at %h got %h expected %h",
               address, loader_chr_rdata, expected);
      @(negedge clk);
      loader_chr_re = 0;
    end
  endtask

  task automatic test_ppu_write_phase(input integer phase_ns,
                                      input [12:0] address,
                                      input [7:0] value);
    realtime start_time;
    begin
      loader_write(address, ~value);
      @(posedge clk); #0.01;
      case (phase_ns)
        1: #1;
        8: #8;
        16: #16;
        25: #25;
        default: $fatal(1, "unsupported phase %0d", phase_ns);
      endcase
      start_time = $realtime;
      addr_ppu = {9'b100000000, address};
      din_ppu = value;
      ppu_commit_count = 0;
      write_ppu = 1;

      wait (dut.chr_ppu_write_pending === 1'b1);
      #1;
      if (ppu_commit_count != 0)
        $fatal(1, "PPU CHR write committed on the request capture edge");
      @(posedge clk); #1;
      if (ppu_commit_count != 0)
        $fatal(1, "PPU CHR write committed before the late clk_system edge");
      repeat (2) @(posedge clk); #1;
      if (ppu_commit_count != 0) $fatal(1, "Early PPU CHR commit");
      @(posedge clk); #1;
      if (ppu_commit_count != 1)
        $fatal(1, "PPU CHR write did not commit exactly on the fifth sampled edge");
      if (($realtime - start_time) >= 186.667)
        $fatal(1, "PPU CHR write commit was too late for its PPU interval");

      #20;
      write_ppu = 0;
      repeat (2) @(posedge clk);
      #1;
      if (ppu_commit_count != 1)
        $fatal(1, "PPU CHR write duplicated or changed after its interval");
      loader_read_check(address, value);
    end
  endtask

  initial begin
    repeat (3) @(posedge clk);
    raw_reset = 0;
    #1 reset = 0;
    // Sweep the write assertion across most of clk_system's period. The
    // fixed PPU interval is 14 PHY clocks per period = 186.667 ns.
    test_ppu_write_phase(1,  13'h001, 8'h31);
    test_ppu_write_phase(8, 13'h123, 8'h52);
    test_ppu_write_phase(16, 13'h456, 8'h73);
    test_ppu_write_phase(25, 13'h7fe, 8'h94);

    // USER1/JTAG must keep its original one-edge write behavior.
    loader_write(13'h321, 8'hc6);
    loader_read_check(13'h321, 8'hc6);

    // If a loader write arrives on the pending PPU commit edge, loader data
    // wins and stale PPU work must not overwrite it later.
    loader_write(13'h222, 8'h00);
    @(posedge clk); #0.01;
    addr_ppu = {9'b100000000, 13'h222};
    din_ppu = 8'h5a;
    write_ppu = 1;
    wait (dut.chr_ppu_write_pending === 1'b1);
    wait(dut.chr_ppu_write_commit);
    @(negedge clk);
    if (!dut.chr_ppu_write_commit)
      $fatal(1, "test did not reach the pending PPU commit edge");
    loader_chr_addr = 13'h222;
    loader_chr_wdata = 8'he7;
    loader_chr_we = 1;
    @(posedge clk); #1;
    loader_chr_we = 0;
    write_ppu = 0;
    repeat (4) @(posedge clk);
    loader_read_check(13'h222, 8'he7);

    $display("PASS: PPU CHR writes use the late clk_system edge; JTAG writes remain immediate and dominant");
    $finish;
  end
endmodule

// These stubs keep the focused test independent of Gowin's hard SP primitive
// and HyperRAM IP; the CHR write path itself remains the production RTL.
module Gowin_SP_2KBx8(input clk, input oce, input ce, input reset,
                      input wre, input [10:0] ad, input [7:0] din,
                      output reg [7:0] dout);
  reg [7:0] mem [0:2047];
  always @(posedge clk)
    if (ce && wre) mem[ad] <= din;
  always @(posedge clk)
    if (ce && oce) dout <= mem[ad];
endmodule

module HyperRAM_Memory_Interface_Top(
  input clk, input memory_clk, input pll_lock, input rst_n,
  output [0:0] O_hpram_ck, output [0:0] O_hpram_ck_n,
  inout [7:0] IO_hpram_dq, inout [0:0] IO_hpram_rwds,
  output [0:0] O_hpram_cs_n, output [0:0] O_hpram_reset_n,
  input [31:0] wr_data, output [31:0] rd_data,
  output rd_data_valid, input [21:0] addr, input cmd,
  input cmd_en, output clk_out, input [3:0] data_mask,
  output init_calib
);
  assign O_hpram_ck=0, O_hpram_ck_n=1, O_hpram_cs_n=1;
  assign O_hpram_reset_n=rst_n;
  assign rd_data=32'b0, rd_data_valid=1'b0, clk_out=clk,
         init_calib=rst_n && pll_lock;
endmodule
