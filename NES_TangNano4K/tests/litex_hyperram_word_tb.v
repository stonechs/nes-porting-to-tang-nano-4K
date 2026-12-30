`timescale 1ns/1ps
module litex_hyperram_word_tb;
 reg phy=0, rst=1, locked=0;
 always #6.666667 phy=~phy;
 reg sys_clk=0; always @(posedge phy) sys_clk<=~sys_clk;
 wire ppu_clk;
 NESClockGen clock_test(.user_clk(phy), .divider_reset(rst),
   .reset_request(rst), .ppu_clk(ppu_clk), .reset_nes(), .run_nes());
 realtime last_ppu=0;
 integer ppu_edges=0;
 always @(posedge ppu_clk) begin
   if (last_ppu != 0 && ($realtime-last_ppu < 186.64 || $realtime-last_ppu > 186.68))
     $fatal(1,"PPU clock period %0.3f ns",$realtime-last_ppu);
   last_ppu=$realtime; ppu_edges=ppu_edges+1;
 end
 reg req=0, we=0, wide=0;
 reg [31:0] wide_data=0;
 reg [21:0] addr=0;
 reg [7:0] data=0;
 wire ack, ready, user_clk;
 wire [7:0] result;
 wire [31:0] word_data;
 wire [3:0] mask;
 wire [0:0] ck, ckn, cs, reset_n, rwds;
 wire [7:0] dq;
 reg dev_oe=0, dev_strobe=0;
 reg [7:0] dev_dq=0;
 assign dq=dev_oe ? dev_dq : 8'bz;
 assign rwds[0]=dev_oe ? dev_strobe : 1'bz;
 NES4KLiteXHyperRAM #(.INIT_HALF_CYCLES(10)) dut(.clk_dram(phy), .sys_clk(sys_clk), .raw_reset(rst), .pll_lock(locked),
   .req(req), .req_addr(addr), .req_data(data), .req_we(we), .req_wide(wide), .req_wdata(wide_data),
   .ack(ack), .rdata(result), .rword(word_data), .rmask(mask),
   .init_done(ready), .user_clk(user_clk), .ck(ck), .ck_n(ckn),
   .rwds(rwds), .dq(dq), .reset_n(reset_n), .cs_n(cs));

 reg [31:0] mem[0:65535];
 reg [47:0] ca=0;
 integer edge_num=0, index_byte, word_addr, i;
 // Direction-dependent digital timing fixture for the tested controller settings.
 localparam READ_LATENCY=3, WRITE_LATENCY=7;
 reg read_op=0;
 initial for(i=0;i<8192;i=i+1) mem[i]=0;
 always @(posedge cs[0]) begin
   edge_num=0; ca=0; dev_oe=0; dev_strobe=0;
 end
 // Ideal digital device model matching the standalone Migen test.
 always @(posedge ck[0] or negedge ck[0]) begin
   #1;
   if (!cs[0]) begin
     if (edge_num < 6) begin
       ca={ca[39:0],dq};
       if (edge_num==5) begin
         read_op=ca[47];
         word_addr=(((ca >> 16) & 29'h1fffffff) << 2) | ((ca >> 1) & 3);
         if (word_addr >= 8192) $fatal(1,"address out of model range");
       end
     end else begin
       index_byte=edge_num-(4*(read_op ? READ_LATENCY : WRITE_LATENCY)+4);
       if (index_byte>=0 && index_byte<(read_op ? 8 : 4)) begin
         if (read_op) begin
           dev_oe=1;
           dev_dq=mem[(word_addr+index_byte/4)%8192] >> (24-8*(index_byte%4));
           dev_strobe=!(index_byte & 1);
         end else if (!rwds[0]) begin
           mem[word_addr][24-8*index_byte +: 8]=dq;
         end
       end
     end
     edge_num=edge_num+1;
   end
 end

 task access_byte(input wr, input [21:0] a, input [7:0] d, input [7:0] expected);
 integer timeout;
 begin
   @(negedge user_clk); addr=a; data=d; we=wr; wide=0; req=1;
   timeout=0;
   while (!ack && timeout<1000) begin @(negedge user_clk); timeout=timeout+1; end
   if (!ack) $fatal(1,"ACK timeout addr=%h",a);
   $display("INFO %s addr=%h ACK after %0d sys cycles", wr ? "write" : "read", a, timeout);
   if (!wr && (result!==expected || mask!==4'hf))
     $fatal(1,"read addr=%h got=%h expected=%h mask=%h",a,result,expected,mask);
   repeat(2) @(negedge user_clk);
   if (!ack) $fatal(1,"ACK must remain high until REQ drops");
   req=0;
   timeout=0;
   while (ack && timeout<1000) begin @(negedge user_clk); timeout=timeout+1; end
   if (ack) $fatal(1,"ACK did not clear");
 end
 endtask
 task access_word(input wr, input [21:0] a, input [31:0] d, input [31:0] expected);
 integer timeout;
 begin
   @(negedge user_clk); addr=a; wide_data=d; we=wr; wide=1; req=1;
   timeout=0;
   while (!ack && timeout<1000) begin @(negedge user_clk); timeout=timeout+1; end
   if (!ack) $fatal(1,"word ACK timeout addr=%h",a);
   if (!wr && (word_data!==expected || mask!==4'hf))
     $fatal(1,"word read addr=%h got=%h expected=%h mask=%h",a,word_data,expected,mask);
   req=0;
   timeout=0;
   while (ack && timeout<1000) begin @(negedge user_clk); timeout=timeout+1; end
   if (ack) $fatal(1,"word ACK did not clear");
 end
 endtask
 initial begin
   #100; rst=0; locked=1;
   wait(ready); 
   access_byte(1, 'h48d0, 'h12, 0);
   access_byte(1, 'h48d1, 'h34, 0);
   access_byte(1, 'h48d2, 'h56, 0);
   access_byte(1, 'h48d3, 'h78, 0);
   access_byte(0, 'h48d0, 0, 'h12);
   access_byte(0, 'h48d1, 0, 'h34);
   access_byte(0, 'h48d2, 0, 'h56);
   access_byte(0, 'h48d3, 0, 'h78);
   access_byte(1, 'h48d1, 'hab, 0);
   access_byte(0, 'h48d1, 0, 'hab);
   access_byte(0, 'h48d0, 0, 'h12);
   access_word(1, 'h4900, 32'h78563412, 0);
   access_word(0, 'h4900, 0, 32'h78563412);
   access_byte(0, 'h4900, 0, 'h12);
   access_byte(0, 'h4901, 0, 'h34);
   access_byte(0, 'h4902, 0, 'h56);
   access_byte(0, 'h4903, 0, 'h78);
   access_byte(1, 'h4902, 'hab, 0);
   access_word(0, 'h4900, 0, 32'h78ab3412);
   if (ppu_edges < 4) $fatal(1,"Insufficient PPU clock edges");
   $display("PASS LiteX bridge word and byte lanes, handshake and PPU divider");
   $finish;
 end
 initial begin #5000000; $fatal(1,"global timeout"); end
endmodule

