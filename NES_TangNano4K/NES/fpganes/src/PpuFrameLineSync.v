// Re-anchor the HDMI vertical raster on a synchronized PPU frame pulse.
// The correction is deferred to a complete pixel-line boundary so horizontal
// timing remains continuous. The current partial frame may be shortened.
module PpuFrameLineSync(
  input  wire clk,
  input  wire reset,
  input  wire frame_pulse,
  input  wire line_end,
  output wire reanchor
);
  reg pending = 1'b0;

  assign reanchor = line_end && (pending || frame_pulse);

  always @(posedge clk) begin
    if (reset)
      pending <= 1'b0;
    else if (reanchor)
      pending <= 1'b0;
    else if (frame_pulse)
      pending <= 1'b1;
  end
endmodule
