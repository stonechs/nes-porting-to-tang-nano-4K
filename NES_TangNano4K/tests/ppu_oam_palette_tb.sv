`timescale 1ns/1ps
module ppu_oam_palette_tb;
  logic user_clk = 0, reset_div = 1, reset = 1, ce = 1;
  always #6.667 user_clk = ~user_clk;
  wire clk, ram_clk, oam_slot;
  NESClockGen divider(.user_clk(user_clk), .divider_reset(reset_div), .reset_request(reset),
    .ppu_clk(clk), .ram_clk(ram_clk), .oam_slot(oam_slot));

  logic [7:0] din = 0, pattern = 8'hb5;
  logic [2:0] ain = 0;
  logic wr = 0, rd = 0, anchor = 0;
  wire [5:0] color[0:1];
  wire [7:0] data[0:1];
  wire [13:0] vaddr[0:1];
  wire [19:0] flags[0:1];
  wire [7:0] bus[0:1], primary[0:1];
  wire [4:0] addr[0:1];
  wire [7:0] wdata[0:1], rdata[0:1];
  wire we[0:1];
  // Keep independent secondary RAMs. A write error in one evaluator
  // must also propagate through subsequent fetches and visible pixels.
  for (genvar i=0; i<2; i++) begin : side
    OamTndRam secondary(.clk(clk), .ram_clk(ram_clk), .oam_slot(oam_slot),
      .oam_addr(addr[i]), .oam_we(we[i]), .oam_din(wdata[i]), .oam_dout(rdata[i]),
      .tnd_index({1'b0,pattern[5:0]}), .tnd_value());
    PPU #(.EXTERNAL_OAM(1), .SHARE_PALETTE(i)) dut(
      .clk(clk), .ram_clk(ram_clk), .oam_slot(oam_slot), .reset(reset), .ce(ce),
      .din(din), .ain(ain), .read(rd), .write(wr), .vram_din(pattern), .frame_start(anchor),
      .color(color[i]), .dout(data[i]), .vram_a(vaddr[i]), .mapper_ppu_flags(flags[i]),
      .secondary_addr(addr[i]), .secondary_we(we[i]), .secondary_din(wdata[i]),
      .secondary_dout(rdata[i]));
    assign bus[i] = dut.oam_bus;
    assign primary[i] = dut.sprite_ram.oam_data;
  end

  integer dots=0, changes=0, sprites=0, overlaps=0;
  logic [5:0] last_color=0;
  // Sample exactly when the CPU and the line-buffer writer consume data.
  always @(posedge clk) if (!reset) begin
    if ({color[0],data[0],vaddr[0],flags[0],bus[0],primary[0],addr[0],we[0]} !==
        {color[1],data[1],vaddr[1],flags[1],bus[1],primary[1],addr[1],we[1]})
      $fatal(1,"dot %0d $200%0d palette %h/%h data %h/%h OAM %h/%h bus %h/%h",
             dots,ain,color[0],color[1],data[0],data[1],primary[0],primary[1],bus[0],bus[1]);
    dots++;
    if (color[0] != last_color) changes++;
    last_color = color[0];
    if (side[0].dut.pixel_is_obj && side[0].dut.cycle<256 && side[0].dut.scanline<240) sprites++;
    if (ce && wr && (ain==4 || (ain==7 && side[0].dut.is_pal_address)) && we[0]) overlaps++;
  end
  task automatic dot(input logic [2:0] regno, input logic [7:0] value,
                     input logic write_en, input logic read_en);
    ain=regno; din=value; wr=write_en; rd=read_en;
    @(posedge clk); #1;
  endtask
  task automatic seek(input logic [7:0] offset);
    dot(6,8'h3f,1,0); dot(6,offset,1,0);
  endtask
  initial begin
    repeat(5) @(negedge user_clk);
    reset_div=0;
    repeat(4) @(posedge clk);
    #1; reset=0;
    // All power-up colors, backdrop aliases, blocked writes, read-after-write,
    // high I/O latch bits, grayscale and clock-enable gating.
    for (int pass=0; pass<3; pass++) begin
      seek(0);
      for (int i=0; i<32; i++) dot(7,0,0,1);
      for (int i=0; i<32; i++) begin
        seek(i[7:0]);
        ce=0; dot(7,8'hff,1,0); ce=1; dot(7,0,0,1);
        seek(i[7:0]); dot(7,8'(53*i+pass*19),1,0);
        seek(i[7:0]); dot(7,0,0,1);
      end
      dot(1,8'(pass==0),1,0);
    end
    dot(3,0,1,0);
    for (int i=0; i<256; i++) dot(4,8'(i*37+1),1,0);
    for (int i=0; i<256; i++) begin
      dot(3,i[7:0],1,0); dot(4,0,0,1);
    end
    dot(1,8'h1e,1,0);
    anchor=1; dot(0,0,0,0); anchor=0;
    for (int i=0; i<92000; i++) begin
      pattern = {pattern[6:0],pattern[7]^pattern[5]^pattern[4]^pattern[3]};
      if (i%997==0) dot(1,8'h1e | 8'(i&1),1,0);
      else if (i%719==0) dot(4,pattern,1,0);
      else dot(i[2:0],0,0,(i%3==0));
    end
    if (changes<1000 || sprites<100 || overlaps<100) $fatal(1,"insufficient coverage");
    $display("PASS: %0d dots, %0d color changes, %0d sprite pixels, %0d simultaneous primary/palette and secondary writes",
             dots,changes,sprites,overlaps);
    $finish;
  end
endmodule
