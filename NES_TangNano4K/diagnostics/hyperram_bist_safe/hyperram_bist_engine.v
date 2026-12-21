`timescale 1ns/1ps
module hyperram_bist_engine (
 input wire clk, input wire reset, input wire ready,
 output reg req, output reg [21:0] addr, output reg [7:0] data,
 output reg we, output reg wide, output reg [31:0] wdata,
 input wire ack, input wire [31:0] rword, output reg [7:0] status
);
 localparam WAIT_INIT=0, ISSUE=1, WAIT_ACK=2, DROP=3, GAP=4, DONE=5;
 reg [2:0] state;
 reg [1:0] phase;
 reg [3:0] index_q;
 reg [7:0] gap_count;
 reg [12:0] timeout_count;
 localparam [21:0] BASE=22'h3f0000;
 function [15:0] offset;
  input [3:0] n;
  begin case(n)
   0:offset=16'h0000; 1:offset=16'h0004; 2:offset=16'h0008; 3:offset=16'h000c;
   4:offset=16'h0010; 5:offset=16'h001c; 6:offset=16'h0020; 7:offset=16'h003c;
   8:offset=16'h0100; 9:offset=16'h0104; 10:offset=16'h03fc; 11:offset=16'h0400;
   12:offset=16'h1000; 13:offset=16'h1004; 14:offset=16'h7ffc; 15:offset=16'hfffc;
  endcase end
 endfunction
 function [31:0] pattern;
  input [3:0] n;
  begin case(n)
   0:pattern=32'h008d00a9; 1:pattern=32'h20018d20; 2:pattern=32'h102002ad;
   3:pattern=32'ha2d878fb; 4:pattern=32'h00000000; 5:pattern=32'hffffffff;
   6:pattern=32'haaaaaaaa; 7:pattern=32'h55555555; 8:pattern=32'h01234567;
   9:pattern=32'h89abcdef; 10:pattern=32'h80000001; 11:pattern=32'h7ffffffe;
   12:pattern=32'h55aa33cc; 13:pattern=32'hc33c9669; 14:pattern=32'hdeadbeef;
   15:pattern=32'h13579bdf;
  endcase end
 endfunction
 always @(posedge clk) begin
  if (reset) begin
   state<=WAIT_INIT; phase<=0; index_q<=0; gap_count<=0; timeout_count<=0;
   req<=0; addr<=0; data<=0; we<=0; wide<=0; wdata<=0; status<=0;
  end else case(state)
   WAIT_INIT: if (ready) begin status<=8'h01; state<=ISSUE; end
   ISSUE: begin
    req<=1; timeout_count<=0; wide<=phase!=2; we<=phase==0 || phase==2;
    if (phase==2) begin
     addr<=BASE+index_q; data<=8'h12+({6'b0,index_q[1:0]}*8'h22); wdata<=0;
    end else begin
     addr<=BASE+(phase==3 ? 16'd0 : offset(index_q)); data<=0; wdata<=pattern(index_q);
    end
    state<=WAIT_ACK;
   end
   WAIT_ACK: if (ack) begin
    req<=0; timeout_count<=0;
    if ((phase==1 && rword!==pattern(index_q)) || (phase==3 && rword!==32'h78563412)) begin
     status<=(phase==3 ? 8'hd0 : 8'he0)|{4'b0,index_q}; state<=DONE;
    end else state<=DROP;
   end else if (timeout_count==13'd4095) begin req<=0; status<=8'hf0|{4'b0,index_q}; state<=DONE; end
   else timeout_count<=timeout_count+1'b1;
   DROP: if (!ack) begin gap_count<=0; timeout_count<=0; state<=GAP; end
   else if (timeout_count==13'd4095) begin status<=8'hf0|{4'b0,index_q}; state<=DONE; end
   else timeout_count<=timeout_count+1'b1;
   // The adapter ACK can precede the final physical write byte.
   GAP: if (gap_count==8'd127) begin
    if (phase==3) begin status<=8'ha5; state<=DONE; end
    else begin
     if ((phase<2 && index_q==15) || (phase==2 && index_q==3)) begin
      phase<=phase+1'b1; index_q<=0;
     end else index_q<=index_q+1'b1;
     state<=ISSUE;
    end
   end else gap_count<=gap_count+1'b1;
   DONE: req<=0;
   default: state<=WAIT_INIT;
  endcase
 end
endmodule
