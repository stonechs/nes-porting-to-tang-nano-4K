`timescale 1ns/1ps

// Focused V1.0.115 test: re-anchor the PPU at pre-render and verify that
// address-dependent VRAM data repopulates the background pipeline before the
// first two visible rows. The VRAM model has the same one-PPU-edge response
// latency as a synchronous local RAM read.
module ppu_frame_reanchor_vram_tb;
  logic clk = 0;
  always #5 clk = ~clk;

  logic reset = 1;
  logic ce = 1;
  logic frame_start = 0;
  logic [7:0] cpu_din = 0;
  logic [2:0] cpu_addr = 0;
  logic cpu_read = 0;
  logic cpu_write = 0;
  logic [7:0] vram_din = 0;

  wire [5:0] color;
  wire [7:0] cpu_dout;
  wire nmi;
  wire vram_r, vram_w;
  wire [13:0] vram_addr;
  wire [7:0] vram_dout;
  wire [8:0] scanline, cycle;
  wire [19:0] mapper_flags;
  wire [15:0] sprite_pixel_count, oam_write_count;
  wire [1:0] render_enable, sprite_eval_state;
  wire sprite0_hit, sprite0_pixel_active, sprite0_bg_overlap;
  wire sprite_overflow, selected_sprite_seen, sprite_in_target_window;
  wire [7:0] sprite_oam_ptr;
  wire [3:0] sprite_probe_row;
  wire frame_line_start;

  PPU dut(
    .clk(clk), .ce(ce), .reset(reset), .color(color),
    .din(cpu_din), .dout(cpu_dout), .ain(cpu_addr),
    .read(cpu_read), .write(cpu_write), .nmi(nmi),
    .vram_r(vram_r), .vram_w(vram_w), .vram_a(vram_addr),
    .vram_din(vram_din), .vram_dout(vram_dout),
    .scanline(scanline), .cycle(cycle), .mapper_ppu_flags(mapper_flags),
    .sprite_pixel_count(sprite_pixel_count), .render_enable(render_enable),
    .oam_write_count(oam_write_count), .selected_sprite_seen(selected_sprite_seen),
    .sprite0_hit(sprite0_hit), .sprite0_pixel_active(sprite0_pixel_active),
    .sprite0_bg_overlap(sprite0_bg_overlap), .sprite_overflow_flag(sprite_overflow),
    .sprite_eval_state(sprite_eval_state), .sprite_oam_ptr(sprite_oam_ptr),
    .sprite_in_target_window(sprite_in_target_window),
    .sprite_probe_row(sprite_probe_row), .frame_start(frame_start),
    .frame_line_start(frame_line_start)
  );

  integer pre_name_reads = 0;
  integer pre_bg_pattern_reads = 0;
  integer row0_name_reads = 0;
  integer row0_pattern_reads = 0;
  integer row1_name_reads = 0;
  integer row1_pattern_reads = 0;
  integer row0_nonbackdrop_pixels = 0;
  integer row1_nonbackdrop_pixels = 0;
  logic [13:0] row0_first_pattern_addr = 0;
  logic [13:0] row1_first_pattern_addr = 0;
  logic row0_pattern_seen = 0;
  logic row1_pattern_seen = 0;
  logic saw_frame_line_start = 0;

  function automatic [7:0] vram_lookup(input logic [13:0] address);
    logic [7:0] tile_id;
    begin
      if (address[13:12] == 2'b10) begin
        // Nametable tiles are non-zero and vary with both row and column;
        // attribute bytes remain palette zero.
        if (address[9:0] < 10'd960) begin
          tile_id = (address[9:5] ^ address[4:0]) | 8'h01;
          vram_lookup = tile_id;
        end else begin
          vram_lookup = 8'h00;
        end
      end else begin
        // Make the two pattern planes and fine-Y rows distinguishable.
        vram_lookup = address[3]
                    ? (8'h55 ^ {5'b0, address[2:0]})
                    : (8'hAA ^ {5'b0, address[2:0]});
      end
    end
  endfunction

  // Synchronous RAM model: data returned for the current address is visible
  // to the PPU on the following PPU edge.
  always @(posedge clk) begin
    if (reset) begin
      vram_din <= 8'h00;
    end else if (vram_r) begin
      vram_din <= vram_lookup(vram_addr);
      if (scanline == 9'd511) begin
        if (vram_addr[13:12] == 2'b10) begin
          if (cycle < 9'd256 || (cycle >= 9'd320 && cycle < 9'd337))
            pre_name_reads <= pre_name_reads + 1;
        end else if (cycle < 9'd256 || (cycle >= 9'd320 && cycle < 9'd337)) begin
          pre_bg_pattern_reads <= pre_bg_pattern_reads + 1;
        end
      end else if (scanline == 0) begin
        if (vram_addr[13:12] == 2'b10) row0_name_reads <= row0_name_reads + 1;
        else begin
          row0_pattern_reads <= row0_pattern_reads + 1;
          if (!row0_pattern_seen) begin
            row0_pattern_seen <= 1;
            row0_first_pattern_addr <= vram_addr;
          end
        end
      end else if (scanline == 1) begin
        if (vram_addr[13:12] == 2'b10) row1_name_reads <= row1_name_reads + 1;
        else begin
          row1_pattern_reads <= row1_pattern_reads + 1;
          if (!row1_pattern_seen) begin
            row1_pattern_seen <= 1;
            row1_first_pattern_addr <= vram_addr;
          end
        end
      end
    end else begin
      vram_din <= 8'h00;
    end
  end

  always @(posedge clk) begin
    if (!reset && scanline == 0 && cycle >= 9'd8 && cycle < 9'd256 && color != 6'h0F)
      row0_nonbackdrop_pixels <= row0_nonbackdrop_pixels + 1;
    if (!reset && scanline == 1 && cycle >= 9'd8 && cycle < 9'd256 && color != 6'h0F)
      row1_nonbackdrop_pixels <= row1_nonbackdrop_pixels + 1;
    if (!reset && frame_line_start)
      saw_frame_line_start <= 1;
  end

  task automatic tick;
    begin
      @(posedge clk);
      #1;
    end
  endtask

  task automatic check(input logic condition, input string message);
    begin
      if (!condition) $fatal(1, "FAIL: %s", message);
    end
  endtask

  task automatic cpu_write_reg(input logic [2:0] address, input logic [7:0] value);
    begin
      @(negedge clk);
      cpu_addr = address;
      cpu_din = value;
      cpu_write = 1;
      tick();
      @(negedge clk);
      cpu_write = 0;
    end
  endtask

  integer i;
  initial begin
    // Set up nine in-range sprites. This naturally exercises sprite overflow
    // during row-0 evaluation without coupling the test to CHR sprite pixels.
    for (i = 0; i < 256; i = i + 1)
      dut.sprite_ram.oam[i] = ((i & 3) == 0) ? 8'hF8 : 8'h00;
    for (i = 0; i < 9; i = i + 1) begin
      dut.sprite_ram.oam[i * 4 + 0] = 8'h00; // Y
      dut.sprite_ram.oam[i * 4 + 1] = 8'h01; // tile
      dut.sprite_ram.oam[i * 4 + 2] = 8'h00; // attributes
      dut.sprite_ram.oam[i * 4 + 3] = 8'd16 + (i[7:0] << 3); // X
    end

    repeat (3) tick();
    @(negedge clk);
    reset = 0;
    cpu_write_reg(0, 8'h80); // Enable PPU NMI so the NMI latch is exercised.
    cpu_write_reg(1, 8'h1E); // Enable BG/sprites and both left-edge masks.
    cpu_write_reg(5, 8'h29); // Seed loopy_t X coarse/fine scroll.
    cpu_write_reg(5, 8'h13); // Seed loopy_t Y coarse/fine scroll.

    // Place the previous raster at the real vblank-exit edge with stale
    // frame flags. This checks that the ordinary exit edge retires overflow
    // and sprite-0-hit before the following HDMI frame-start event.
    @(negedge clk);
    dut.clock.scanline = 9'd260;
    dut.clock.cycle = 9'd340;
    dut.clock.is_in_vblank = 1'b1;
    dut.clock.is_pre_render = 1'b0;
    dut.clock.second_frame = 1'b0;
    dut.clock.frame_reanchor_pending = 1'b0;
    dut.nmi_occured = 1'b1;
    dut.sprite0_hit_bg = 1'b1;
    dut.sprite_ram.spr_overflow = 1'b1;
    dut.sprite_ram.state = 2'b11;
    dut.sprite_ram.p = 3'd7;
    dut.sprite_ram.oam_ptr = 8'h40;
    dut.sprite_ram.sprite0_curr = 1'b1;
    tick();
    check(scanline == 9'h1FF && cycle == 0 && dut.clock.is_pre_render,
          "vblank exit must put the raster at pre-render");
    check(!dut.nmi_occured && !dut.clock.is_in_vblank && !sprite_overflow && !sprite0_hit,
          "vblank exit must clear NMI, vblank, overflow and sprite-0-hit state");
    check(sprite_eval_state == 0 && sprite_oam_ptr == 0,
          "vblank exit must reset sprite evaluation state");

    // Deliberately seed stale vblank/NMI levels at the HDMI frame event. The
    // actual design clears these synchronously on frame_start.
    @(negedge clk);
    dut.clock.is_in_vblank = 1'b1;
    dut.nmi_occured = 1'b1;
    // Make the background state visibly stale so the pre-render fetch window
    // must replace it; this is observation setup, not a production reset.
    dut.bg_painter.playfield_pipe_1 = 16'hDEAD;
    dut.bg_painter.playfield_pipe_2 = 16'hBEEF;
    dut.bg_painter.playfield_pipe_3 = 9'h155;
    dut.bg_painter.playfield_pipe_4 = 9'h0AA;
    dut.bg_painter.current_name_table = 8'hEE;
    dut.bg_painter.current_attribute_table = 2'b11;
    dut.bg_painter.bg0 = 8'hCC;
    frame_start = 1;
    tick();
    @(negedge clk);
    frame_start = 0;
    check(scanline == 9'h1FF && cycle == 0 && dut.clock.is_pre_render,
          "frame-start event must re-anchor to pre-render dot 0");
    check(!dut.nmi_occured && !dut.clock.is_in_vblank,
          "frame-start must clear stale NMI/vblank state");
    check(sprite_eval_state == 0 && sprite_oam_ptr == 0,
          "frame-start must reset sprite evaluator state and OAM pointer");
    check(render_enable == 2'b11,
          "frame re-anchor must preserve game PPUMASK rendering enables");

    while (!frame_line_start) tick();
    check(scanline == 9'h1FF && cycle == 9'd339,
          "row-buffer reset must wait until the pre-render line end");
    check(pre_name_reads >= 32 && pre_bg_pattern_reads >= 32,
          "pre-render must issue nametable and background pattern fetches");
    check(dut.bg_painter.playfield_pipe_1 != 16'hDEAD &&
          dut.bg_painter.playfield_pipe_2 != 16'hBEEF &&
          dut.bg_painter.playfield_pipe_3 != 9'h155 &&
          dut.bg_painter.playfield_pipe_4 != 9'h0AA &&
          dut.bg_painter.current_name_table != 8'hEE &&
          dut.bg_painter.current_attribute_table != 2'b11 &&
          dut.bg_painter.bg0 != 8'hCC,
          "pre-render fetches must replace stale background pipeline state");
    tick();
    check(scanline == 0 && cycle == 0 && saw_frame_line_start,
          "pre-render completion must align the row-buffer reset with visible row 0");
    // The pre-render fetches at dots 323 and 331 advance coarse X after the
    // dot-304 v=t transfer. At visible row 0, v is therefore t+2.
    check(dut.loopy0.loopy_t == 15'h3045 &&
          dut.loopy0.loopy_v == 15'h3047 && dut.loopy0.loopy_x == 3'd1,
          "pre-render fetches must start from the CPU-programmed scroll state");

    while (!(scanline == 1 && cycle == 0)) tick();
    check(row0_name_reads >= 32 && row0_pattern_reads >= 32,
          "visible row 0 must fetch address-dependent nametable and CHR data");
    check(row0_nonbackdrop_pixels > 32,
          "visible row 0 must render pixels from the refilled background shifters");
    check(row0_pattern_seen,
          "visible row 0 must issue at least one CHR pattern fetch");

    while (!(scanline == 2 && cycle == 0)) tick();
    check(row1_name_reads >= 32 && row1_pattern_reads >= 32,
          "visible row 1 must fetch address-dependent nametable and CHR data");
    check(row1_nonbackdrop_pixels > 32,
          "visible row 1 must render pixels from the refilled background shifters");
    check(row1_pattern_seen && row1_first_pattern_addr != row0_first_pattern_addr,
          "row 1 must fetch a different fine-Y pattern address than row 0");
    check(sprite_overflow,
          "nine in-range sprites must naturally set the overflow status during row 0 evaluation");
    // Run through a natural PPU vblank, acknowledge NMI via PPUSTATUS, and
    // then verify the normal vblank-exit edge clears per-frame sprite flags.
    while (!nmi) tick();
    check(dut.clock.is_in_vblank && dut.nmi_occured,
          "PPU NMI must assert when the natural vblank interval begins");
    @(negedge clk);
    cpu_addr = 3'd2;
    cpu_read = 1;
    tick();
    @(negedge clk);
    cpu_read = 0;
    check(!nmi && !dut.nmi_occured && dut.clock.is_in_vblank,
          "reading PPUSTATUS must clear NMI while vblank remains active");
    while (!(scanline == 9'd260 && cycle == 9'd340)) tick();
    check(sprite_overflow,
          "sprite overflow must remain set until the natural vblank-exit edge");
    tick();
    check(scanline == 9'h1FF && cycle == 0 && !dut.clock.second_frame &&
          !dut.clock.is_in_vblank && !dut.nmi_occured &&
          !sprite_overflow && !sprite0_hit,
          "natural vblank exit must clear frame flags and advance odd/even parity");

    // A second HDMI event should re-anchor an already-running PPU without
    // disturbing the CPU-programmed scroll/PPUMASK state or frame parity.
    repeat (24) tick();
    @(negedge clk);
    frame_start = 1;
    tick();
    @(negedge clk);
    frame_start = 0;
    check(scanline == 9'h1FF && cycle == 0 && !dut.clock.second_frame &&
          !dut.clock.is_in_vblank && !dut.nmi_occured && render_enable == 2'b11,
          "second frame event must preserve parity/render state and clear frame-local status");
    while (!(scanline == 9'h1FF && cycle == 305)) tick();
    check(dut.loopy0.loopy_v == 15'h3045 && dut.loopy0.loopy_t == 15'h3045 &&
          dut.loopy0.loopy_x == 3'd1,
          "second pre-render dot 304 must restore the CPU-programmed scroll state");
    while (!frame_line_start) tick();
    check(scanline == 9'h1FF && cycle == 9'd340,
          "even-frame pre-render must finish at dot 340 after second re-anchor");
    tick();
    check(scanline == 0 && cycle == 0 && render_enable == 2'b11,
          "second pre-render must return to visible row 0 with rendering enabled");

    $display("PASS: frame flags/NMI/sprites, tagged VRAM rows, scroll, and two re-anchors verified");
    $display("      pre-render NT/CHR=%0d/%0d; row0 NT/CHR/nonbackdrop=%0d/%0d/%0d; row1=%0d/%0d/%0d",
             pre_name_reads, pre_bg_pattern_reads,
             row0_name_reads, row0_pattern_reads, row0_nonbackdrop_pixels,
             row1_name_reads, row1_pattern_reads, row1_nonbackdrop_pixels);
    $display("      row0 pattern address=0x%04X; row1 pattern address=0x%04X",
             row0_first_pattern_addr, row1_first_pattern_addr);
    $finish;
  end

  initial begin
    #2_000_000;
    $fatal(1, "timeout waiting for frame re-anchor VRAM test");
  end
endmodule
