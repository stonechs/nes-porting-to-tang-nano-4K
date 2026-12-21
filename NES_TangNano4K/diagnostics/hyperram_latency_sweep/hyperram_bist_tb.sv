`timescale 1ns/1ps
module hyperram_bist_tb;
 localparam LATENCY=7;
 reg phy=0, sys=0, rst=1, lock=0;
 always #6.666667 phy=~phy;
 always @(posedge phy) sys<=~sys;
 wire req,we,wide,ack,ready;
 wire [21:0] addr;
 wire [7:0] data,status;
 wire [31:0] wdata,rword;
 wire [0:0] ck,ckn,cs,rst_n,rwds;
 wire [7:0] dq;
 reg dev_oe=0, dev_rwds=0;
 reg [7:0] dev_dq=0;
 assign dq=dev_oe ? dev_dq : 8'bz;
 assign rwds[0]=dev_oe ? dev_rwds : 1'bz;
 hyperram_bist_engine engine(.clk(sys), .reset(rst), .ready(ready), .req(req), .addr(addr),
  .data(data), .we(we), .wide(wide), .wdata(wdata), .ack(ack), .rword(rword), .status(status));
 hyperram_safe_bridge #(.INIT_HALF_CYCLES(10)) ram(.clk_dram(phy), .sys_clk(sys), .raw_reset(rst),
  .pll_lock(lock), .req(req), .req_addr(addr), .req_data(data), .req_we(we), .req_wide(wide),
  .req_wdata(wdata), .ack(ack), .rdata(), .rword(rword), .rmask(), .init_done(ready), .user_clk(),
  .ck(ck), .ck_n(ckn), .rwds(rwds), .dq(dq), .reset_n(rst_n), .cs_n(cs));
 reg [7:0] mem[0:65543];
 reg [47:0] ca=0;
 integer edges=0, base=0, idx=0, i, writes=0;
 reg rd=0;
 always @(posedge cs[0]) begin edges=0; ca=0; dev_oe=0; dev_rwds=0; end
 always @(posedge ck[0] or negedge ck[0]) begin
  #1;
  if (!cs[0]) begin
   if (edges<6) begin
    ca={ca[39:0],dq};
    if (edges==5) begin
     rd=ca[47]; base=(((((ca >> 16) & 29'h1fffffff) << 3) | (ca & 7))*2)-'h3f0000;
     if (base<0 || base+7>=65544) $fatal(1,"bad address %h",ca);
    end
   end else begin
    idx=edges-(4*LATENCY+4);
    if (idx>=0 && idx<(rd ? 8 : 4)) begin
     if (rd) begin dev_oe=1; dev_dq=mem[base+idx]; dev_rwds=!(idx & 1); end
     else if (!rwds[0]) begin mem[base+idx]=dq; writes=writes+1; end
    end
   end
   edges=edges+1;
  end
 end
 initial begin
  for(i=0;i<65544;i=i+1) mem[i]=8'hcc;
  #100; rst=0; lock=1;
  wait(status==8'ha5 || status[7:4]==4'he || status[7:4]==4'hc || status[7:4]==4'hd || status[7:4]==4'hf);
  if (status!=8'ha5) $fatal(1,"BIST failure status=%h",status);
  if (writes!=132) $fatal(1,"physical writes=%0d",writes);
  $display("PASS BIST engine and LiteX physical model writes=%0d",writes); $finish;
 end
 initial begin #10000000; $fatal(1,"timeout status=%h",status); end
endmodule
