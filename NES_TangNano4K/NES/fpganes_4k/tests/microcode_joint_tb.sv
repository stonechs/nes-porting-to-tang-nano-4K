`timescale 1ns/1ps
module microcode_joint_tb;
  reg clk=0, ce=0, reset=1;
  reg [7:0] ir=0;
  reg [2:0] state=0;
  wire [37:0] ref_q, dut_q;
  reg reachable[0:2047];
  reg [37:0] held;
  integer i, checked=0, skipped=0;
  MicroCodeTable #(.USE_LOGIC_DECODE(1)) reference(clk,ce,reset,ir,state,ref_q);
  MicroCodeJointTable #(.USE_LOGIC_DECODE(1)) candidate(clk,ce,reset,ir,state,dut_q);
  always #5 clk=~clk;
  initial begin
    $readmemb("microcode_reachable.hex",reachable);
    @(negedge clk);
    if (ref_q !== dut_q) $fatal(1,"reset mismatch %h %h",ref_q,dut_q);
    reset=0;
    for(i=0;i<2048;i=i+1) begin
      ir=i>>3; state=i; ce=1;
      @(negedge clk);
      if (reachable[i]) begin
        checked=checked+1;
        if(ref_q !== dut_q) $fatal(1,"reachable %h mismatch %h %h",i,ref_q,dut_q);
      end else begin
        skipped=skipped+1;
        if(ref_q[37:19] !== dut_q[37:19]) $fatal(1,"flags %h mismatch",i);
      end
      held=dut_q; ce=0; ir=~ir; state=~state;
      @(negedge clk);
      if(dut_q !== held) $fatal(1,"clock enable hold failed");
    end
    $display("PASS reachable=%0d, dont-care=%0d; flags and CE checked",checked,skipped);
    $finish;
  end
endmodule
