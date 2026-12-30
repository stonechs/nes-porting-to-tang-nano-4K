module Gowin_SP_2KBx8(input clk, input oce, input ce, input reset,
                      input wre, input [10:0] ad, input [7:0] din,
                      output reg [7:0] dout);
  reg [7:0] mem[0:2047];
  always @(posedge clk) begin
    if (ce && wre) mem[ad] <= din;
    if (ce && oce) dout <= mem[ad];
  end
endmodule
