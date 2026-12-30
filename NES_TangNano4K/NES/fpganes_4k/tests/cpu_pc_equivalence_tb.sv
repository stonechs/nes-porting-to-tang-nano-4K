// Compare the PC datapath against the original V3.1.5 implementation.
module pc_reference(input clk, ce, input [1:0] LoadPC,
                    input GotInterrupt, input [7:0] DIN, T,
                    output reg [15:0] PC, output JumpNoOverflow);
  reg [15:0] NewPC;
  assign JumpNoOverflow = ((PC[8] ^ NewPC[8]) == 0) & LoadPC[0] & LoadPC[1];
  always @* begin
    case (LoadPC)
      0,1: NewPC = PC + {15'b0, (LoadPC[0] & ~GotInterrupt)};
      2: NewPC = {DIN,T};
      3: NewPC = PC + {{8{T[7]}},T};
    endcase
  end
  always @(posedge clk) if (ce) PC <= NewPC;
endmodule

module cpu_pc_equivalence_tb;
  reg clk=0, ce=0, irq=0;
  reg [1:0] load=0;
  reg [7:0] din=0, t=0;
  wire [15:0] old_pc, new_pc;
  wire old_jump, new_jump;
  reg [7:0] operand;
  reg increment;
  wire [7:0] intermediate, result;
  wire carry, overflow, sign_out, zero_out;
  // Right input M, first stage DEC/INC, second stage passthrough.
  NewAlu alu({4'b0,2'b11,increment,3'b100,1'b0},8'd0,8'd0,8'd0,8'd0,
             operand,8'd0,1'b1,1'b0,carry,overflow,sign_out,zero_out,result,intermediate);
  pc_reference original(clk,ce,load,irq,din,t,old_pc,old_jump);
  ProgramCounter candidate(clk,ce,load,irq,din,t,new_pc,new_jump);
  initial begin
    for (int k=0; k<512; k++) begin
      reg [7:0] expected;
      {increment,operand} = k[8:0];
      expected = increment ? operand + 8'd1 : operand - 8'd1;
      #1;
      if ({intermediate,result,sign_out,zero_out,carry,overflow} !==
          {expected,expected,expected[7],expected == 0,2'b10})
        $fatal(1,"INC/DEC mismatch for %h, increment=%b",operand,increment);
    end
    $display("PASS: INC/DEC all 512 inputs and flags");
    // Initialize both PCs through the public load interface.
    load=2; ce=1; #1; clk=1; #1; clk=0;
    // Exercise signed branch offsets around page and 16-bit boundaries.
    for (int k=0;k<8;k++) begin
      for (int offset=0;offset<256;offset++) begin
        case (k)
          0: {din,t}=16'h0000;
          1: {din,t}=16'h007f;
          2: {din,t}=16'h0080;
          3: {din,t}=16'h00ff;
          4: {din,t}=16'h0100;
          5: {din,t}=16'hff7f;
          6: {din,t}=16'hff80;
          7: {din,t}=16'hffff;
        endcase
        load=2; ce=1; #1; clk=1; #1; clk=0;
        load=3; t=offset; irq=offset[0]; #1;
        if ({old_pc,old_jump} !== {new_pc,new_jump}) $fatal(1,"Branch pre mismatch");
        clk=1; #1;
        if ({old_pc,old_jump} !== {new_pc,new_jump}) $fatal(1,"Branch post mismatch");
        clk=0;
      end
    end
    for (int i=0;i<200000;i++) begin
      ce=$random; load=$random; irq=$random; din=$random; t=$random;
      if (i<65536) begin din=i>>8; t=i; load=2; ce=1; end
      #1;
      if ({old_pc,old_jump} !== {new_pc,new_jump})
        $fatal(1,"PC mismatch before edge, iteration %0d",i);
      clk=1; #1;
      if ({old_pc,old_jump} !== {new_pc,new_jump})
        $fatal(1,"PC mismatch after edge, iteration %0d",i);
      clk=0;
    end
    $display("PC equivalence PASS: 200000 cycles");
    $finish;
  end
endmodule
