`timescale 1ns/1ps
module apu_rom_tb;
  reg clk=0;
  always #5 clk=~clk;
  reg [7:0] a=0, b=0;
  wire [15:0] actual, expected;
  ApuLookupTable dut(clk,a,b,actual);
  ApuLookupTableReference reference_lut(clk,a,b,expected);
  integer i,j;
  initial begin
    for(i=0;i<=30;i=i+1)
      for(j=0;j<=202;j=j+1) begin
        @(negedge clk); a=i; b=j;
        @(posedge clk); #1;
        if(actual !== expected) begin
          $display("FAIL a=%0d b=%0d actual=%h expected=%h",a,b,actual,expected);
          $fatal(1);
        end
      end
    $display("PASS: 6293 APU mixer ROM combinations");
    $finish;
  end
endmodule
