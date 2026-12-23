// Transfer an NES APU sample to the 25.2 MHz HDMI pixel domain.
// One request per 525 pixel clocks gives an exact 48 kHz sample cadence.
// The NES domain holds the multi-bit mailbox until the next request.
module NES4KHdmiAudio(
  input wire nes_clk, pixel_clk, reset,
  input wire [15:0] nes_sample,
  output wire sample_strobe,
  output reg [15:0] pcm
);
  reg [9:0] phase;
  reg request_toggle, acknowledge_toggle, acknowledge_seen;
  (* async_reg = "true" *) reg [1:0] request_sync, acknowledge_sync;
  reg [15:0] mailbox;

  always @(posedge nes_clk) begin
    if (reset) begin
      request_sync <= 0;
      acknowledge_toggle <= 0;
      mailbox <= 0;
    end else begin
      request_sync <= {request_sync[0], request_toggle};
      if (request_sync[1] != acknowledge_toggle) begin
        mailbox <= nes_sample;
        acknowledge_toggle <= request_sync[1];
      end
    end
  end

  always @(posedge pixel_clk) begin
    if (reset) begin
      phase <= 0;
      request_toggle <= 0;
      acknowledge_sync <= 0;
      acknowledge_seen <= 0;
      pcm <= 0;
    end else begin
      phase <= phase == 10'd524 ? 10'd0 : phase + 1'b1;
      if (phase == 0)
        request_toggle <= ~request_toggle;
      acknowledge_sync <= {acknowledge_sync[0], acknowledge_toggle};
      if (acknowledge_sync[1] != acknowledge_seen) begin
        pcm <= mailbox;
        acknowledge_seen <= acknowledge_sync[1];
      end
    end
  end
  assign sample_strobe = !reset && phase == 10'd524;
endmodule
