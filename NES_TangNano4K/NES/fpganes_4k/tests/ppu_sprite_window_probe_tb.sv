`timescale 1ns/1ps

module ppu_sprite_window_probe_tb;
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
  wire [15:0] oam_write_count;
  wire selected_sprite_seen;
  wire sprite_in_target_window;
  wire [3:0] sprite_probe_row;
  logic [255:0] observed_pixels;

  PPU #(.BG_TILE_PROBE(0), .SPRITE_MAP_PROBE(0),
        .BG_TILE_ROW_PROBE(0), .SPRITE_WINDOW_PROBE(1),
        .SPRITE_WINDOW_START_Y(20), .SPRITE_WINDOW_START_X(8),
        .SPRITE_WINDOW_ROW_ROTATE(0), .SPRITE_WINDOW_FIXED_ROW(4'd1)) dut(
    .clk(clk), .ce(ce), .reset(reset), .frame_start(1'b0), .color(color),
    .din(din), .dout(dout), .ain(ain), .read(read), .write(write),
    .nmi(nmi), .vram_r(vram_r), .vram_w(vram_w), .vram_a(vram_a),
    .vram_din(vram_din), .vram_dout(vram_dout),
    .scanline(scanline), .cycle(cycle), .mapper_ppu_flags(mapper_ppu_flags),
    .sprite_pixel_count(sprite_pixel_count), .render_enable(render_enable),
    .oam_write_count(oam_write_count), .selected_sprite_seen(selected_sprite_seen),
    .sprite0_hit(), .sprite0_pixel_active(), .sprite0_bg_overlap(),
    .sprite_overflow_flag(), .sprite_eval_state(), .sprite_oam_ptr(),
    .sprite_in_target_window(sprite_in_target_window),
    .sprite_probe_row(sprite_probe_row), .frame_line_start(),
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

    write_ppu(3, 0);
    for (int i = 0; i < 256; i++)
      write_ppu(4, 8'hFF);
    write_ppu(3, 0);
    write_ppu(4, 19);  // One visible row at probe scanline 20.
    write_ppu(4, 2);   // Tile with all nontransparent pixels in the VRAM model.
    write_ppu(4, 0);   // Palette and priority attributes.
    write_ppu(4, 10);  // Inside the sampled PPU X window.
    write_ppu(1, 8'h10); // Enable sprites; leave the background disabled.

    begin
      bit found_probe;
      found_probe = 0;
      for (int n = 0; n < 120000; n++) begin
        @(negedge clk);
        if (scanline == 21 && cycle == 0 && !dut.is_in_vblank) begin
          found_probe = 1;
          break;
        end
      end
      if (!found_probe)
        $fatal(1, "did not reach the sprite-window probe output point");
    end

    for (int x = 0; x < 256; x++) begin
      observed_pixels[x] = dut.obj_pixel_noblank[1:0] != 0;
      tick();
    end
    $display("row=%0d raw=%04x selected=%04x line=%064h",
      sprite_probe_row, sprite_pixel_count, oam_write_count, observed_pixels);
    if (sprite_probe_row != 1)
      $fatal(1, "expected source row 21 to carry row selector 1 after initial vblank");
    if (observed_pixels !== (256'hFF << 10))
      $fatal(1, "integrated sprite pixels were not present at X=10..17");
    if (sprite_pixel_count !== 16'h03FC)
      $fatal(1, "raw sprite-window mask mismatch; expected X=10..17 at mask bits 2..9");
    if (oam_write_count !== 16'h03FC)
      $fatal(1, "selected sprite-window mask mismatch; expected X=10..17 at mask bits 2..9");

    $display("PASS: sprite-window probe captures raw and selected sprite pixels");
    $finish;
  end
endmodule
