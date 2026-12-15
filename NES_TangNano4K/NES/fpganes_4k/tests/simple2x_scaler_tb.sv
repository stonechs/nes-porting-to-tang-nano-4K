`timescale 1ns/1ps
module simple2x_scaler_tb;
  reg clk = 0;
  reg clk_pixel = 0;
  reg reset_frame = 0;
  reg reset_line = 0;
  reg line_start = 0;
  reg [10:0] read_x = 0;
  wire [14:0] outpixel;
  wire frame_available;
  integer x;
  integer expected_source_x;

  always #5 clk = ~clk;
  always #4 clk_pixel = ~clk_pixel;

  Simple2x dut(
    .clk(clk), .clk_pixel(clk_pixel), .inputpixel(15'd0),
    .reset_frame(reset_frame), .reset_line(reset_line),
    .read_x(read_x), .line_start(line_start),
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
    dut.offs = 9'd123;
    dut.y = 8'd19;
    dut.last_reset_line = 1'b1;
    reset_frame = 1'b1;
    @(posedge clk); #1;
    if (dut.offs !== 9'd510 || dut.y !== 8'd0 ||
        dut.completed_bank !== 1'b1 || dut.last_reset_line !== 1'b0 ||
        dut.first_pixel !== 1'b1)
      $fatal(1, "frame re-anchor did not reset line-buffer writer state");
    @(negedge clk);
    reset_frame = 1'b0;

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
    for (x = 1; x < 720; x = x + 1) begin
      read_x = x[10:0];
      @(posedge clk_pixel);
      #1;
      expected_source_x = (x * 16) / 45;
      if (outpixel !== expected_source_x[14:0])
        $fatal(1, "output x=%0d expected source x=%0d, got %0d",
               x, expected_source_x, outpixel);
      @(negedge clk_pixel);
    end

    $display("PASS: all 720 output columns map monotonically from source x=0 through x=255");
    $finish;
  end
endmodule
