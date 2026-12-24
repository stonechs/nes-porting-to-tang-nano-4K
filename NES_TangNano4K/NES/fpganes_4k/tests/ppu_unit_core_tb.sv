`timescale 1ns/1ps

module ppu_unit_core_tb;
  logic clk = 0;
  always #5 clk = ~clk;

  logic ce = 1;
  logic sync_mem_clk = 0;
  always #1 sync_mem_clk = ~sync_mem_clk;

  // Loopy scroll/address register.
  logic loopy_render = 0;
  logic loopy_pre = 0;
  logic [2:0] loopy_ain = 0;
  logic [7:0] loopy_din = 0;
  logic loopy_read = 0;
  logic loopy_write = 0;
  logic [8:0] loopy_cycle = 0;
  logic loopy_frame_start = 0;
  wire [14:0] loopy_v;
  wire [2:0] fine_x;
  LoopyGen loopy_dut(clk, ce, loopy_render, loopy_ain, loopy_din,
                     loopy_read, loopy_write, loopy_pre, loopy_cycle,
                     loopy_v, fine_x, loopy_frame_start);

  // Clock and vblank state machine.
  logic cg_reset = 1;
  logic cg_frame_start = 0;
  logic cg_render = 0;
  wire [8:0] cg_scanline;
  wire [8:0] cg_cycle;
  wire cg_vblank, cg_eol, cg_last_group, cg_exit, cg_enter, cg_pre;
  wire cg_frame_line_start;
  ClockGen clock_dut(clk, ce, cg_reset, cg_frame_start, cg_render, cg_scanline, cg_cycle,
                     cg_vblank, cg_eol, cg_last_group, cg_exit, cg_enter, cg_pre,
                     cg_frame_line_start);

  // Background fetch/shift pipeline.
  logic bg_enable = 0;
  logic [2:0] bg_cycle = 0;
  logic [2:0] bg_fine_x = 0;
  logic [14:0] bg_loopy = 0;
  logic [7:0] bg_vram_data = 0;
  wire [7:0] bg_name;
  wire [3:0] bg_pixel;
  BgPainter bg_dut(clk, ce, bg_enable, bg_cycle, bg_fine_x, bg_loopy,
                   bg_name, bg_vram_data, bg_pixel);

  logic [4:0] palette_addr = 0;
  logic [5:0] palette_din = 0;
  logic palette_write = 0;
  wire [5:0] palette_dout;
  PaletteRam palette_dut(clk, ce, palette_addr, palette_din, palette_dout, palette_write);

  logic [3:0] mux_bg = 0;
  logic [3:0] mux_obj = 0;
  logic mux_obj_prio = 0;
  wire [3:0] mux_pixel;
  wire mux_is_obj;
  PixelMuxer mux_dut(mux_bg, mux_obj, mux_obj_prio, mux_pixel, mux_is_obj);

  // Sprite pattern address generation.
  logic sag_enable = 1;
  logic sag_size = 0;
  logic sag_patt = 0;
  logic [2:0] sag_cycle = 0;
  logic [7:0] sag_temp = 0;
  logic [7:0] sag_vram_data = 8'h96;
  wire [12:0] sag_addr;
  wire [3:0] sag_load;
  wire [26:0] sag_load_in;
  SpriteAddressGen sag_dut(clk, ce, sag_enable, sag_size, sag_patt,
                           sag_cycle, sag_temp, sag_addr, sag_vram_data,
                           sag_load, sag_load_in);

  logic [8:0] sprite_dot = 9'd320;
  logic [3:0] sprites_load = 0;
  logic [26:0] sprites_load_in = 0;
  wire [4:0] sprites_pixel;
  wire sprites_is_sprite0;
  SpriteSet sprite_set_dut(clk, ce, sprite_dot, sprites_load,
                           sprites_load_in, sprites_pixel, sprites_is_sprite0);

  // Top-level register/NMI/read interface smoke checks.
  logic ppu_reset = 1;
  logic [7:0] ppu_din = 0;
  logic [2:0] ppu_ain = 0;
  logic ppu_read = 0;
  logic ppu_write = 0;
  logic [7:0] ppu_vram_din_manual = 8'hA5;
  logic ppu_vram_sync_enable = 0;
  logic [7:0] ppu_vram_sync_q = 8'h00;
  wire [7:0] ppu_vram_din = ppu_vram_sync_enable ? ppu_vram_sync_q : ppu_vram_din_manual;
  wire [5:0] ppu_color;
  wire [7:0] ppu_dout;
  wire ppu_nmi, ppu_vram_r, ppu_vram_w;
  wire [13:0] ppu_vram_a;
  wire [7:0] ppu_vram_dout;
  wire [8:0] ppu_scanline, ppu_cycle;
  wire [19:0] ppu_mapper_flags;
  wire [15:0] ppu_sprite_count, ppu_oam_writes;
  wire [1:0] ppu_render_enable;
  wire ppu_selected_seen, ppu_sprite_hit, ppu_sprite_active, ppu_sprite_overlap;
  wire ppu_overflow;
  wire [1:0] ppu_eval_state;
  wire [7:0] ppu_oam_ptr;
  wire ppu_window_sprite;
  wire [3:0] ppu_probe_row;
  always @(posedge sync_mem_clk) begin
    if (ppu_vram_sync_enable) begin
      case (ppu_vram_a)
        14'h2530: ppu_vram_sync_q <= 8'hB0;
        14'h2555: ppu_vram_sync_q <= 8'hD5;
        14'h256A: ppu_vram_sync_q <= 8'hEA;
        default: ppu_vram_sync_q <= 8'h00;
      endcase
    end
  end
  PPU ppu_dut(
    .clk(clk), .ce(ce), .reset(ppu_reset), .color(ppu_color),
    .din(ppu_din), .dout(ppu_dout), .ain(ppu_ain), .read(ppu_read), .write(ppu_write),
    .nmi(ppu_nmi), .vram_r(ppu_vram_r), .vram_w(ppu_vram_w), .vram_a(ppu_vram_a),
    .vram_din(ppu_vram_din), .vram_dout(ppu_vram_dout),
    .scanline(ppu_scanline), .cycle(ppu_cycle), .mapper_ppu_flags(ppu_mapper_flags),
    .sprite_pixel_count(ppu_sprite_count), .render_enable(ppu_render_enable),
    .oam_write_count(ppu_oam_writes), .selected_sprite_seen(ppu_selected_seen),
    .sprite0_hit(ppu_sprite_hit), .sprite0_pixel_active(ppu_sprite_active),
    .sprite0_bg_overlap(ppu_sprite_overlap), .sprite_overflow_flag(ppu_overflow),
    .sprite_eval_state(ppu_eval_state), .sprite_oam_ptr(ppu_oam_ptr),
    .sprite_in_target_window(ppu_window_sprite), .sprite_probe_row(ppu_probe_row),
    .frame_start(1'b0), .frame_line_start(),
    .secondary_addr(), .secondary_we(), .secondary_din(), .secondary_dout(8'd0),
    .ram_clk(1'b0), .oam_slot(1'b0)
  );

  task automatic tick;
    @(posedge clk);
    #1;
  endtask

  // Drive the four strobes at the real fetch dots, with unrelated data
  // between strobes. Pause each phase once across the eight slots.
  task automatic fetch_slot(input int slot, input logic [26:0] data);
    for (int phase=0; phase<8; phase++) begin
      sprite_dot = {3'b100, slot[2:0], phase[2:0]};
      case (phase)
        2: sprites_load = 4'h1;
        3: sprites_load = 4'h2;
        5: sprites_load = 4'h8;
        7: sprites_load = 4'h4;
        default: sprites_load = 0;
      endcase
      sprites_load_in = (sprites_load == 0) ? ~data : data;
      if (phase == slot) begin
        ce=0; tick(); ce=1;
      end
      tick();
    end
    sprite_dot=320;
    sprites_load=0;
    #1;
  endtask

  task automatic drive_loopy_write(input logic [2:0] address, input logic [7:0] value);
    @(negedge clk);
    loopy_ain = address;
    loopy_din = value;
    loopy_write = 1;
    tick();
    @(negedge clk);
    loopy_write = 0;
  endtask

  task automatic drive_ppu_write(input logic [2:0] address, input logic [7:0] value);
    @(negedge clk);
    ppu_ain = address;
    ppu_din = value;
    ppu_write = 1;
    tick();
    @(negedge clk);
    ppu_write = 0;
  endtask

  task automatic check(input logic condition, input string message);
    if (!condition) $fatal(1, "%s", message);
  endtask

  // Independent byte-parallel reference: binary X, four register loads
  // and two 8-bit shifters per slot, as at the V3.1.26 interface.
  task automatic compare_sprite_lines;
    logic [7:0] lo[0:7], hi[0:7], x[0:7];
    logic [2:0] attr[0:7];
    logic [4:0] expected;
    logic hit;
    logic [31:0] seed;
    int comparisons;
    comparisons = 0;
    seed = 32'h327a5c81;
    // Interrupt fetch after each possible dot in turn. Like a frame
    // re-anchor, run one full pre-render line before checking four lines.
    for (int line=0; line<64*6; line++) begin
      for (int dot=0; dot<341; dot++) begin
        sprite_dot = dot[8:0];
        seed = seed * 32'd1664525 + 32'd1013904223;
        sprites_load_in = seed[26:0];
        // Dense overlaps, zero-X entries and right-edge clipping.
        if (line%4 == 0) sprites_load_in[10:3] = {5'b0,seed[10:8]};
        if (line%4 == 1) sprites_load_in[10:3] = {5'b11111,seed[10:8]};
        sprites_load = 0;
        if (dot >= 256 && dot < 320) begin
          case (dot%8)
            2: sprites_load=1;
            3: sprites_load=2;
            5: sprites_load=8;
            7: sprites_load=4;
            default: sprites_load=0;
          endcase
        end
        #1;
        if (line%6 >= 2) begin
          hit = x[0]==0 && (hi[0][0] || lo[0][0]);
          expected={attr[7][0],attr[7][2:1],2'b0};
          for (int k=7; k>=0; k--)
            if (x[k]==0 && (hi[k][0] || lo[k][0]))
              expected={attr[k][0],attr[k][2:1],hi[k][0],lo[k][0]};
          if (seed[31:29]==0) begin
            ce=0; tick(); ce=1;
          end
          if ({sprites_is_sprite0,sprites_pixel} !== {hit,expected})
            $fatal(1,"sprite reference line=%0d dot=%0d got=%h expected=%h",
                   line,dot,{sprites_is_sprite0,sprites_pixel},{hit,expected});
          comparisons++;
        end
        tick();
        for (int k=0; k<8; k++) begin
          if (dot<256) begin
            if (x[k]!=0) x[k]--;
            else begin lo[k] >>= 1; hi[k] >>= 1; end
          end
          if (sprites_load[0]) attr[k]=(k==7) ? sprites_load_in[2:0] : attr[k+1];
          if (sprites_load[1]) x[k]=(k==7) ? sprites_load_in[10:3] : x[k+1];
          if (sprites_load[3]) lo[k]=(k==7) ? sprites_load_in[26:19] : lo[k+1];
          if (sprites_load[2]) hi[k]=(k==7) ? sprites_load_in[18:11] : hi[k+1];
        end
        if (line%6 == 0 && dot == 256+line/6) break;
      end
    end
    check(comparisons==256*341, "incomplete sprite comparison");
    $display("PASS: %0d sprite dots including fetch, blanking and CE stalls",comparisons);
  endtask

  initial begin
    // LoopyGen: address latch, fine X, PPUDATA increments and render increments.
    tick();
    drive_loopy_write(5, 8'b1010_0101);
    check(fine_x == 5, "$2005 first write must capture fine X");
    @(negedge clk); loopy_ain = 2; loopy_read = 1; tick();
    @(negedge clk); loopy_read = 0;
    drive_loopy_write(6, 8'h23);
    drive_loopy_write(6, 8'h45);
    check(loopy_v == 15'h2345, "$2006 pair must load current VRAM address");
    drive_loopy_write(0, 8'h04);
    @(negedge clk); loopy_ain = 7; loopy_write = 1; tick();
    check(loopy_v == 15'h2365, "$2007 must increment address by 32 in increment-32 mode");
    @(negedge clk); loopy_write = 0; loopy_read = 1; loopy_ain = 7; tick();
    check(loopy_v == 15'h2385, "$2007 read must also increment address by 32");
    @(negedge clk); loopy_read = 0;
    drive_loopy_write(0, 8'h00);
    @(negedge clk); loopy_ain = 7; loopy_read = 1; tick();
    check(loopy_v == 15'h2386, "$2007 must increment by 1 when PPUCTRL bit 2 is clear");
    @(negedge clk); loopy_read = 0;
    drive_loopy_write(6, 8'h00);
    drive_loopy_write(6, 8'h1F);
    loopy_render = 1; loopy_cycle = 3; tick();
    check(loopy_v[4:0] == 0 && loopy_v[10] == 1,
          "render coarse-X increment must wrap tile column and toggle horizontal nametable");
    loopy_render = 0;

    // Vertical increment rollover and horizontal/full loopy copies.
    drive_loopy_write(6, 8'h03);
    drive_loopy_write(6, 8'hA0); // coarse Y=29, fine Y=0
    loopy_render = 1; loopy_cycle = 251;
    repeat (8) tick();
    check(loopy_v[14:12] == 0 && loopy_v[9:5] == 0 && loopy_v[11] == 1,
          "vertical fine-Y rollover must wrap coarse Y=29 and toggle vertical nametable");
    drive_loopy_write(0, 8'h01); // select horizontal nametable 1
    drive_loopy_write(5, 8'hF8); // coarse X=31
    loopy_cycle = 256; tick();
    check(loopy_v[10] == 1 && loopy_v[4:0] == 31,
          "cycle 256 must copy horizontal scroll bits from temporary address");
    @(negedge clk); loopy_ain = 2; loopy_read = 1; tick();
    @(negedge clk); loopy_read = 0;
    drive_loopy_write(6, 8'h00); drive_loopy_write(6, 8'h55);
    loopy_render = 0; loopy_ain = 7; loopy_read = 1; tick();
    loopy_read = 0;
    check(loopy_v == 15'h0056, "test setup must perturb current address before pre-render copy");
    loopy_render = 1; loopy_pre = 1; loopy_cycle = 304; tick();
    check(loopy_v == 15'h0055,
          "pre-render cycle 304 must copy the complete temporary address");
    loopy_render = 0; loopy_pre = 0;
    drive_loopy_write(6, 8'h23); drive_loopy_write(6, 8'h45);
    @(negedge clk); loopy_ain = 7; loopy_read = 1; tick();
    @(negedge clk); loopy_read = 0;
    loopy_render = 1; loopy_pre = 1; loopy_cycle = 0;
    loopy_frame_start = 1; tick();
    check(loopy_v != 15'h2345,
          "frame re-anchor must not bypass the pre-render scroll transfer");
    loopy_frame_start = 0; loopy_cycle = 304; tick();
    check(loopy_v == 15'h2345,
          "pre-render dot 304 must copy the complete scroll address after re-anchor");
    loopy_render = 0; loopy_pre = 0;

    // ClockGen: CE hold, 341-dot line, vblank edge, and pre-render transition.
    cg_reset = 1; tick();
    check(cg_scanline == 0 && cg_cycle == 0 && cg_vblank,
          "ClockGen reset state mismatch");
    cg_reset = 0; ce = 0; tick();
    check(cg_scanline == 0 && cg_cycle == 0, "ClockGen must hold while CE is low");
    ce = 1;
    repeat (340) tick();
    check(cg_scanline == 0 && cg_cycle == 340 && cg_eol,
          "render-disabled line must end at dot 340");
    tick();
    check(cg_scanline == 1 && cg_cycle == 0, "scanline must advance after dot 340");
    while (!(cg_scanline == 240 && cg_cycle == 340)) tick();
    check(cg_enter, "vblank-entry pulse must assert at scanline 240 dot 340");
    tick();
    check(cg_scanline == 241 && cg_vblank, "vblank must be active from scanline 241");
    while (!(cg_scanline == 260 && cg_cycle == 340)) tick();
    check(cg_exit, "vblank-exit pulse must assert at scanline 260 dot 340");
    tick();
    check(cg_scanline == 9'h1ff && cg_pre && !cg_vblank,
          "vblank exit must enter pre-render scanline");
    cg_render = 1;
    repeat (339) tick();
    check(cg_scanline == 9'h1ff && cg_cycle == 339 && cg_eol,
          "rendered odd frame must skip the final pre-render dot");
    tick();
    check(cg_scanline == 0 && cg_cycle == 0 && !cg_pre,
          "odd-frame pre-render skip must advance directly to scanline zero");
    cg_render = 0;
    repeat (25) tick();
    cg_frame_start = 1; tick();
    check(cg_scanline == 9'h1ff && cg_cycle == 0 && !cg_vblank && cg_pre &&
          !cg_frame_line_start,
          "frame-start event must re-anchor to pre-render without asserting reset");
    cg_frame_start = 0;
    tick();
    check(cg_scanline == 9'h1ff && cg_cycle == 1,
          "pre-render raster must continue advancing after frame re-anchor");
    while (!cg_frame_line_start) tick();
    check(cg_scanline == 9'h1ff && cg_cycle == 340,
          "line-buffer frame pulse must wait for the pre-render line boundary");
    tick();
    check(cg_scanline == 0 && cg_cycle == 0 && !cg_pre && !cg_frame_line_start,
          "pre-render completion must enter visible row 0 and retire the frame pulse");

    // Palette RAM: writes, universal backdrop mirroring, and blocked mirrors.
    palette_addr = 1; palette_din = 6'h2A; palette_write = 1; tick();
    palette_write = 0; #1;
    check(palette_dout == 6'h2A, "palette write/read mismatch");
    palette_addr = 4; #1;
    check(palette_dout == 6'h0F, "palette entry zero must read through universal-color mirror");
    palette_din = 6'h01; palette_write = 1; tick(); palette_write = 0; #1;
    check(palette_dout == 6'h0F, "write to mirrored universal-color address must be ignored");
    palette_addr = 0; #1;
    check(palette_dout == 6'h0F, "universal backdrop color changed through a mirror");

    // PixelMuxer: transparent pixels, priority, and foreground selection.
    mux_bg = 4'hA; mux_obj = 4'h0; #1;
    check(mux_pixel == 4'hA && !mux_is_obj, "transparent object must leave background visible");
    mux_obj = 4'h5; mux_obj_prio = 0; #1;
    check(mux_pixel == 4'h5 && mux_is_obj, "front-priority object must cover background");
    mux_obj_prio = 1; #1;
    check(mux_pixel == 4'hA && !mux_is_obj, "behind-background object must lose to opaque background");
    mux_bg = 4'h8; #1;
    check(mux_pixel == 4'h5 && mux_is_obj, "object must show through transparent background");

    // Sprite address generator: 8x8 table selection, X/Y flip and dummy sprite.
    sag_cycle = 0; sag_temp = 8'h13; tick();
    sag_cycle = 1; sag_temp = 8'h24; tick();
    sag_cycle = 2; sag_temp = 8'hC0; tick();
    sag_cycle = 5; #1;
    check(sag_load == 4'b1000 && sag_load_in[26:19] == 8'h96,
          "sprite X flip must preserve source bit order and load plane 0");
    check(sag_addr == {1'b0, 7'h12, 1'b0, 1'b0, 3'b100},
          "8x8 vertically flipped sprite pattern address mismatch");
    sag_size = 1; sag_temp = 8'h25; sag_cycle = 1; tick();
    sag_temp = 8'h40; sag_cycle = 2; tick();
    sag_cycle = 5; #1;
    check(sag_addr[12] == 1'b1, "8x16 sprite pattern table must come from tile bit zero");
    sag_temp = 8'h10; sag_cycle = 2; tick();
    sag_cycle = 5; #1;
    check(sag_load_in[26:19] == 0, "dummy sprite pattern must be forced transparent");

    // SpriteSet: overlapping sprites resolve to lowest OAM index; transparent
    // sprite zero must allow the next opaque sprite through.
    for (int k=0; k<8; k++) fetch_slot(k, {8'hFF, 8'h00, 8'h00, 2'b01, 1'b0});
    check(sprites_pixel == 5'b00101 && sprites_is_sprite0,
          "overlapping opaque sprites must select sprite zero");
    fetch_slot(0, {8'h00, 8'h00, 8'h00, 2'b01, 1'b0});
    for (int k=1; k<8; k++) fetch_slot(k, {8'hFF, 8'h00, 8'h00, 2'b10, 1'b0});
    check(sprites_pixel == 5'b01001 && !sprites_is_sprite0,
          "transparent sprite zero must expose the next opaque sprite");

    // Background fetch registers and pixel pipeline.
    bg_cycle = 1; bg_vram_data = 8'h3C; tick();
    check(bg_name == 8'h3C, "background name-table fetch was not latched");
    bg_loopy = 0; bg_cycle = 3; bg_vram_data = 8'b11_10_01_00; tick();
    check(bg_dut.current_attribute_table == 2'b00,
          "attribute quadrant 0 selection mismatch");
    bg_loopy[1] = 1; tick();
    check(bg_dut.current_attribute_table == 2'b01,
          "attribute quadrant 1 selection mismatch");
    bg_cycle = 5; bg_vram_data = 8'hFF; tick();
    bg_cycle = 7; bg_enable = 1; bg_vram_data = 8'h00; tick();
    bg_fine_x = 0; #1;
    check(bg_pixel[1:0] == 0, "fine-X zero should select the old pipeline tail");
    repeat (8) begin
      bg_cycle = 0;
      tick();
    end
    #1;
    check(bg_pixel[1:0] == 2'b01, "background low pattern plane did not enter pixel pipeline");

    // PPU register enables, VRAM write gating, PPUDATA read buffering, and NMI/status clear.
    ppu_reset = 1; tick(); ppu_reset = 0;
    drive_ppu_write(0, 8'h80);
    drive_ppu_write(3, 8'h02);
    drive_ppu_write(4, 8'hFF);
    check(ppu_dut.sprite_ram.oam[2] == 8'hE3 && ppu_oam_ptr == 3,
          "$2004 must mask OAM attribute bits 2..4 and increment OAMADDR");
    drive_ppu_write(3, 8'hFF);
    drive_ppu_write(4, 8'h5A);
    check(ppu_oam_ptr == 0, "$2004 write at OAMADDR=255 must wrap to zero");
    drive_ppu_write(3, 8'h02);
    @(negedge clk); ppu_ain = 4; ppu_read = 1; #1;
    check(ppu_dout == 8'hE3, "$2004 read must return the stored OAM attribute byte");
    tick(); @(negedge clk); ppu_read = 0;
    check(ppu_vram_dout == ppu_din, "VRAM write data must mirror CPU data bus");
    drive_ppu_write(6, 8'h20); drive_ppu_write(6, 8'h00);
    @(negedge clk); ppu_ain = 7; ppu_din = 8'h5A; ppu_write = 1;
    #1; check(ppu_vram_w, "non-palette $2007 write must assert VRAM write");
    tick(); @(negedge clk); ppu_write = 0;
    drive_ppu_write(6, 8'h3F); drive_ppu_write(6, 8'h00);
    @(negedge clk); ppu_ain = 7; ppu_write = 1; #1;
    check(!ppu_vram_w, "palette $2007 writes must stay inside palette RAM");
    tick(); @(negedge clk); ppu_write = 0;
    drive_ppu_write(6, 8'h20); drive_ppu_write(6, 8'h00);
    @(negedge clk); ppu_vram_din_manual = 8'hA5; ppu_ain = 7; ppu_read = 1; #1;
    check(ppu_vram_r, "manual $2007 read must assert VRAM read");
    check(ppu_dout == 8'h00, "first $2007 read must immediately return the old buffer value");
    tick(); @(negedge clk); ppu_read = 0; ppu_vram_din_manual = 8'hA5;
    tick();
    @(negedge clk); ppu_vram_din_manual = 8'h3C; ppu_read = 1; #1;
    check(ppu_dout == 8'hA5, "second $2007 read must return the byte fetched by the first read");
    tick(); @(negedge clk); ppu_read = 0;
    tick();
    @(negedge clk); ppu_read = 1; #1;
    check(ppu_dout == 8'h3C, "each $2007 read must return the preceding VRAM byte");
    tick(); @(negedge clk); ppu_read = 0;

    // A palette read is immediate and refills the PPUDATA buffer from the
    // underlying mirrored nametable address.
    drive_ppu_write(6, 8'h3F); drive_ppu_write(6, 8'h01);
    @(negedge clk); ppu_ain = 7; ppu_din = 8'h2A; ppu_write = 1; tick();
    @(negedge clk); ppu_write = 0;
    drive_ppu_write(6, 8'h3F); drive_ppu_write(6, 8'h01);
    @(negedge clk); ppu_vram_din_manual = 8'h69; ppu_ain = 7; ppu_read = 1; #1;
    check(ppu_dout[5:0] == 6'h2A, "palette $2007 read must return palette RAM immediately");
    check(ppu_vram_a == 14'h2F01, "palette $2007 read must fetch the underlying mirrored VRAM address");
    tick(); @(negedge clk); ppu_read = 0; ppu_vram_din_manual = 8'h69;
    tick();
    drive_ppu_write(6, 8'h20); drive_ppu_write(6, 8'h01);
    @(negedge clk); ppu_ain = 7; ppu_read = 1; #1;
    check(ppu_dout == 8'h69, "palette read must refill the PPUDATA buffer from underlying VRAM");
    tick(); @(negedge clk); ppu_read = 0; ppu_vram_din_manual = 8'h69;
    tick(); // Complete this read's refill before changing the VRAM test data.

    // Model the faster synchronous local VRAM clock. It samples the current
    // address during the PPU interval before $2007 is accepted, so the data
    // is ready to capture on that same PPU edge without holding the address.
    ppu_vram_sync_enable = 1;
    drive_ppu_write(6, 8'h25); drive_ppu_write(6, 8'h30);
    @(negedge clk); ppu_ain = 7; ppu_read = 1; #1;
    check(ppu_dout == 8'h69, "synchronous-VRAM first read must return the prior buffer");
    tick(); @(negedge clk); ppu_read = 0;
    tick();
    drive_ppu_write(6, 8'h25); drive_ppu_write(6, 8'h55);
    @(negedge clk); ppu_ain = 7; ppu_read = 1; #1;
    check(ppu_dout == 8'hB0, "synchronous VRAM must refill from the requested address before loopy increments");
    tick(); @(negedge clk); ppu_read = 0;
    tick();
    @(negedge clk); ppu_ain = 7; ppu_read = 1; #1;
    check(ppu_dout == 8'hD5, "synchronous VRAM second refill must return the second requested byte");
    ppu_read = 0;

    // Match cpu_dummy_writes_ppumem test #4: two $2005 writes during VBlank
    // update temporary scroll state but must leave the current $2007 address.
    @(negedge clk); ppu_ain = 2; ppu_read = 1; tick();
    @(negedge clk); ppu_read = 0;
    drive_ppu_write(6, 8'h25); drive_ppu_write(6, 8'h6A);
    drive_ppu_write(5, 8'h55); drive_ppu_write(5, 8'h8C);
    check(ppu_vram_a == 14'h256A, "two $2005 writes must not alter the current $2007 address");
    @(negedge clk); ppu_ain = 7; ppu_read = 1; tick();
    @(negedge clk); ppu_read = 0; tick();
    @(negedge clk); ppu_read = 1; #1;
    check(ppu_dout == 8'hEA, "two $2005 writes must preserve the addressed synchronous-VRAM byte");
    ppu_read = 0;
    ppu_vram_sync_enable = 0;

    // Renderer fetches share the VRAM bus but must not overwrite the CPU's
    // PPUDATA read buffer.
    drive_ppu_write(1, 8'h08);
    ppu_vram_din_manual = 8'hD7;
    repeat (24) tick();
    drive_ppu_write(1, 8'h00);
    drive_ppu_write(6, 8'h20); drive_ppu_write(6, 8'h01);
    @(negedge clk); ppu_ain = 7; ppu_read = 1; #1;
    check(ppu_dout == 8'hEA, "background fetches must not overwrite the PPUDATA read buffer");
    tick(); @(negedge clk); ppu_read = 0; ppu_vram_din_manual = 8'h69;
    tick(); // Retire the explicit PPUDATA read before testing a write.

    drive_ppu_write(6, 8'h20); drive_ppu_write(6, 8'h01);
    @(negedge clk); ppu_ain = 7; ppu_din = 8'hA7; ppu_write = 1; #1;
    check(ppu_vram_w, "non-palette $2007 write must remain enabled after buffered reads");
    tick(); @(negedge clk); ppu_write = 0;
    drive_ppu_write(6, 8'h20); drive_ppu_write(6, 8'h01);
    @(negedge clk); ppu_ain = 7; ppu_read = 1; #1;
    check(ppu_dout == 8'hD7, "$2007 writes must not change the PPUDATA read buffer");
    ppu_read = 0; // Observe the buffer without starting another VRAM read.


    drive_ppu_write(1, 8'h1E);
    check(ppu_render_enable == 2'b11, "$2001 must independently enable background and sprites");
    drive_ppu_write(0, 8'h80);
    while (!(ppu_scanline == 241 && ppu_cycle == 0)) tick();
    @(negedge clk); ppu_ain = 2; #1;
    check(ppu_nmi && ppu_dout[7], "VBlank with NMI enabled must set NMI/status bit");
    ppu_read = 1; tick();
    check(!ppu_nmi, "$2002 read must clear the pending NMI output");
    @(negedge clk); ppu_read = 0;

    ppu_reset = 1; tick(); ppu_reset = 0;
    @(negedge clk); ppu_ain = 7; ppu_read = 1; #1;
    check(ppu_dout == 8'h00, "PPU reset must clear the PPUDATA read buffer");
    ppu_read = 0;

    // Match the first cpu_dummy_writes_ppumem #9 table row. Writes to
    // $2005 seed the PPU I/O bus; an RMW read from write-only $2006 must see
    // that value, then its old/new writes must set PPUADDR to $254A.
    @(negedge clk); ppu_ain = 6; ppu_read = 1; #1;
    check(ppu_dout == 8'h00, "PPU reset must clear the deterministic I/O latch");
    tick(); @(negedge clk); ppu_read = 0;
    drive_ppu_write(6, 8'h25); drive_ppu_write(6, 8'hFA);
    drive_ppu_write(5, 8'h25); drive_ppu_write(5, 8'h25);
    @(negedge clk); ppu_ain = 6; ppu_read = 1; #1;
    check(ppu_dout == 8'h25, "read from write-only $2006 must return the PPU I/O latch");
    tick(); @(negedge clk); ppu_read = 0;
    drive_ppu_write(6, 8'h25); drive_ppu_write(6, 8'h4A);
    check(ppu_vram_a == 14'h254A, "RMW old/new writes to $2006 must set the expected PPUADDR");
    @(negedge clk); ppu_ain = 2; ppu_read = 1; #1;
    check(ppu_dout[4:0] == 5'h0A, "$2002 unused bits must reflect the PPU I/O latch");
    ppu_read = 0;

    compare_sprite_lines();
    // Check the externally visible pixel against the binary X position.
    // Rotate the sole opaque sprite through all slots at every X, including
    // sprites that would normally be clipped at the right edge.
    for (int x=0; x<256; x++) begin
      for (int slot=0; slot<8; slot++) begin
        for (int k=0; k<8; k++)
          fetch_slot(k, {k==slot ? 8'ha5 : 8'h00, k==slot ? 8'h5a : 8'h00,
                         x[7:0], k[1:0], k[2]});
        for (int dot=0; dot<=x+8; dot++) begin
          logic [1:0] pattern;
          pattern=0;
          if (dot>=x && dot<x+8)
            pattern=((8'ha5 >> (dot-x)) & 8'h01) != 0 ? 2'b01 : 2'b10;
          if (sprites_pixel[1:0]!==pattern ||
              sprites_is_sprite0!==(slot==0 && pattern!=0) ||
              (pattern!=0 && sprites_pixel[4:2]!=={slot[2],slot[1:0]}))
            $fatal(1,"sprite X=%0d slot=%0d dot=%0d got=%h expected=%h",x,slot,dot,sprites_pixel,pattern);
          if (dot==x || dot+1==x) begin
            sprite_dot=320; tick();
            sprite_dot={1'b0,dot[7:0]}; ce=0; tick(); ce=1;
            check(sprites_pixel[1:0]===pattern, "sprite advanced while disabled");
          end
          sprite_dot={1'b0,dot[7:0]}; tick();
        end
      end
    end
    $display("PASS: all 256 sprite X positions in all eight slots, enable and CE stalls");
    $display("PASS: LoopyGen, ClockGen, BgPainter, PaletteRam, PixelMuxer, SpriteAddressGen, PPUDATA read buffer, PPU I/O latch and register/NMI paths");
    $finish;
  end
endmodule
