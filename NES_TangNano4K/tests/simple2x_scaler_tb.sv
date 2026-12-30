`timescale 1ns/1ps
module simple2x_scaler_tb;
  reg clk = 0;
  reg [8:0] dot = 0;
  reg clk_pixel = 0;
  reg reset_frame = 0;
  reg reset_line = 0;
  reg line_start = 0;
  reg [10:0] read_x = 0;
  reg [14:0] inputpixel = 0;
  wire [14:0] outpixel;
  wire frame_available;
  integer x;
  integer expected_source_x;

  always #5 clk = ~clk;
  always #4 clk_pixel = ~clk_pixel;

  Simple2x dut(
    .clk(clk), .clk_pixel(clk_pixel), .inputpixel(inputpixel), .offs(dot),
    .reset_frame(reset_frame), .reset_line(reset_line),
    .read_active(read_x[9:0]<10'd640), .line_start(line_start),
    .frame_available(frame_available), .outpixel(outpixel)
  );

  initial begin
    // Distinct source-column values make address wrap and endpoint errors visible.
    for (x = 0; x < 256; x = x + 1)
      dut.linebuf[256 + x] = x[14:0];
    dut.completed_sync = 1'b1;
    dut.read_bank = 1'b1;

    // A frame re-anchor must discard partial old-line state and begin writing
    // from the initial source bank without stopping the PPU clock.
    @(negedge clk);
    dot = 9'd340;
    dut.y = 8'd19;
    dut.last_reset_line = 1'b1;
    reset_frame = 1'b1;
    @(posedge clk); #1;
    if (dut.y !== 8'd0 ||
        dut.completed_bank !== 1'b1 || dut.last_reset_line !== 1'b0 ||
        dut.first_pixel !== 1'b1)
      $fatal(1, "frame re-anchor did not reset line-buffer writer state");
    @(negedge clk);
    reset_frame = 1'b0;

    // The write-side line map must match the reader's 0..255 order. A
    // two-pixel rotation here would put source columns 0 and 1 at the right
    // edge of every displayed scanline.
    for (x = 0; x < 256; x = x + 1) begin
      dot = x[8:0];
      inputpixel = x[14:0];
      @(posedge clk); #1;
      if (dut.linebuf[x] !== x[14:0])
        $fatal(1, "source x=%0d was not stored at line-buffer x=%0d: got %0d",
               x, x, dut.linebuf[x]);
      @(negedge clk);
    end
    inputpixel = 15'h7fff;
    for (x = 256; x <= 340; x = x + 1) begin
      dot = x[8:0];
      reset_line = x >= 336;
      @(posedge clk); #1;
      if (dut.linebuf[x-256] !== 15'(x-256) || dut.linebuf[x] !== 15'(x-256))
        $fatal(1, "blanking dot %0d overwrote a line buffer", x);
      @(negedge clk);
    end
    reset_line = 0;
    dot = 0;
    inputpixel = 0;

    @(negedge clk_pixel);
    line_start = 1'b1;
    read_x = 0;
    @(posedge clk_pixel);
    #1;
    if (outpixel !== 15'd0) $fatal(1, "x=0 expected source 0, got %0d", outpixel);

    @(negedge clk_pixel);
    line_start = 1'b0;
    // The first active x=0 read follows the blanking line-start prefetch.
    read_x = 0;
    @(posedge clk_pixel);
    #1;
    if (outpixel !== 15'd0) $fatal(1, "active x=0 expected source 0, got %0d", outpixel);
    @(negedge clk_pixel);
    for (x = 1; x < 640; x = x + 1) begin
      read_x = x[10:0];
      @(posedge clk_pixel);
      #1;
      expected_source_x = (x * 2) / 5;
      if (outpixel !== expected_source_x[14:0])
        $fatal(1, "output x=%0d expected source x=%0d, got %0d",
               x, expected_source_x, outpixel);
      @(negedge clk_pixel);
    end

    $display("PASS: source columns 0..255 write/read in order and all 640 output columns map monotonically");
    $finish;
  end
endmodule
