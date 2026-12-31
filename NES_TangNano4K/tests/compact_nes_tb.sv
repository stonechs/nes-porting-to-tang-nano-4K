`timescale 1ns/1ps
// Drive transactions at the USER1 master's bus boundary, then run a
// self-contained 6502 program. No game, JTAG cable or physical RAM needed.
module compact_nes_tb;
  GSR GSR(.GSRI(1'b1));
  reg fclk=0, rst=1, cyc=0, we=0;
  reg [31:0] wa=0, wd=0;
  always #3.333 fclk=!fclk;
  wire u, ok, ppu, ram_clk, slot, reset_nes, run_nes, valid;
  wire [0:0] ck,ckn,rn,cs;
  tri [7:0] dq;
  tri [0:0] rwds;
  HyperBusFixture ram(ck,ckn,cs,rn,dq,rwds);
  NESClockGen clocks(u,rst,!ok || !valid,ppu,reset_nes,run_nes,ram_clk,slot);
  wire [31:0] wb_out,word_out,loader_data,flags;
  wire [3:0] mask;
  wire [21:0] loader_addr, cpu_addr, prg, chr;
  wire [15:0] addr;
  wire [7:0] cpu_data;
  wire cpu_we;
  wire wb_ack,err,ack,loader,loader_we,request,prg_wr,rd_cpu,rd_ppu,wr_ppu;
  wire [7:0] din_cpu,din_ppu,prg_in,chr_in;
  NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(0)) bridge(
    .clk(ppu),.reset(!ok),.wb_cyc(cyc),.wb_we(we),.wb_addr(wa),.wb_wdata(wd),
    .wb_rdata(wb_out),.wb_ack(wb_ack),.wb_error(err),.prg_req(loader),
    .prg_addr(loader_addr),.prg_wdata(loader_data),.prg_we(loader_we),
    .prg_ack_async(ack),.prg_rdata_async(word_out),.chr_rdata(32'd0),
    .mapper_flags(flags),.rom_valid(valid));
  NES4KMemoryController #(.NROM_PRG(0)) memory(
    .read_cpu(rd_cpu),.read_ppu(rd_ppu),.write_ppu(wr_ppu),
    .addr_ppu({2'b0,chr}),.din_ppu(chr_in),.dout_cpu(din_cpu),.dout_ppu(din_ppu),
    .cart_cpu_addr({2'b0,prg}),.cart_cpu_din(prg_in),.cart_cpu_we(prg_wr),
    .cart_cpu_req(loader || request),.reset(reset_nes),.raw_reset(rst),
    .clk_dram(fclk),.pll_lock(!rst),.cart_cpu_req_addr(loader ? loader_addr : cpu_addr),
    .cart_cpu_req_data(cpu_data),.cart_cpu_req_we(loader ? loader_we : cpu_we),.cart_cpu_ack(ack),
    .loader_chr_we(1'b0),.loader_chr_re(1'b0),.loader_chr_addr(13'd0),.loader_chr_wdata(32'd0),
    .ps_calib(ok),.clk_mctr(u),.O_hpram_ck(ck),.O_hpram_ck_n(ckn),
    .IO_hpram_rwds(rwds),.IO_hpram_dq(dq),.O_hpram_reset_n(rn),.O_hpram_cs_n(cs),
    .cart_cpu_req_word(word_out),.cart_cpu_req_word_mask(mask),.ppu_clk(ppu),
    .loader_prg_wide(loader),.loader_prg_wdata(loader_data));
  NES #(.USE_LOGIC_MICROCODE(1),.USE_HYPERRAM_HANDSHAKE(1),.USE_CPU_PRG_WORD_CACHE(1),
        .ENABLE_DMC(0),.ENABLE_UART(0),.ENABLE_APU(1),.SHARE_OAM_TND(1)) dut(
    .clk(ppu),.reset(reset_nes),.ce(run_nes),.ppu_frame_start(1'b0),.mapper_flags(flags),
    .joypad_data(2'b0),.audio_channels(5'hf),.chr_linaddr(chr),.memory_read_cpu(rd_cpu),
    .memory_din_cpu(din_cpu),.memory_read_ppu(rd_ppu),.memory_din_ppu(din_ppu),
    .chr_write(wr_ppu),.chr_from_ppu(chr_in),.addr(addr),.prg_linaddr(prg),
    .prg_din(prg_in),.prg_write(prg_wr),.rxs(1'b1),.hyperram_ack(ack),
    .flash_boot(1'b0),.flash_data(8'd0),.flash_bank(3'd0),
    .hyperram_data(cpu_data),.hyperram_we(cpu_we),
    .hyperram_req(request),.hyperram_addr(cpu_addr),.hyperram_word(word_out),
    .hyperram_word_mask(mask),.ram_clk(ram_clk),.oam_slot(slot));

  integer i,n=0,misses=0,accesses=0;
  function automatic [7:0] pattern(input integer j);
    pattern = (j*73+41) & 255;
  endfunction
  task automatic transfer(input [31:0] a, input wr, input [31:0] value);
    begin
      @(negedge ppu); wa=a; wd=value; we=wr; cyc=1;
      wait(wb_ack); @(posedge ppu);
      if(err!==0 || (!wr && wb_out!==value)) $fatal(1,"loader %h got %h expected %h",a,wb_out,value);
      @(negedge ppu); cyc=0; wait(bridge.state==0);
    end
  endtask
  task automatic load_word(input [31:0] a, value);
    begin
      transfer(a,1,value);
      transfer(a,0,value);
    end
  endtask
  always @(posedge ppu) if (!reset_nes) begin
    if (dut.apu_ce && dut.hyperram_busy) begin
      accesses=accesses+1;
      if (dut.hyperram_wait) misses=misses+1;
    end
    if (dut.ppu_cs && dut.mw_ppu && addr==16'h2004) begin
      if (n>=256 || dut.dbus!==pattern(n)) $fatal(1,"DMA[%d] got %h expected %h",n,dut.dbus,pattern(n));
      n=n+1;
    end
  end
  integer boot_ticks=0;
  always @(posedge u) if (!rst && !memory.compact_bridge.recovered) begin
    boot_ticks=boot_ticks+1;
    #0.1;
    if (rn[0] !== (boot_ticks>=16384) || memory.compact_bridge.recovered !== (boot_ticks==32768))
      $fatal(1,"HyperRAM startup at tick %0d",boot_ticks);
  end
  initial begin
    #105; rst=0; wait(ok);
    if ($test$plusargs("BANKED")) begin
      // Same low 16 bits at distinct physical offsets, including the
      // former CHR/metadata window and the last word of the 4 MiB port.
      for(i=0;i<4;i=i+1)
        load_word(i<<16,'h11223340+i);
      load_word('h12020,'h12345678);
      load_word('h3ffffc,'hdeadcafe);
      load_word('h00fffc,'haabbccdd);
      transfer('h3ffffc,0,'hdeadcafe);
      transfer('h12020,0,'h12345678);
      for(i=0;i<4;i=i+1)
        transfer(i<<16,0,'h11223340+i);
      // Reset at $C100 in the last physical bank. Select bank 8 ($20000)
      // with five separate writes. Read its signature into $6003, then
      // fetch that byte through the real PHY and store it in CPU RAM.
      for(i=0;i<5;i=i+1) begin
        load_word('h3c100+8*i,i==3 ? 'h008d01a9 : 'h008d00a9);
        load_word('h3c104+8*i,'heaeaeae0);
      end
      load_word('h3c128,'h8d8000ad);
      load_word('h3c12c,'h03ad6003);
      load_word('h3c130,'h02038d60);
      load_word('h3c134,'heac1344c);
      load_word('h3fffc,'hc100c100);
      // Physical byte index zero is the first byte on DQ (word bits 31:24).
      ram.mem['h3c0001]=8'h96;
      load_word('h802000,'h8401);
      transfer('h802004,1,'h4c53454e);
      wait(memory.cpuram.mem['h203]===8'h42);
      if(ram.mem['h3c0001]!==8'h96 || ram.mem['h3c0000]!==8'h42 ||
         ram.mem[3]!==8'h40 || ram.mem['h30003]!==8'h43)
        $fatal(1,"bank alias or WRAM byte enable");
      $display("PASS USER1 direct 4 MiB -> MMC1 bank 8 -> HyperBus WRAM $6003 -> CPU RAM");
      $finish;
    end
    for(i=0;i<256;i=i+4)
      load_word(32'h100+i,{pattern(i+3),pattern(i+2),pattern(i+1),pattern(i)});
    // LDA #$81 / STA $4014 / LDA $8101 / STA $0200 / LDA #$5A /
    // STA $0203 / JMP $8010. Set both 16K and 32K reset vectors.
    load_word(0,32'h148d81a9); load_word(4,32'h8101ad40);
    load_word(8,32'ha902008d); load_word(12,32'h02038d5a); load_word(16,32'hea80104c);
    load_word('h3ffc,32'h80008000); load_word('h7ffc,32'h80008000);
    load_word('h802000,32'h8100);
    transfer('h802004,1,32'h4c53454e);
    wait(memory.cpuram.mem['h203]===8'h5a);
    if(n!=256 || memory.cpuram.mem['h200]!==pattern(1) || misses!=0 || accesses<64)
      $fatal(1,"DMA=%d CPU=%h misses=%d accesses=%d",n,memory.cpuram.mem['h200],misses,accesses);
    $display("PASS USER1 PRG words=%0d DMA bytes=%0d CPU+DMA completions=%0d missed=%0d",ram.writes,n,accesses,misses);
    $finish;
  end
  initial begin #1800000; $fatal(1,"timeout ready=%b valid=%b addr=%h DMA=%d reset=%b",ok,valid,addr,n,reset_nes); end
endmodule
