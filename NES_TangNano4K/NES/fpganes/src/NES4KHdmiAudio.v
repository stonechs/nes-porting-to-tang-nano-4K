// Transfer an NES APU sample to the 25.2 MHz HDMI pixel domain.
// One request per 525 pixel clocks gives an exact 48 kHz sample cadence.
// The NES domain holds the multi-bit mailbox until the next request.
module NES4KHdmiAudio(
  input wire nes_clk, pixel_clk, reset,
  input wire [15:0] nes_sample,
  output wire sample_strobe,
  output reg [15:0] pcm
);
  // 525 = 3 x 5 x 5 x 7. Rotate one-hot digits on carry.
  reg [2:0] p3;
  reg [4:0] p5a, p5b;
  reg [6:0] p7;
  wire wrap = p3[2] && p5a[4] && p5b[4] && p7[6];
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
      p3 <= 1; p5a <= 1; p5b <= 1; p7 <= 1;
      request_toggle <= 0;
      acknowledge_sync <= 0;
      acknowledge_seen <= 0;
      pcm <= 0;
    end else begin
      p3 <= {p3[1:0],p3[2]};
      if (p3[2]) p5a <= {p5a[3:0],p5a[4]};
      if (p3[2] && p5a[4]) p5b <= {p5b[3:0],p5b[4]};
      if (p3[2] && p5a[4] && p5b[4]) p7 <= {p7[5:0],p7[6]};
      if (p3[0] && p5a[0] && p5b[0] && p7[0])
        request_toggle <= ~request_toggle;
      acknowledge_sync <= {acknowledge_sync[0], acknowledge_toggle};
      if (acknowledge_sync[1] != acknowledge_seen) begin
        pcm <= mailbox;
        acknowledge_seen <= acknowledge_sync[1];
      end
    end
  end
  assign sample_strobe = !reset && wrap;
endmodule
