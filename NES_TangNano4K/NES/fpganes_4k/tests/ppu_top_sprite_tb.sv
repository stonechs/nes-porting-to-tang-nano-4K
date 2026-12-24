`timescale 1ns/1ps

module ppu_top_sprite_tb;
  logic clk = 0;
  always #5 clk = ~clk;

  logic ce = 1;
  logic reset = 1;
  logic [7:0] din = 0;
  logic [2:0] ain = 0;
  logic read = 0;
  logic write = 0;
  logic [7:0] vram_din = 8'hFF;
  wire [5:0] color;
  wire [7:0] dout;
  wire nmi;
  wire vram_r;
  wire vram_w;
  wire [13:0] vram_a;
  wire [7:0] vram_dout;
  wire [8:0] scanline;
  wire [8:0] cycle;
  wire [19:0] mapper_ppu_flags;
  wire [15:0] sprite_pixel_count;
  wire [1:0] render_enable;
  wire sprite0_hit;
  wire [15:0] oam_write_count;
  wire selected_sprite_seen;
  logic [255:0] observed_pixels;

  PPU dut(
    .clk(clk), .ce(ce), .reset(reset), .color(color),
    .din(din), .dout(dout), .ain(ain), .read(read), .write(write),
    .nmi(nmi), .vram_r(vram_r), .vram_w(vram_w), .vram_a(vram_a),
    .vram_din(vram_din), .vram_dout(vram_dout),
    .scanline(scanline), .cycle(cycle), .mapper_ppu_flags(mapper_ppu_flags),
    .sprite_pixel_count(sprite_pixel_count), .render_enable(render_enable),
    .oam_write_count(oam_write_count), .selected_sprite_seen(selected_sprite_seen),
    .sprite0_hit(sprite0_hit), .sprite0_pixel_active(), .sprite0_bg_overlap(),
    .sprite_overflow_flag(), .sprite_eval_state(), .sprite_oam_ptr(),
    .sprite_in_target_window(), .sprite_probe_row(), .frame_start(1'b0),
    .frame_line_start(),
    .secondary_addr(), .secondary_we(), .secondary_din(), .secondary_dout(8'd0),
    .ram_clk(1'b0), .oam_slot(1'b0)
  );

  task automatic tick;
    @(posedge clk);
    #1;
  endtask

  task automatic write_ppu(input logic [2:0] addr, input logic [7:0] value);
    @(negedge clk);
    ain = addr;
    din = value;
    write = 1;
    tick();
    @(negedge clk);
    write = 0;
  endtask

  initial begin
    tick();
    @(negedge clk);
    reset = 0;

    // Fill OAM with off-scanline entries, then install one known sprite.
    write_ppu(3, 0);
    for (int i = 0; i < 256; i++)
      write_ppu(4, 8'hFF);
    write_ppu(3, 0);
    write_ppu(4, 19); // OAM Y: row 1 at scanline 20
    write_ppu(4, 2);  // Tile
    write_ppu(4, 0);  // Attributes
    write_ppu(4, 10); // X
    write_ppu(1, 8'h18); // Enable sprites and background; VRAM model returns opaque pattern data.

    // Let the real PPU clock generator reach visible line 20.
    begin
      bit found_line;
      found_line = 0;
      for (int n = 0; n < 100000; n++) begin
        @(negedge clk);
        if (scanline == 20 && cycle == 0 && !dut.is_in_vblank) begin
          found_line = 1;
          break;
        end
      end
      if (!found_line)
        $fatal(1, "PPU did not reach scanline 20 within 100000 PPU clocks");
    end

    for (int x = 0; x < 256; x++) begin
      observed_pixels[x] = dut.obj_pixel_noblank[1:0] != 0;
      tick();
    end

    $display("PPU row20=%064h enable=%b render=%b vblank=%b oam=%02x,%02x,%02x,%02x state=%b ptr=%02x temp0=%02x,%02x,%02x,%02x sprite0_x_code=%02x pix=%02x/%02x",
      observed_pixels, dut.enable_objects, dut.is_rendering, dut.is_in_vblank,
      dut.sprite_ram.oam[0], dut.sprite_ram.oam[1], dut.sprite_ram.oam[2], dut.sprite_ram.oam[3],
      dut.sprite_ram.state, dut.sprite_ram.oam_ptr,
      dut.sprite_ram.sprtemp[0], dut.sprite_ram.sprtemp[1], dut.sprite_ram.sprtemp[2], dut.sprite_ram.sprtemp[3],
      dut.sprite_gen.sprite0.x_coord, dut.sprite_gen.sprite0.pix1, dut.sprite_gen.sprite0.pix2);
    if (observed_pixels !== (256'hFF << 10))
      $fatal(1, "integrated PPU sprite mask mismatch; expected eight pixels at X=10..17");
    if (!sprite0_hit)
      $fatal(1, "sprite zero must hit the opaque background at X=10..17");

    $display("PASS: PPU register writes, frame/scanline timing, OAM evaluation, sprite output and sprite-zero hit");
    $finish;
  end
endmodule
