`timescale 1ns/1ps

// The Gowin serializer primitives are irrelevant to this raster/CDC test.
module tmds_channel #(parameter CN = 0)(
  input logic clk_pixel,
  input logic [7:0] video_data,
  input logic [3:0] data_island_data,
  input logic [1:0] control_data,
  input logic [2:0] mode,
  output logic [9:0] tmds
);
  always_ff @(posedge clk_pixel) tmds <= {2'b10, video_data};
endmodule

module OSER10 #(parameter GSREN = "false", parameter LSREN = "false")(
  output wire Q,
  input wire D0, D1, D2, D3, D4, D5, D6, D7, D8, D9,
  input wire PCLK, FCLK
);
  assign Q = D0;
endmodule

module TLVDS_OBUF(input wire I, output wire O, output wire OB);
  assign O = I;
  assign OB = ~I;
endmodule

module frame_reanchor_end_to_end_tb;
  logic clk_pixel = 0;
  logic clk_serial = 0;
  logic clk_user = 0;
  logic reset = 1;
  logic show_nes = 0;
  always #19.841270 clk_pixel = ~clk_pixel; // 25.2 MHz
  always #3.968254 clk_serial = ~clk_serial; // 126 MHz; serializer outputs are stubbed
  always #6.666667 clk_user = ~clk_user; // 75 MHz

  wire signed [10:0] sample_x;
  wire signed [9:0] sample_y;
  wire sample_de, sample_hsync, sample_vsync;
  wire tmds_clk_p, tmds_clk_n;
  wire [2:0] tmds_data_p, tmds_data_n;
  hdmi_tx hdmi_raster(
    .pixelClock(clk_pixel), .serialClock(clk_serial),
    .inActiveDisplay(sample_de), .hSync(sample_hsync), .vSync(sample_vsync),
    .redByte(8'h00), .greenByte(8'h00), .blueByte(8'h00),
    .hPosCounter(sample_x), .vPosCounter(sample_y),
    .tmds_clk_p(tmds_clk_p), .tmds_clk_n(tmds_clk_n),
    .tmds_data_p(tmds_data_p), .tmds_data_n(tmds_data_n)
  );

  wire frame_event_src = (sample_x == -11'sd65) && (sample_y == -10'sd4);
  wire raster_sync = (sample_x == -11'sd65) && (sample_y == 10'sd0);
  wire ppu_clk, ppu_reset, run_nes;
  NESClockGen ppu_clock(
    .user_clk(clk_user), .divider_reset(reset),
    .reset_request(reset || !show_nes),
    .ppu_clk(ppu_clk), .reset_nes(ppu_reset), .run_nes(run_nes)
  );

  wire ppu_frame_start;
  FrameToggleSync frame_event_cdc(
    .src_clk(clk_pixel), .dst_clk(ppu_clk), .reset(reset),
    .src_pulse(frame_event_src), .dst_pulse(ppu_frame_start)
  );

  // Mirror VgaDriver's sync/hcounter equations. Its legacy source has
  // duplicate ANSI net declarations that Verilator rejects.
  logic [9:0] vga_hcounter = 0;
  logic [9:0] vga_vcounter = 0;
  wire [9:0] next_h = ((vga_hcounter == 10'd799) || raster_sync) ? 10'd0 : vga_hcounter + 10'd1;
  wire [9:0] next_active_x = next_h - 10'd64;
  wire next_line_parity = raster_sync ? 1'b0 :
                          (vga_hcounter == 10'd799) ? !vga_vcounter[0] : vga_vcounter[0];
  wire [10:0] next_pixel_x = {next_line_parity, next_active_x};
  wire [14:0] scaler_pixel;
  always @(posedge clk_pixel) begin
    if (raster_sync) begin
      vga_hcounter <= 0;
      vga_vcounter <= 0;
    end else if (vga_hcounter == 10'd799) begin
      vga_hcounter <= 0;
      vga_vcounter <= (vga_vcounter == 10'd524) ? 0 : vga_vcounter + 10'd1;
    end else begin
      vga_hcounter <= vga_hcounter + 10'd1;
    end
  end

  wire [5:0] ppu_color;
  wire [7:0] ppu_dout, vram_dout;
  wire ppu_nmi, vram_r, vram_w;
  wire [13:0] vram_a;
  wire [8:0] scanline, cycle;
  wire [19:0] mapper_flags;
  wire [15:0] sprite_count, oam_write_count;
  wire [1:0] render_enable;
  wire ppu_frame_line_start;
  PPU ppu(
    .clk(ppu_clk), .ce(1'b1), .reset(ppu_reset), .color(ppu_color),
    .din(8'h00), .dout(ppu_dout), .ain(3'b000), .read(1'b0), .write(1'b0),
    .nmi(ppu_nmi), .vram_r(vram_r), .vram_w(vram_w), .vram_a(vram_a),
    .vram_din(8'h00), .vram_dout(vram_dout),
    .scanline(scanline), .cycle(cycle), .mapper_ppu_flags(mapper_flags),
    .sprite_pixel_count(sprite_count), .render_enable(render_enable),
    .oam_write_count(oam_write_count), .frame_start(ppu_frame_start),
    .frame_line_start(ppu_frame_line_start)
  );

  // Line-coded diagnostic pixels make the actual PPU raster position visible
  // through the real Simple2x dual-clock buffer path.
  wire [14:0] diagnostic_pixel = {scanline[8:0], cycle[5:0]};
  wire line_start = (vga_hcounter == 10'd63);
  wire frame_available;
  Simple2x scaler(
    .clk(ppu_clk), .clk_pixel(clk_pixel), .inputpixel(diagnostic_pixel), .offs(cycle),
    .reset_frame(ppu_frame_line_start), .reset_line(cycle[8:3] == 6'd42),
    .read_active(next_pixel_x[9:0]<10'd640), .line_start(line_start),
    .frame_available(frame_available), .outpixel(scaler_pixel)
  );

  integer source_event_count = 0;
  integer ppu_event_count = 0;
  integer ppu_visible_start_count = 0;
  integer active_row_start_count = 0;
  integer ppu_row0_complete_count = 0;
  integer ppu_row1_complete_count = 0;
  integer ppu_edges = 0;
  integer edge_period_ticks = 0;
  integer last_ppu_user_tick = -1;
  integer user_tick = 0;
  logic saw_row0_complete = 0;
  logic saw_row1_complete = 0;
  logic raster_origin_seen = 0;
  logic [14:0] row0_first_pixel;
  logic [14:0] row1_first_pixel;
  logic [14:0] row2_first_pixel;

  always @(posedge clk_user)
    if (!reset) user_tick <= user_tick + 1;

  // Check signed raster coordinates and negative sync.
  always @(posedge clk_pixel) begin
    if (sample_x < -11'sd160 || sample_x > 11'sd639 ||
        sample_y < -10'sd45 || sample_y > 10'sd479)
      $fatal(1, "640x480 raster counter out of range");
    if (sample_de !== ((sample_x >= 0) && (sample_y >= 0)))
      $fatal(1, "640x480 active display mismatch");
    if (sample_hsync !== !((sample_x >= -11'sd144) && (sample_x < -11'sd48)))
      $fatal(1, "640x480 horizontal sync mismatch");
    if (sample_vsync !== !((sample_y >= -10'sd35) && (sample_y < -10'sd33)))
      $fatal(1, "640x480 vertical sync mismatch");
  end

  always @(posedge clk_pixel) begin
    if (!reset && raster_sync && source_event_count != 0)
      raster_origin_seen <= 1;
    if (reset)
      show_nes <= 0;
    else if (frame_event_src)
      show_nes <= 1;

    if (!reset && frame_event_src) begin
      source_event_count <= source_event_count + 1;
      if (sample_x !== -11'sd65 || sample_y !== -10'sd4)
        $fatal(1, "HDMI frame event did not originate at (-65,-4)");
    end
  end

  always @(posedge ppu_clk) begin
    if (!reset) begin
      ppu_edges <= ppu_edges + 1;
      if (last_ppu_user_tick >= 0) begin
        edge_period_ticks <= user_tick - last_ppu_user_tick;
        if ((user_tick - last_ppu_user_tick) != 14)
          $fatal(1, "PPU divider period changed across frame event: %0d user clocks",
                 user_tick - last_ppu_user_tick);
      end
      last_ppu_user_tick <= user_tick;

      if (ppu_frame_start) begin
        ppu_event_count <= ppu_event_count + 1;
        if (ppu_reset)
          $fatal(1, "PPU frame event arrived while the PPU was held in reset");
        #1;
        if (scanline !== 9'd511 || cycle !== 9'd0)
          $fatal(1, "PPU did not re-anchor to pre-render line, cycle 0");
        if (ppu_frame_line_start)
          $fatal(1, "line buffer reset before pre-render fetches completed");
      end

      if (ppu_frame_line_start) begin
        ppu_visible_start_count <= ppu_visible_start_count + 1;
        #1;
        if (scanline !== 9'd0 || cycle !== 9'd0)
          $fatal(1, "visible-row frame pulse did not coincide with row 0 start");
        if (scaler.offs !== 9'd0 || scaler.y !== 8'd0 ||
            scaler.completed_bank !== 1'b1)
          $fatal(1, "line-buffer writer did not reset with PPU frame event: offs=%0d y=%0d bank=%0d", scaler.offs, scaler.y, scaler.completed_bank);
      end

      if (!saw_row0_complete && scanline == 9'd1 && cycle == 9'd0) begin
        saw_row0_complete <= 1;
        ppu_row0_complete_count <= ppu_row0_complete_count + 1;
        if (scaler.completed_bank !== 1'b0)
          $fatal(1, "PPU row 0 completed without publishing bank 0");
      end
      if (!saw_row1_complete && scanline == 9'd2 && cycle == 9'd0) begin
        saw_row1_complete <= 1;
        ppu_row1_complete_count <= ppu_row1_complete_count + 1;
        if (scaler.completed_bank !== 1'b1)
          $fatal(1, "PPU row 1 completed without publishing bank 1");
      end
    end
  end

  always @(posedge clk_pixel) begin
    if (!reset && raster_origin_seen && line_start && vga_vcounter < 10'd4) begin
      #1;
      case (vga_vcounter)
        10'd0: begin
          row0_first_pixel = scaler_pixel;
          if (!saw_row0_complete || scaler.completed_sync !== 1'b0 ||
              scaler.read_bank !== 1'b0)
            $fatal(1, "HDMI row 0 started before PPU row 0 was published: saw=%0b sync=%0b read=%0b completed=%0b y=%0d offs=%0d", saw_row0_complete, scaler.completed_sync, scaler.read_bank, scaler.completed_bank, scaler.y, scaler.offs);
        end
        10'd1: begin
          row1_first_pixel = scaler_pixel;
          if (scaler.read_bank !== 1'b0)
            $fatal(1, "2x HDMI row 1 did not reuse PPU row 0");
        end
        10'd2: begin
          row2_first_pixel = scaler_pixel;
          if (!saw_row1_complete || scaler.completed_sync !== 1'b1 ||
              scaler.read_bank !== 1'b1)
            $fatal(1, "HDMI row 2 started before PPU row 1 was published");
        end
        10'd3: begin
          if (scaler.read_bank !== 1'b1)
            $fatal(1, "2x HDMI row 3 did not reuse PPU row 1");
        end
      endcase
      active_row_start_count <= active_row_start_count + 1;
    end
  end

  initial begin
    repeat (6) @(posedge clk_pixel);
    #1 reset = 0;

    wait (active_row_start_count == 4);
    #2;
    if (source_event_count != 1 || ppu_event_count != 1 || ppu_visible_start_count != 1)
      $fatal(1, "expected one HDMI, PPU and visible-row event, observed %0d/%0d/%0d",
             source_event_count, ppu_event_count, ppu_visible_start_count);
    if (!saw_row0_complete || !saw_row1_complete)
      $fatal(1, "PPU did not complete the first two source rows");
    if (row0_first_pixel !== row1_first_pixel)
      $fatal(1, "first two HDMI rows should read the same PPU source row");
    if (row0_first_pixel[14:6] !== 9'd0 || row2_first_pixel[14:6] !== 9'd1)
      $fatal(1, "line-buffer read data does not match the completed PPU source row");
    if (edge_period_ticks != 14)
      $fatal(1, "PPU clock did not remain free-running at /14");

    $display("PASS: HDMI (-65,-4) event crossed CDC, re-anchored pre-render, and row 0 was prefetched before HDMI row 0");
    $display("      row0 complete=%0d, row1 complete=%0d, HDMI row starts=%0d, PPU period=%0d user clocks",
             ppu_row0_complete_count, ppu_row1_complete_count,
             active_row_start_count, edge_period_ticks);
    $finish;
  end

  initial begin
    #2_000_000;
    $fatal(1, "timeout waiting for HDMI-to-PPU line-buffer startup sequence");
  end
endmodule
