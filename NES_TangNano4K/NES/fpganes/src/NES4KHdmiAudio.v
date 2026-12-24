// Transfer an NES APU sample to the 25.2 MHz HDMI pixel domain.
// One request per 525 pixel clocks gives an exact 48 kHz sample cadence.
// The NES domain holds the multi-bit mailbox until the next request.
module NES4KHdmiAudio(
  input wire nes_clk, pixel_clk, reset,
  input wire [15:0] nes_sample,
  output wire sample_strobe,
  output reg [15:0] pcm
);
  // Right-shifting maximal-length 10-bit LFSR, truncated to 525 states.
  // From 10'h3ff, state 524 is 10'h2ce with feedback bit 0 XOR bit 3.
  reg [9:0] phase_lfsr;
  wire wrap = phase_lfsr == 10'h2ce;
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
      phase_lfsr <= 10'h3ff;
      request_toggle <= 0;
      acknowledge_sync <= 0;
      acknowledge_seen <= 0;
      pcm <= 0;
    end else begin
      if (wrap) phase_lfsr <= 10'h3ff;
      else phase_lfsr <= {phase_lfsr[0] ^ phase_lfsr[3], phase_lfsr[9:1]};
      if (phase_lfsr == 10'h3ff)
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
