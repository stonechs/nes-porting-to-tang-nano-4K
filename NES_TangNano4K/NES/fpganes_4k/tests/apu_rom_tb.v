`timescale 1ns/1ps
module apu_rom_tb;
  reg clk=0;
  always #5 clk=~clk;
  reg [7:0] a=0, b=0;
  wire [15:0] actual, compact, expected;
  ApuLookupTable dut(clk,a,b,actual);
  ApuLookupTable #(.FOUR_CHANNEL(1)) four_channel(clk,a,b,compact);
  ApuLookupTableReference reference_lut(clk,a,b,expected);
  integer i,j;
  initial begin
    for(i=0;i<=30;i=i+1)
      for(j=0;j<=202;j=j+1) begin
        @(negedge clk); a=i[7:0]; b=j[7:0];
        @(posedge clk); #1;
        if(actual !== expected || (j <= 75 && compact !== expected)) begin
          $display("FAIL a=%0d b=%0d actual=%h compact=%h expected=%h",a,b,actual,compact,expected);
          $fatal(1);
        end
      end
    $display("PASS: 6293 full and 2356 four-channel APU mixer combinations");
    $finish;
  end
endmodule
