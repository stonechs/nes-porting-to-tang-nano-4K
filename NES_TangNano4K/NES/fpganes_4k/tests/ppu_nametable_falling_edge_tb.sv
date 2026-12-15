`timescale 1ns/1ps

// Exercise the production PPU and memory controller with the Gowin SP
// behavioral model. The MMC0 address wiring follows MultiMapper's VRAM mux.
module ppu_nametable_falling_edge_tb;
  logic user_clk=0, reset_request=1, divider_reset=1;
  always #6.666667 user_clk=~user_clk;
  logic [1:0] sys_div=0;
  always @(posedge user_clk) sys_div <= sys_div + 1'b1;
  wire sys_clk=sys_div[1];
  wire ppu_clk, reset, ce;
  NESClockGen clocks(.user_clk(user_clk), .divider_reset(divider_reset),
    .reset_request(reset_request), .ppu_clk(ppu_clk), .reset_nes(reset), .run_nes(ce));

  logic [7:0] din=0;
  logic [2:0] ain=0;
  logic rd=0, wr=0;
  wire [7:0] dout, ppu_dout, ram_dout;
  wire [13:0] ppu_addr;
  wire ppu_rd, ppu_wr;
  wire [8:0] cycle, scanline;
  PPU ppu(.clk(ppu_clk), .ce(ce), .reset(reset), .din(din), .dout(dout),
    .ain(ain), .read(rd), .write(wr), .vram_r(ppu_rd), .vram_w(ppu_wr),
    .vram_a(ppu_addr), .vram_din(ram_dout), .vram_dout(ppu_dout),
    .scanline(scanline), .cycle(cycle), .frame_start(1'b0));

  // Vertical mirroring, as selected by MMC0 flags[14].
  wire [21:0] mmc_chr_addr;
  wire mmc_vram_a10, mmc_vram_ce, chr_allow;
  MMC0 mapper(.clk(ppu_clk), .ce(ce), .flags(32'h00004000),
    .prg_ain(16'h8000), .prg_read(1'b0), .prg_write(1'b0), .prg_din(8'b0),
    .chr_ain(ppu_addr), .chr_aout(mmc_chr_addr), .chr_allow(chr_allow),
    .vram_a10(mmc_vram_a10), .vram_ce(mmc_vram_ce));
  wire [21:0] mapped_addr=mmc_vram_ce ?
    {11'b11000000000, mmc_vram_a10, ppu_addr[9:0]} : mmc_chr_addr;
  wire [7:0] unused_cpu;
  NES4KMemoryController memory(.clk(sys_clk), .ppu_clk(ppu_clk), .ref_clk(user_clk),
    .cycle(cycle), .read_cpu(1'b0), .read_ppu(ppu_rd), .write_ppu(ppu_wr && (chr_allow || mmc_vram_ce)),
    .addr_ppu({2'b00,mapped_addr}), .din_ppu(ppu_dout), .dout_ppu(ram_dout),
    .dout_cpu(unused_cpu), .cart_cpu_addr(24'b0), .cart_cpu_din(8'b0),
    .cart_cpu_we(1'b0), .cart_cpu_req(1'b0), .reset(reset), .raw_reset(reset),
    .clk_dram(user_clk), .pll_lock(1'b1), .cart_cpu_req_addr(22'b0),
    .cart_cpu_req_data(8'b0), .cart_cpu_req_we(1'b0),
    .loader_chr_we(1'b0), .loader_chr_re(1'b0), .loader_chr_addr(13'b0),
    .loader_chr_wdata(8'b0));

  logic [7:0] expected [0:2047];
  integer writes=0, name_fetches=0, attr_fetches=0;
  logic [10:0] sampled_addr;
  logic sampled_name=0;
  // Record the address at the actual RAM edge, before the PPU consumes DO.
  always @(negedge ppu_clk) begin
    sampled_name <= memory.ppu_local;
    sampled_addr <= mapped_addr[10:0];
    if (memory.ppu_local && ppu_wr) begin
      if (writes>=2048 || mapped_addr[10:0] !== writes[10:0] ||
          ppu_dout !== (writes[7:0] ^ {3'b0,writes[10:6]} ^ 8'hA5))
        $fatal(1,"write %0d: addr=%h data=%h", writes,mapped_addr,ppu_dout);
      expected[mapped_addr[10:0]] = ppu_dout;
      writes = writes + 1;
    end
  end

  logic [7:0] expected_byte;
  logic [1:0] expected_attr;
  always @(posedge ppu_clk) begin
    if (!reset && ppu.is_rendering && sampled_name &&
        (cycle[2:0]==1 || cycle[2:0]==3)) begin
      expected_byte=expected[sampled_addr];
      if (ram_dout !== expected_byte)
        $fatal(1,"RAM read mismatch addr=%h got=%h expected=%h", sampled_addr,ram_dout,expected_byte);
      expected_attr = (!ppu.loopy[1] && !ppu.loopy[6]) ? expected_byte[1:0] :
                      ( ppu.loopy[1] && !ppu.loopy[6]) ? expected_byte[3:2] :
                      (!ppu.loopy[1] &&  ppu.loopy[6]) ? expected_byte[5:4] : expected_byte[7:6];
      if (cycle[2:0]==1) begin
        name_fetches=name_fetches+1;
        #1;
        if (ppu.bg_painter.current_name_table !== expected_byte)
          $fatal(1,"background tile latch mismatch");
      end else begin
        attr_fetches=attr_fetches+1;
        #1;
        if (ppu.bg_painter.current_attribute_table !== expected_attr)
          $fatal(1,"background attribute latch mismatch");
      end
    end
  end

  // Match the CPU's PPU write window, holding through the falling edge.
  task automatic cpu_write(input [2:0] regno, input [7:0] data);
    @(posedge ppu_clk); #1; ain=regno; din=data; wr=1;
    @(posedge ppu_clk); #1; wr=0;
  endtask
  task automatic set_addr(input [13:0] addr);
    cpu_write(6,{2'b0,addr[13:8]}); cpu_write(6,addr[7:0]);
  endtask
  task automatic cpu_read(input [2:0] regno, output [7:0] data);
    @(posedge ppu_clk); #1; ain=regno; rd=1;
    @(posedge ppu_clk); data=dout; #1; rd=0;
  endtask

  integer i;
  logic [7:0] value;
  initial begin
    repeat (4) @(posedge user_clk);
    @(negedge user_clk); reset_request=0; divider_reset=0;
    wait (!reset);
    set_addr(14'h2000);
    for (i=0;i<2048;i=i+1)
      cpu_write(7, i[7:0] ^ {3'b0,i[10:6]} ^ 8'hA5);
    if (writes!=2048) $fatal(1,"expected 2048 writes, got %0d",writes);
    // PPUDATA is buffered. First read returns the old buffer.
    set_addr(14'h2000);
    cpu_read(7,value);
    cpu_read(7,value);
    if (value !== expected[0]) $fatal(1,"PPUDATA buffered read 0 mismatch");
    cpu_read(7,value);
    if (value !== expected[1]) $fatal(1,"PPUDATA buffered read 1 mismatch");
    cpu_write(1,8'h08); // Enable background rendering.
    repeat (100000) @(posedge ppu_clk);
    if (name_fetches<1000 || attr_fetches<1000)
      $fatal(1,"insufficient rendering coverage names=%0d attrs=%0d",name_fetches,attr_fetches);
    $display("PASS: %0d nametable writes, buffered PPUDATA reads, %0d tile and %0d attribute fetches",
      writes,name_fetches,attr_fetches);
    $finish;
  end
  initial begin #30000000; $fatal(1,"timeout"); end
endmodule
