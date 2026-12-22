`timescale 1ns/1ps
module chr_write_permission_tb;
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
  integer i; wire [31:0] flags=$test$plusargs("ram")?32768:0;
  reg passed=0;
  NES #(.USE_LOGIC_MICROCODE(1), .USE_HYPERRAM_HANDSHAKE(0),.ENABLE_DMC(0)) nes(
    .clk(ppu_clk), .reset(reset), .ce(1'b1), .ppu_frame_start(1'b0),
    .mapper_flags(flags), .joypad_data(2'd0), .audio_channels(5'd0),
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
    .loader_chr_we(reset), .loader_chr_re(1'b0), .loader_chr_addr(13'd0),
    .loader_chr_wdata(8'h35), .dbg_nes_read_enable(1'b0),
    .dbg_ppu_frame_start(1'b0), .dbg_oam_dma_start(1'b0), .dbg_oam_dma_page(8'd0));
 initial begin
    for(i=0;i<32768;i=i+1) rom[i]=8'hea;
    rom[15'h3ffc]=0;rom[15'h3ffd]=8'h80;
    rom[0]=8'ha9;rom[1]=0;rom[2]=8'h8d;rom[3]=6;rom[4]=8'h20;
    rom[5]=8'h8d;rom[6]=6;rom[7]=8'h20;
    rom[8]=8'ha9;rom[9]=8'h5a;rom[10]=8'h8d;rom[11]=7;rom[12]=8'h20;
    repeat(4) @(negedge ppu_clk);#2;reset=0;
    repeat(250) begin
      @(negedge ppu_clk);
      if(nes.ppu_chr_write) begin
        $display("addr=%h flags15=%b chr_allow=%b raw_we=%b before=%h data=%h",chr_addr,flags[15],nes.chr_allow,chr_write,memory.chr_mem[0][7:0],chr_data);
        #1; $display("after=%h",memory.chr_mem[0][7:0]);
        if(memory.chr_mem[0][7:0] !== (flags[15] ? 8'h5a : 8'h35)) $fatal(1,"CHR permission mismatch");
        passed=1;break;
      end
    end
    if(!passed) $fatal(1,"timeout"); else $finish;
 end
endmodule
