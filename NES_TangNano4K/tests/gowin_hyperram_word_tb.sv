`timescale 1ns/1ps
module gowin_hyperram_word_tb;
 reg ref_clk=0, phy=0, reset=1, locked=0;
 always #18.518519 ref_clk=~ref_clk;
 always #3.333333 phy=~phy;
 wire user_clk, init_done, ack;
 reg req=0, we=0;
 reg [21:0] addr=0;
 reg [31:0] data=0;
 reg [3:0] sel=0;
 wire [31:0] result;
 wire [3:0] mask;
 wire [0:0] ck, ckn, rstn, csn;
 tri [0:0] rwds;
 tri [7:0] dq;
 NES4KGowinHyperRAM dut(.ref_clk(ref_clk),.clk_dram(phy),.raw_reset(reset),
  .pll_lock(locked),.req(req),.req_addr(addr),.req_we(we),.req_wdata(data),
  .req_sel(sel),.ack(ack),.rword(result),.rmask(mask),.init_done(init_done),
  .user_clk(user_clk),.ck(ck),.ck_n(ckn),.rwds(rwds),.dq(dq),.reset_n(rstn),.cs_n(csn));
 task automatic transfer(input [21:0] a, input w, input [31:0] d,
                         input [3:0] s, input [31:0] expected);
  @(negedge user_clk); addr=a; we=w; data=d; sel=s; req=1;
  // Count IP beats independently. Check ACK immediately after each edge.
  begin
   integer index;
   logic complete;
   index = 0;
   complete = 0;
   while (!complete) begin
    @(posedge user_clk);
    if (ack !== 1'b0) $fatal(1,"early ACK at %h",a);
    if (w ? (dut.cmd_en || index != 0) : dut.rd_valid) begin
     complete = (index == (w ? 3 : int'(a[3:2])));
     index = index + 1;
    end
    #1;
    if (ack !== complete) $fatal(1,"ACK edge mismatch: addr=%h write=%b beat=%0d",a,w,index);
   end
  end
  if (!w && (result!==expected || mask!==4'hf))
   $fatal(1,"read %h got %h mask %h expected %h",a,result,mask,expected);
  repeat(2) begin
   @(posedge user_clk); #1;
   if (!ack || (!w && result!==expected)) $fatal(1,"unstable ACK/data");
  end
  @(negedge user_clk); req=0;
  wait(ack===1'b0);
 endtask
 reg [31:0] expected [0:3];
 integer i,j;
 initial begin
  repeat(5) @(posedge phy);
  reset=0; locked=1; wait(init_done);
  for(i=0;i<4;i=i+1) begin
   expected[i]=32'h12345678 ^ (32'h21314151*i);
   transfer(i*4,1,expected[i],4'hf,0);
  end
  for(i=0;i<4;i=i+1) begin
   for(j=0;j<4;j=j+1) begin
    transfer(i*4+j,1,32'hA0B0C0D0 ^ (32'h01010101*j),4'b0001<<j,0);
    expected[i][j*8 +: 8]=8'((32'hA0B0C0D0 ^ (32'h01010101*j)) >> (j*8));
   end
  end
  for(i=0;i<4;i=i+1)
   for(j=0;j<4;j=j+1) transfer(i*4+j,0,0,0,expected[i]);
  $display("PASS Gowin host adapter: 32-bit words, byte masks, four burst positions, ACK");
  $finish;
 end
 initial begin #1000000; $fatal(1,"timeout"); end
endmodule
