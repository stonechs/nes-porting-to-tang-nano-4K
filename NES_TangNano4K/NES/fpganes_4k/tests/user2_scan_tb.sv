`timescale 1ns/1ps
module user2_scan_tb;
 reg sys_clk=0, rst=1, tck=0, tdi=0, capture=0, update_dr=0, user2=0;
 reg [7:0] expected=0;
 wire tdo;
 integer pattern, bitno;
 always #5 sys_clk=~sys_clk;
 jtag_user1_word_loader_sync_ip dut (
  .i_sys_clk(sys_clk), .i_rst(rst), .i_jtag_tck(tck), .i_jtag_tdi(tdi),
  .i_jtag_capture_shift(capture), .i_jtag_update(update_dr), .i_jtag_user1(1'b0),
  .i_jtag_user2(user2), .o_jtag_tdo(tdo), .i_wb_rdt(32'd0),
  .i_wb_ack(1'b0), .i_wb_error(1'b0), .o_wb_adr(), .o_wb_dat(),
  .o_wb_sel(), .o_wb_we(), .o_wb_cyc(), .o_serv_hold(), .o_pad_state(), .o_status());
 task pulse;
  begin #5 tck=1; #5 tck=0; #2; end
 endtask
 task set_status;
  begin release dut.o_status; force dut.o_status=expected; end
 endtask
 initial begin
  pulse(); pulse(); rst=0;
  for(pattern=0; pattern<128; pattern=pattern+1) begin
   expected=pattern; set_status();
   user2=0; capture=0; pulse(); pulse();
   user2=1; capture=1; #1;
   if(tdo !== expected[0]) $fatal(1,"first bit pattern=%h got=%b",expected,tdo);
   pulse();
   for(bitno=1; bitno<8; bitno=bitno+1) begin
    if(bitno == 3) begin
     capture=0; pulse(); pulse(); capture=1; #1;
    end
    if(tdo !== expected[bitno]) $fatal(1,"pattern=%h bit=%0d got=%b",expected,bitno,tdo);
    pulse();
   end
  end
  // Update ends the scan and permits the next capture without changing IR.
  capture=0; update_dr=1; expected=8'h55; set_status(); pulse();
  update_dr=0; pulse(); pulse(); capture=1; #1;
  if(tdo !== expected[0]) $fatal(1,"capture after update failed");
  pulse(); if(tdo !== expected[1]) $fatal(1,"shift after update failed");
  user2=0; capture=0; expected=0; set_status(); pulse(); pulse();
  expected=1; set_status(); #1;
  if(tdo !== 0) $fatal(1,"bit0 changed before synchronization");
  pulse();
  if(tdo !== 0) $fatal(1,"bit0 bypassed second synchronizer");
  pulse(); user2=1; capture=1; #1;
  if(tdo !== 1'b1) $fatal(1,"bit0 failed to synchronize");
  release dut.o_status;
  $display("PASS: USER2 128 status patterns, 8-bit LSB-first scan and bit0 synchronization");
  $finish;
 end
endmodule
