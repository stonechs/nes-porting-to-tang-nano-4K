`timescale 1ns/1ps
module gowin_cpu_hyperram_tb;
  reg memory_clk=0, ref_clk=0, reset=1;
  always #3.333333 memory_clk=~memory_clk;
  always #18.518519 ref_clk=~ref_clk;
  wire user_clk, calibrated, ppu_clk, reset_nes, run_nes;
  reg [1:0] divider=0;
  always @(posedge user_clk) if(reset) divider<=0; else divider<=divider+1'b1;
  wire sys_clk=divider[0];
  NESClockGen clocks(.user_clk(user_clk),.divider_reset(reset),
    .reset_request(reset || !calibrated),.ppu_clk(ppu_clk),
    .reset_nes(reset_nes),.run_nes(run_nes));
  wire [21:0] req_addr, prg_addr, chr_addr;
  wire [7:0] req_data, cpu_data, prg_data, chr_data, ppu_data;
  wire req, we, ack, prg_read, prg_write, cpu_read, ppu_read, chr_write;
  wire [15:0] cpu_addr, pc;
  wire [31:0] word_data;
  wire [3:0] word_mask;
  wire [0:0] ck,ckn,rstn,csn;
  tri [0:0] rwds;
  tri [7:0] dq;
  NES #(.USE_LOGIC_MICROCODE(1),.USE_HYPERRAM_HANDSHAKE(1),
    .USE_CPU_PRG_WORD_CACHE(1),.ENABLE_DMC(0),.ENABLE_APU(0),.ENABLE_UART(0)) core(
    .clk(ppu_clk),.reset(reset_nes),.ce(run_nes),.mapper_flags(32'h4100),
    .joypad_data(2'b0),.audio_channels(5'b0),.chr_linaddr(chr_addr),
    .memory_read_cpu(cpu_read),.memory_din_cpu(cpu_data),.memory_read_ppu(ppu_read),
    .memory_din_ppu(ppu_data),.chr_write(chr_write),.chr_from_ppu(chr_data),
    .addr(cpu_addr),.prg_linaddr(prg_addr),.prg_din(prg_data),
    .prg_read(prg_read),.prg_write(prg_write),.hyperram_ack(ack),
    .hyperram_req(req),.hyperram_addr(req_addr),.hyperram_data(req_data),
    .hyperram_we(we),.hyperram_word(word_data),.hyperram_word_mask(word_mask),
    .ppu_frame_start(1'b0),.debug_cpu_pc(pc));
  NES4KMemoryController memory(
    .clk(sys_clk),.ref_clk(ref_clk),.cycle(9'b0),.ppu_clk(ppu_clk),
    .read_cpu(cpu_read),.read_ppu(ppu_read),.write_ppu(chr_write),
    .addr_ppu({2'b0,chr_addr}),.din_ppu(chr_data),.dout_cpu(cpu_data),.dout_ppu(ppu_data),
    .cart_cpu_addr({2'b0,prg_addr}),.cart_cpu_din(prg_data),.cart_cpu_we(prg_write),
    .cart_cpu_req(req),.reset(reset_nes),.raw_reset(reset),.clk_dram(memory_clk),
    .pll_lock(!reset),.cart_cpu_req_addr(req_addr),.cart_cpu_req_data(req_data),
    .cart_cpu_req_we(we),.cart_cpu_ack(ack),.ps_calib(calibrated),.clk_mctr(user_clk),
    .cart_cpu_req_word(word_data),.cart_cpu_req_word_mask(word_mask),
    .O_hpram_ck(ck),.O_hpram_ck_n(ckn),.IO_hpram_rwds(rwds),.IO_hpram_dq(dq),
    .O_hpram_reset_n(rstn),.O_hpram_cs_n(csn),.loader_chr_we(1'b0),
    .loader_chr_re(1'b0),.loader_chr_addr(13'b0),.loader_chr_wdata(32'b0),
    .loader_prg_wide(1'b0),.loader_prg_wdata(32'b0));
  task put(input integer a,input [7:0] b);
    begin memory.litex_bridge.hyperram_i.mem[a/4][(a%4)*8 +: 8]=b; end
  endtask
  integer reads=0,cycles=0,vector_cache_hits=0;
  reg passed=0;
  string mario_file;
  reg mario_mode=0;
  integer ppu_writes=0, pc_changes=0;
  reg [15:0] last_pc=0;
  reg prev_ack=0;
  always @(posedge ppu_clk) begin
    if (!reset_nes) begin
      if(pc != last_pc) pc_changes<=pc_changes+1;
      last_pc<=pc;
      if(core.mw_int && core.ppu_cs && core.cpu_cycle_counter==0)
        ppu_writes<=ppu_writes+1;
    end
    if (!reset_nes && core.cpu_prg_word_cache_hit && core.prg_linaddr==22'h007ffd)
      vector_cache_hits<=vector_cache_hits+1;
  end
  always @(posedge sys_clk) begin
    if(ack && !prev_ack) begin
      reads<=reads+1;
      if(reads<12) $display("ACK addr=%06h byte=%02h word=%08h pc=%04h",req_addr,cpu_data,word_data,pc);
    end
    prev_ack<=ack;
  end
  initial begin
    #1;
    for(integer i=0;i<16384;i=i+1) memory.litex_bridge.hyperram_i.mem[i]=32'heaeaeaea;
    put('h7ffc,8'h00); put('h7ffd,8'h80);
    mario_mode=$value$plusargs("mario=%s",mario_file);
    if(mario_mode) begin
      $readmemh(mario_file,memory.litex_bridge.hyperram_i.mem,0,8191);
    end else begin
    // LDA #$42; STA $12; LDA $12; CMP #$42; BNE fail;
    // LDA #$A5; STA $13; JMP $8010
    put(0,8'ha9); put(1,8'h42); put(2,8'h85); put(3,8'h12);
    put(4,8'ha5); put(5,8'h12); put(6,8'hc9); put(7,8'h42);
    put(8,8'hd0); put(9,8'h06); put(10,8'ha9); put(11,8'ha5);
    put(12,8'h85); put(13,8'h13); put(16,8'h4c); put(17,8'h10); put(18,8'h80);
    end
    repeat(12) @(negedge memory_clk);
    reset=0;
    for(cycles=0;cycles<(mario_mode ? 400000 : 20000) && !passed;cycles=cycles+1) begin
      @(negedge ppu_clk);
      if(mario_mode && ppu_writes>0 && pc_changes>100 && vector_cache_hits>0) begin
        passed=1;
        $display("PASS Mario startup pc=%04h PPU writes=%0d PC changes=%0d reads=%0d cycles=%0d",pc,ppu_writes,pc_changes,reads,cycles);
      end else if(!mario_mode && memory.cpuram.mem['h13] === 8'ha5) begin
        if(memory.cpuram.mem['h12] !== 8'h42) $fatal(1,"local RAM mismatch");
        if(reads<3) $fatal(1,"too few HyperRAM reads");
        if(vector_cache_hits==0) $fatal(1,"reset vector high byte did not hit word cache");
        if(pc[15:8]!=8'h80) $fatal(1,"unexpected PC after reset");
        passed=1;
        $display("PASS CPU reset vector, instruction fetch, cache and RAM signature; reads=%0d cycles=%0d",reads,cycles);

      end
    end
    if(!passed) $fatal(1,"CPU timeout pc=%04h bus=%04h req=%b ack=%b addr=%06h reads=%0d ppu_writes=%0d pc_changes=%0d",pc,cpu_addr,req,ack,req_addr,reads,ppu_writes,pc_changes);
    $display("PASS reset vector high-byte cache hits=%0d",vector_cache_hits);
    $finish;
  end
endmodule
