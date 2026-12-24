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
  // Prove closure of the checked set using the reference StateCtrl.
  // Both outcomes of each data-dependent transition must be covered.
  task automatic require_next(input [2:0] next_state);
    integer op;
    begin
      if (state == 0) begin
        for (op=0; op<256; op=op+1)
          if (reachable[op*8+next_state] !== 1'b1)
            $fatal(1,"missing fetch successor %h/%d",op,next_state);
      end else if (reachable[{ir,next_state}] !== 1'b1)
        $fatal(1,"missing successor %h/%d -> %d",ir,state,next_state);
    end
  endtask

  initial begin
    $readmemb("microcode_reachable.hex",reachable);
    if (reachable[0] !== 1'b1) $fatal(1,"reset address missing");
    @(negedge clk);
    if (ref_q !== dut_q) $fatal(1,"reset mismatch %h %h",ref_q,dut_q);
    reset=0;
    for(i=0;i<2048;i=i+1) begin
      ir=i>>3; state=i; ce=1;
      @(negedge clk);
      if (reachable[i]) begin
        checked=checked+1;
        case (ref_q[18:17])
          0: require_next(state + 3'd1);
          1: begin require_next(4); require_next(5); end
          2: begin
            require_next(0);
            if (ir[4:0] == 5'b10000 && state[0]) require_next(2);
          end
          3: begin require_next(0); require_next(4); end
          default: $fatal(1,"unknown reference control at %h",i);
        endcase
        if(ref_q !== dut_q) $fatal(1,"reachable %h mismatch %h %h",i,ref_q,dut_q);
      end else begin
        skipped=skipped+1;
        if(ref_q[37:19] !== dut_q[37:19]) $fatal(1,"flags %h mismatch",i);
      end
      held=dut_q; ce=0; ir=~ir; state=~state;
      @(negedge clk);
      if(dut_q !== held) $fatal(1,"clock enable hold failed");
    end
    reset=1; ce=1; ir=8'h69; state=1;
    @(negedge clk);
    if (ref_q !== dut_q || dut_q !== {19'd0, 2'b00, 2'b10, 1'b0, 5'b10101,
                                    3'b000, 2'b00, 2'b01, 2'b00})
      $fatal(1,"reset priority failed %h %h",ref_q,dut_q);
    $display("PASS reachable=%0d, dont-care=%0d; flags and CE checked",checked,skipped);
    $finish;
  end
endmodule
