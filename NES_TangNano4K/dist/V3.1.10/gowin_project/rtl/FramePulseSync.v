// Synchronize a frame-start level from the NES clock into the pixel clock and
// convert it to a one-pixel-clock pulse.
module FramePulseSync(
  input  wire dst_clk,
  input  wire reset,
  input  wire async_level,
  output wire dst_pulse
);
  reg sync_meta;
  reg sync_level;
  reg sync_level_d;

  always @(posedge dst_clk) begin
    if (reset) begin
      sync_meta <= 1'b0;
      sync_level <= 1'b0;
      sync_level_d <= 1'b0;
    end else begin
      sync_meta <= async_level;
      sync_level <= sync_meta;
      sync_level_d <= sync_level;
    end
  end

  assign dst_pulse = sync_level && !sync_level_d;
endmodule

// Transfer a one-cycle event between unrelated clocks without requiring the
// source pulse to remain high long enough for the destination to sample it.
module FrameToggleSync(
  input  wire src_clk,
  input  wire dst_clk,
  input  wire reset,
  input  wire src_pulse,
  output wire dst_pulse
);
  reg src_toggle = 1'b0;
  reg toggle_meta = 1'b0;
  reg toggle_sync = 1'b0;
  reg toggle_seen = 1'b0;

  always @(posedge src_clk or posedge reset) begin
    if (reset)
      src_toggle <= 1'b0;
    else if (src_pulse)
      src_toggle <= ~src_toggle;
  end

  always @(posedge dst_clk or posedge reset) begin
    if (reset) begin
      toggle_meta <= 1'b0;
      toggle_sync <= 1'b0;
      toggle_seen <= 1'b0;
    end else begin
      toggle_meta <= src_toggle;
      toggle_sync <= toggle_meta;
      if (toggle_sync != toggle_seen)
        toggle_seen <= toggle_sync;
    end
  end
  // Decode the synchronized toggle combinationally. The PPU samples this
  // one-cycle event on the following destination edge, avoiding an extra
  // registered pulse stage in the two-line row-buffer startup budget.
  assign dst_pulse = toggle_sync != toggle_seen;
endmodule
