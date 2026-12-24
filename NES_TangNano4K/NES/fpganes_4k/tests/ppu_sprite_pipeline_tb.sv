`timescale 1ns/1ps

module ppu_sprite_pipeline_tb;
  logic user_clk = 0;
  always #6.667 user_clk = ~user_clk;
  wire clk, ram_clk, oam_slot;
`ifdef NES_4K_AUDIO_SLOTS
  wire shared_ce;
  // Exercise every APU write slot while the evaluator fills and drains OAM.
  reg [1:0] channel=0;
  always @(posedge ram_clk) channel <= channel + 1'b1;
`endif
  NESClockGen divider(.user_clk(user_clk), .divider_reset(1'b0), .reset_request(1'b0),
    .ppu_clk(clk), .run_nes(), .reset_nes(), .ram_clk(ram_clk), .oam_slot(oam_slot)
`ifdef NES_4K_AUDIO_SLOTS
    , .shared_ce(shared_ce)
`endif
    );

  logic ce = 1;
  logic reset_line = 0;
  logic sprites_enabled = 1;
  logic exiting_vblank = 0;
  logic obj_size = 0;
  logic [8:0] scanline = 20;
  logic [8:0] cycle = 0;
  logic oam_ptr_load = 0;
  logic oam_load = 0;
  logic [7:0] data_in = 0;
  logic [7:0] oam_bus;
  logic spr_overflow;
  logic sprite0;

  logic obj_patt = 0;
  logic [12:0] vram_addr;
  logic [7:0] vram_data = 8'hFF;
  logic [3:0] spriteset_load;
  logic [26:0] spriteset_load_in;
  logic [4:0] obj_pixel;
  logic is_sprite0;

  wire [4:0] addr;
  wire [7:0] wdata, rdata;
  wire we;
  OamTndRam storage(.clk(clk), .ram_clk(ram_clk), .oam_slot(oam_slot),
    .oam_addr(addr), .oam_we(we), .oam_din(wdata), .oam_dout(rdata),
    .tnd_index({1'b0,cycle[5:0]}), .tnd_value()
`ifdef NES_4K_AUDIO_SLOTS
    , .user_clk(user_clk), .shared_ce(shared_ce), .state_hi(),
    .state_addr(channel), .state_next({4{cycle[7:0]}}), .state_we(1'b1), .state_clear(1'b0)
`endif
    );
  SpriteRAM #(.EXTERNAL_OAM(1)) oam_and_evaluator(
    .secondary_addr(addr), .secondary_we(we), .secondary_din(wdata), .secondary_dout(rdata),
    .primary_dout(8'd0),
    .clk(clk), .ce(ce), .reset_line(reset_line),
    .sprites_enabled(sprites_enabled), .exiting_vblank(exiting_vblank),
    .obj_size(obj_size), .scanline(scanline), .cycle(cycle),
    .oam_bus(oam_bus), .oam_ptr_load(oam_ptr_load), .oam_load(oam_load),
    .data_in(data_in), .spr_overflow(spr_overflow), .sprite0(sprite0),
    .eval_state(), .eval_oam_ptr()
  );

  SpriteAddressGen address_gen(
    .clk(clk), .ce(ce), .enabled(cycle[8] && !cycle[6]),
    .obj_size(obj_size), .obj_patt(obj_patt), .cycle(cycle[2:0]),
    .temp(oam_bus), .vram_addr(vram_addr), .vram_data(vram_data),
    .load(spriteset_load), .load_in(spriteset_load_in)
  );

  SpriteSet sprite_shift_registers(
    .clk(clk), .ce(ce), .cycle(cycle), .load(spriteset_load),
    .load_in(spriteset_load_in), .bits(obj_pixel), .is_sprite0(is_sprite0)
  );

  task automatic tick;
    @(posedge clk);
    #1;
  endtask

  task automatic write_oam(input logic [7:0] addr, input logic [7:0] value);
    @(negedge clk);
    oam_ptr_load = 1;
    data_in = addr;
    tick();
    @(negedge clk);
    oam_ptr_load = 0;
    oam_load = 1;
    data_in = value;
    tick();
    @(negedge clk);
    oam_load = 0;
  endtask

  initial begin
    // Determinize all OAM bytes: place every sprite off this scanline.
    write_oam(0, 8'h00);
    for (int i = 0; i < 256; i++) begin
      @(negedge clk);
      oam_load = 1;
      data_in = 8'hFF;
      tick();
      @(negedge clk);
      oam_load = 0;
    end

    // Sprite 0: Y=19 (row 1 on scanline 20), tile 2, palette 0,
    // no flips, X=10. Pattern bytes are driven as all ones below.
    write_oam(0, 19);
    write_oam(1, 2);
    write_oam(2, 0);
    write_oam(3, 10);
    if (oam_and_evaluator.oam[0] !== 19 ||
        oam_and_evaluator.oam[1] !== 2 ||
        oam_and_evaluator.oam[2] !== 0 ||
        oam_and_evaluator.oam[3] !== 10)
      $fatal(1, "OAM register writes did not store the expected sprite bytes");

    // Start a line evaluation, then let the evaluator inspect OAM.
    @(negedge clk);
    cycle = 0;
    reset_line = 1;
    tick();
    @(negedge clk);
    reset_line = 0;
    for (int c = 0; c < 256; c++) begin
      cycle = c[8:0];
      tick();
    end

    // Fetch the selected sprite's four secondary-OAM bytes and pattern data.
    for (int c = 256; c < 320; c++) begin
      cycle = c[8:0];
      // Sample after the RAM read, still before the consuming rising edge.
      @(negedge clk);
      #1;
      if (c == 256 && oam_bus !== 1)
        $fatal(1, "secondary OAM row byte mismatch: got %02x, expected 01", oam_bus);
      if (c == 257 && oam_bus !== 2)
        $fatal(1, "secondary OAM tile byte mismatch: got %02x, expected 02", oam_bus);
      if (c == 258 && oam_bus !== 0)
        $fatal(1, "secondary OAM attribute byte mismatch: got %02x, expected 00", oam_bus);
      if (c == 259 && oam_bus !== 10)
        $fatal(1, "secondary OAM X byte mismatch: got %02x, expected 0a", oam_bus);
      tick();
    end

    // The sprite shifter should produce eight opaque pixels at X=10..17.
    for (int x = 0; x < 32; x++) begin
      cycle = x[8:0];
      #1;
      if (x >= 10 && x <= 17) begin
        if (obj_pixel[1:0] == 0)
          $fatal(1, "sprite pixel missing at X=%0d", x);
      end else if (obj_pixel[1:0] != 0) begin
        $fatal(1, "unexpected sprite pixel at X=%0d (pixel=%02x)", x, obj_pixel);
      end
      tick();
    end

    // Put nine sprites on the same scanline, spaced 20 pixels apart.
    // The first eight must be fetched and drawn; the ninth must set overflow.
    for (int s = 0; s < 9; s++) begin
      write_oam(8'(s * 4), 19);
      write_oam(8'(s * 4 + 1), 2);
      write_oam(8'(s * 4 + 2), 0);
      write_oam(8'(s * 4 + 3), 8'(10 + s * 20));
    end

    @(negedge clk);
    cycle = 0;
    reset_line = 1;
    tick();
    @(negedge clk);
    reset_line = 0;
    for (int c = 0; c < 256; c++) begin
      cycle = c[8:0];
      tick();
    end
    if (!spr_overflow)
      $fatal(1, "ninth in-range sprite did not set the overflow flag");

    for (int c = 256; c < 320; c++) begin
      cycle = c[8:0];
      // Sample after the RAM read, still before the consuming rising edge.
      @(negedge clk);
      #1;
      if ((c & 7) == 0 && c < 320) begin
        if (oam_bus !== 1)
          $fatal(1, "secondary OAM row mismatch for sprite slot %0d: got %02x", (c - 256) / 8, oam_bus);
      end
      if ((c & 7) == 1 && c < 320 && oam_bus !== 2)
        $fatal(1, "secondary OAM tile mismatch for sprite slot %0d", (c - 256) / 8);
      if ((c & 7) == 2 && c < 320 && oam_bus !== 0)
        $fatal(1, "secondary OAM attribute mismatch for sprite slot %0d", (c - 256) / 8);
      if ((c & 7) == 3 && c < 320 && oam_bus !== 8'(10 + ((c - 256) / 8) * 20))
        $fatal(1, "secondary OAM X mismatch for sprite slot %0d: got %02x", (c - 256) / 8, oam_bus);
      tick();
    end

    for (int x = 0; x < 176; x++) begin
      logic expected_pixel;
      expected_pixel = 0;
      for (int s = 0; s < 8; s++)
        if (x >= 10 + s * 20 && x <= 17 + s * 20)
          expected_pixel = 1;
      cycle = x[8:0];
      #1;
      if ((obj_pixel[1:0] != 0) !== expected_pixel)
        $fatal(1, "multi-sprite pixel mismatch at X=%0d: pixel=%02x expected=%0d", x, obj_pixel, expected_pixel);
      tick();
    end

    $display("PASS: OAM writes, 8-sprite evaluation/fetch/render, ninth-sprite overflow");
    $finish;
  end
endmodule
