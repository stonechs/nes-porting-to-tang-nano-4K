`timescale 1ns/1ps
module gowin_hyperram_lanes_tb;
 reg memclk=0, refclk=0, reset=1, req=0;
 always #3.333333 memclk=~memclk;
 always #18.518519 refclk=~refclk;
 reg [21:0] addr=0;
 wire ack,ready,userclk;
 wire [7:0] data;
 wire [31:0] word_data;
 wire [3:0] mask;
 wire [0:0] ck,ckn,rstn,csn;
 tri [0:0] rwds;
 tri [7:0] dq;
 NES4KLiteXHyperRAM dut(.ref_clk(refclk),.clk_dram(memclk),.sys_clk(1'b0),
  .raw_reset(reset),.pll_lock(!reset),.req(req),.req_addr(addr),.req_data(8'b0),
  .req_we(1'b0),.ack(ack),.rdata(data),.rword(word_data),.rmask(mask),
  .init_done(ready),.user_clk(userclk),.ck(ck),.ck_n(ckn),.rwds(rwds),
  .dq(dq),.reset_n(rstn),.cs_n(csn),.req_wide(1'b0),.req_wdata(32'b0));
 function [7:0] pattern(input integer a);
   pattern=(a*73+19) ^ (a>>4);
 endfunction
 reg [31:0] expected_word;
 integer n, j;
 initial begin
   for(n=0;n<256;n=n+1)
     dut.hyperram_i.mem[n/4][(n%4)*8 +: 8]=pattern(n);
   repeat(12) @(negedge memclk);
   reset=0;
   wait(ready);
   for(n=0;n<256;n=n+1) begin
     @(negedge userclk); addr=n; req=1;
     wait(ack===1'b1);
     for(j=0;j<4;j=j+1) expected_word[j*8 +: 8]=pattern((n/4)*4+j);
     if(data!==pattern(n) || word_data!==expected_word || mask!==4'hf)
       $fatal(1,"addr=%h byte=%h word=%h mask=%h expected=%h",addr,data,word_data,mask,expected_word);
     repeat(3) begin
       @(negedge userclk);
       if(ack!==1 || data!==pattern(n) || word_data!==expected_word)
         $fatal(1,"response changed while request held at %h",addr);
     end
     req=0;
     wait(ack===1'b0);
   end
   $display("PASS 256 byte reads, all 16 burst offsets, word masks and ACK hold/release");
   $finish;
 end
 initial begin #2ms; $fatal(1,"lane test timeout"); end
endmodule
