`timescale 1ns/1ps
module jtag_passthrough_tb;
 reg clk=0, reset=1, cyc=0, we=0, pack=0;
 reg [31:0] addr=0, data=0;
 wire [31:0] rd, pd, cd, flags;
 wire [21:0] pa;
 wire [12:0] ca;
 wire ack, err, req, pw, cw, cr, valid;
 always #5 clk=~clk;
 NES4KJtagRomBridge dut(.clk(clk),.reset(reset),.wb_cyc(cyc),.wb_we(we),
  .wb_addr(addr),.wb_wdata(data),.wb_rdata(rd),.wb_ack(ack),.wb_error(err),
  .prg_req(req),.prg_addr(pa),.prg_wdata(pd),.prg_we(pw),
  .prg_ack_async(pack),.prg_rdata_async(32'h87654321),
  .chr_we(cw),.chr_re(cr),.chr_addr(ca),.chr_wdata(cd),
  .chr_rdata(32'h12345678),.mapper_flags(flags),.rom_valid(valid));
 task start_req(input [31:0] a,d,input w);
  @(negedge clk); addr=a; data=d; we=w; cyc=1;
 endtask
 task finish_req;
  integer n;
  begin
   n=0;
   while(!ack && !err && n<30) begin @(negedge clk); n=n+1; end
   if(!ack || err) $fatal(1,"bad response addr=%h",addr);
   cyc=0;
   repeat(3) @(negedge clk);
  end
 endtask
 initial begin
  repeat(3) @(negedge clk); reset=0;
  start_req(32'h00001234,32'hcafebabe,1);
  while(!req) @(negedge clk);
  repeat(4) begin
   if(pa!==22'h1234 || pd!==32'hcafebabe || !pw) $fatal(1,"PRG route");
   @(negedge clk);
  end
  pack=1; repeat(5) @(negedge clk); pack=0; finish_req();
  start_req(32'h00011234,32'hdeadbeef,1);
  while(!cw) @(negedge clk);
  if(ca!==13'h1234 || cd!==32'hdeadbeef) $fatal(1,"CHR route");
  finish_req();
  start_req(32'h00011234,0,0);
  while(!cr) @(negedge clk);
  while(!ack) @(negedge clk);
  if(rd!==32'h12345678) $fatal(1,"CHR read");
  finish_req();
  start_req(32'h00012000,32'hface1234,1); finish_req();
  if(flags!==32'hface1234) $fatal(1,"META flags");
  start_req(32'h00012004,32'h4c53454e,1); finish_req();
  if(!valid) $fatal(1,"META valid");
  start_req(32'h00012000,0,0);
  while(!ack) @(negedge clk);
  if(rd!==32'hface1234) $fatal(1,"META read");
  finish_req();
  $display("passthrough PASS"); $finish;
 end
endmodule
