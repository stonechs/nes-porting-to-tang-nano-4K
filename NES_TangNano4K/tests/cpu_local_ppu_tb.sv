`timescale 1ns/1ps
module cpu_local_ppu_tb;
  reg ppu_clk=0, sys_clk=0, reset=1;
  always #93.333333 ppu_clk=~ppu_clk;
  always #13.333333 sys_clk=~sys_clk;
  wire [15:0] addr;
  wire [21:0] prg_addr, chr_addr;
  wire [7:0] prg_data, cpu_data;
  wire prg_read, prg_write, ppu_read, cpu_read, chr_write;
  wire [7:0] chr_data;
  wire [7:0] from_mem;
  wire [7:0] data_bus = prg_addr[21:18]==4'he ? from_mem : rom[prg_addr[14:0]];
  reg [7:0] rom[0:32767];
  integer i;
  reg passed=0;
  NES #(.USE_LOGIC_MICROCODE(1), .USE_HYPERRAM_HANDSHAKE(0)) nes(
    .clk(ppu_clk), .reset(reset), .ce(1'b1), .ppu_frame_start(1'b0),
    .mapper_flags(32'd0), .joypad_data(2'd0), .audio_channels(5'd0),
    .memory_din_cpu(data_bus), .memory_din_ppu(8'd0),
    .chr_linaddr(chr_addr), .memory_read_cpu(cpu_read),
    .memory_read_ppu(ppu_read), .chr_write(chr_write), .chr_from_ppu(chr_data),
    .addr(addr), .prg_linaddr(prg_addr), .prg_din(prg_data),
    .prg_read(prg_read), .prg_write(prg_write), .hyperram_ack(1'b0));
  NES4KMemoryController memory(
    .clk(sys_clk), .ref_clk(sys_clk), .cycle(9'd0), .ppu_clk(ppu_clk),
    .read_cpu(cpu_read), .read_ppu(ppu_read), .write_ppu(chr_write),
    .addr_ppu({2'b0,chr_addr}), .din_ppu(chr_data), .dout_cpu(from_mem),
    .cart_cpu_addr({2'b0,prg_addr}), .cart_cpu_din(prg_data),
    .cart_cpu_we(prg_write), .cart_cpu_req(1'b0), .reset(reset),
    .raw_reset(reset), .clk_dram(sys_clk), .pll_lock(!reset),
    .cart_cpu_req_addr(22'd0), .cart_cpu_req_data(8'd0), .cart_cpu_req_we(1'b0),
    .loader_chr_we(1'b0), .loader_chr_re(1'b0), .loader_chr_addr(13'd0),
    .loader_chr_wdata(8'd0), .dbg_nes_read_enable(1'b0),
    .dbg_ppu_frame_start(1'b0), .dbg_oam_dma_start(1'b0), .dbg_oam_dma_page(8'd0));
  initial begin
    for(i=0;i<32768;i=i+1) rom[i]=8'hea;
    rom[15'h7ffc]=8'h00; rom[15'h7ffd]=8'h80;
    // Mapper 0 with zero size flags mirrors a 16 KiB PRG bank.
    rom[15'h3ffc]=8'h00; rom[15'h3ffd]=8'h80;
    // LDA #$42; STA $12; LDA $12; CMP #$42; BNE $8030;
    // LDA #$A5; STA $07FF; LDA $0FFF; STA $13; LDA #$5A; STA $14.
    rom[0]=8'ha9; rom[1]=8'h42; rom[2]=8'h85; rom[3]=8'h12;
    rom[4]=8'ha5; rom[5]=8'h12; rom[6]=8'hc9; rom[7]=8'h42;
    rom[8]=8'hd0; rom[9]=8'h26;
    rom[10]=8'ha9; rom[11]=8'ha5; rom[12]=8'h8d; rom[13]=8'hff; rom[14]=8'h07;
    rom[15]=8'had; rom[16]=8'hff; rom[17]=8'h0f; rom[18]=8'h85; rom[19]=8'h13;
    rom[20]=8'ha9; rom[21]=8'h5a; rom[22]=8'h85; rom[23]=8'h14;
    rom[24]=8'h4c; rom[25]=8'h18; rom[26]=8'h80;
    repeat(4) @(posedge ppu_clk);
    #1 reset=0;
    for(i=0;i<1000 && !passed;i=i+1) begin
      @(negedge ppu_clk); #1;
      if(memory.cpuram.mem[11'h014]===8'h5a) begin
        if(memory.cpuram.mem[11'h013]!==8'ha5 || memory.cpuram.mem[11'h012]!==8'h42)
          $fatal(1,"CPU RAM data mismatch");
        passed=1;
      end
    end
    if (!passed) $fatal(1,"CPU RAM program timed out PC bus=%h",addr);
    else $display("PASS: CPU program local RAM write/read and mirror at PPU falling edge");
    $finish;
  end
endmodule
