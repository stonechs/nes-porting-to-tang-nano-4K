`timescale 1ns/1ps
module jtag_busy_guard_tb;
 reg clk=0, rst=1, tck=1, tdi=0, cap=0, upd=0, user1=0;
 always #5 clk=~clk;
 jtag_user1_word_loader_sync_ip dut(.i_sys_clk(clk),.i_rst(rst),
   .i_jtag_tck(tck),.i_jtag_tdi(tdi),.i_jtag_capture_shift(cap),
   .i_jtag_update(upd),.i_jtag_user1(user1),.i_jtag_user2(1'b0),
   .i_wb_rdt(32'hdeadbeef),.i_wb_ack(1'b0),.i_wb_error(1'b0));
 initial begin
  repeat(5) @(negedge clk); rst=0;
  @(negedge clk);
  dut.scan_shift_user1=33'h012345678;
  force dut.token_busy=1'b1;
  user1=1; cap=1;
  repeat(8) @(negedge clk);
  tck=0;
  repeat(8) @(negedge clk);
  if(dut.scan_shift_user1 !== 33'h012345678) $fatal(1,"busy payload overwritten");
  if(dut.scan_phase != 3) $fatal(1,"expected scan drop");
  release dut.token_busy;
  $display("busy guard PASS"); $finish;
 end
endmodule
