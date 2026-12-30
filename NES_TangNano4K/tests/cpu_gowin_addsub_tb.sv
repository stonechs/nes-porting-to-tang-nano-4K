// Exercise the same Gowin primitive branch used by NES_TN4K.
`timescale 1ns/1ps
`ifndef NES_4K_TRIM
`error "Define NES_4K_TRIM to test the hardware carry chain"
`endif
module cpu_gowin_addsub_tb;
  reg [7:0] a, b;
  reg cin, add;
  wire [7:0] result;
  wire carry, overflow;
  MyAddSub dut(a, b, cin, add, result, carry, overflow);

  // On subtraction the 6502 uses carry as an inverted borrow.
  integer i, expected, signed_result;
  initial begin
    for (i = 0; i < 262144; i = i + 1) begin
      {a, b, cin, add} = i[17:0];
      expected = add ? (a + b + cin) : (a - b - (1 - cin));
      signed_result = $signed(a);
      if (add)
        signed_result = signed_result + $signed(b);
      else
        signed_result = signed_result - $signed(b) - 1;
      signed_result = signed_result + cin;
      #1;
      if (result !== expected[7:0] ||
          carry !== (add ? expected > 255 : expected >= 0) ||
          overflow !== (signed_result < -128 || signed_result > 127))
        $fatal(1, "a=%h b=%h cin=%b add=%b result=%h C=%b V=%b",
               a, b, cin, add, result, carry, overflow);
    end
    $display("PASS 262144 Gowin ADDSUB inputs, carry and signed overflow");
  end
endmodule
