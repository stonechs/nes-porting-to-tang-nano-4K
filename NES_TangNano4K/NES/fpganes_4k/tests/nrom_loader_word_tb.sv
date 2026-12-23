`timescale 1ns/1ps
module nrom_loader_word_tb;
 reg ref_clk=0, dram=0, reset=1;
 always #18.518519 ref_clk=~ref_clk;
 always #3.333333 dram=~dram;
 wire user_clk, ack, ready;
 reg req=0, we=0, wide=0;
 reg [21:0] addr=0;
 reg [31:0] data=0;
 wire [31:0] word_out;
 wire [7:0] byte_out;
 wire [3:0] mask;
 wire [0:0] ck,ckn,rstn,csn;
 tri [0:0] rwds;
 tri [7:0] dq;
 NES4KMemoryController #(.NROM_PRG(1)) dut(
 .clk(user_clk),.ref_clk(ref_clk),.cycle(9'd0),
 .read_cpu(1'b0),.read_ppu(1'b0),.write_ppu(1'b0),
 .addr_ppu(24'd0),.din_ppu(8'd0),.dout_cpu(),.dout_ppu(),
 .cart_cpu_addr(24'd0),.cart_cpu_din(8'd0),.cart_cpu_we(1'b0),
 .cart_cpu_req(req),.reset(reset),.raw_reset(reset),.clk_dram(dram),.pll_lock(1'b1),
 .cart_cpu_req_addr(addr),.cart_cpu_req_data(8'd0),.cart_cpu_req_we(we),
 .cart_cpu_ack(ack),.cart_cpu_req_rdata(byte_out),
 .loader_chr_we(1'b0),.loader_chr_re(1'b0),.loader_chr_addr(13'd0),
 .loader_chr_wdata(32'd0),.loader_chr_rdata(),.ps_calib(ready),.clk_mctr(user_clk),
 .O_hpram_ck(ck),.O_hpram_ck_n(ckn),.IO_hpram_rwds(rwds),.IO_hpram_dq(dq),
 .O_hpram_reset_n(rstn),.O_hpram_cs_n(csn),
 .dbg_nes_read_enable(1'b0),.dbg_ppu_frame_start(1'b0),.dbg_oam_dma_start(1'b0),
 .dbg_oam_dma_page(8'd0),.cart_cpu_req_word(word_out),.cart_cpu_req_word_mask(mask),
 .ppu_clk(ref_clk),.loader_prg_wide(wide),.loader_prg_wdata(data));
 task automatic trans(input [21:0] a,input wr,input [31:0] payload,input loader);
 begin
 @(negedge user_clk); addr=a; we=wr; wide=loader; data=payload; req=1;
 wait(ack===1'b1); #1;
 if (!wr) begin
   if (mask!==4'hf || word_out!==payload || byte_out!==payload[a[1:0]*8 +: 8])
     $fatal(1,"read addr=%h word=%h byte=%h expected=%h",a,word_out,byte_out,payload);
 end
 @(negedge user_clk); req=0;
 wait(ack===1'b0);
 wait(dut.gowin_bridge.state==dut.gowin_bridge.IDLE);
 end
 endtask
 reg [31:0] expected[0:7];
 reg [21:0] base[0:7];
 integer i,j;
 initial begin
 repeat(6) @(posedge dram);
 reset=0; wait(ready);
 for(i=0;i<8;i=i+1) begin
   base[i]=(i/4)*22'h1ff0+(i%4)*4;
   expected[i]=32'h6a9c37e1 ^ (32'h13579bdf*i);
   trans(base[i],1,expected[i],1);
 end
 // A spurious CPU write must not modify any byte of the selected word.
 trans(base[0],1,~expected[0],0);
 if (dut.gowin_bridge.hyperram_i.write_beat_count != 32)
   $fatal(1,"unexpected PRG write count");
 for(i=0;i<8;i=i+1) begin
   trans(base[i],0,expected[i],1);
   for(j=0;j<4;j=j+1) trans(base[i]+j,0,expected[i],0);
 end
 $display("PASS loader word: 8 writes in two Burst16 blocks, word and byte readback");
 $finish;
 end
 initial begin #2000000; $fatal(1,"timeout"); end
endmodule
