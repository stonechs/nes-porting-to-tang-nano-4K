`timescale 1ns/1ps
// Transaction-level stand-in for the encrypted Gowin IP. No PHY timing is modeled.
module HyperRAM_Memory_Interface_Top(
 input clk, memory_clk, pll_lock, rst_n,
 output [0:0] O_hpram_ck, O_hpram_ck_n, inout [0:0] IO_hpram_rwds,
 inout [7:0] IO_hpram_dq, output [0:0] O_hpram_reset_n, O_hpram_cs_n,
 input [31:0] wr_data, output reg [31:0] rd_data, output reg rd_data_valid,
 input [21:0] addr, input cmd, cmd_en, output reg clk_out=0,
 input [3:0] data_mask, output reg init_calib=0
);
 always @(posedge memory_clk) clk_out <= ~clk_out;
 assign O_hpram_ck=0, O_hpram_ck_n=1, O_hpram_reset_n=rst_n, O_hpram_cs_n=1;
 assign IO_hpram_rwds=1'bz, IO_hpram_dq=8'bz;
 reg [31:0] mem[0:16383];
 integer delay_count=0, beat=0, base=0, init_count=0;
 reg reading=0;
 integer commands=0;
 integer read_latency=5;
 initial begin
   if ($value$plusargs("latency=%d",read_latency)) begin
     if(read_latency<0) $fatal(1,"negative latency");
   end
 end
 always @(posedge clk_out) begin
   rd_data_valid <= 0;
   if (!rst_n || !pll_lock) begin
     init_count<=0; init_calib<=0; reading<=0; delay_count<=0; beat<=0;
   end else if (!init_calib) begin
     if(init_count==8) init_calib<=1; else init_count<=init_count+1;
   end else if (cmd_en && !cmd) begin
     if (reading) $fatal(1,"overlapping read commands");
     base <= (addr*2)/4; beat<=0; delay_count<=read_latency; reading<=1; commands<=commands+1;
   end else if (reading) begin
     if(delay_count!=0) delay_count<=delay_count-1;
     else begin
       rd_data<=mem[base+beat]; rd_data_valid<=1;
       if(beat==3) begin reading<=0; beat<=0; end else beat<=beat+1;
     end
   end
 end
endmodule

