// Divide the 75 MHz HyperRAM user clock by 14 to produce a 5.357143 MHz
// PPU clock; the NES CPU advances once per three PPU rising edges.
module NESClockGen(
  input  wire user_clk,
  input  wire divider_reset,
  input  wire reset_request,
  output wire ppu_clk,
  output wire reset_nes,
  output wire run_nes,
  output reg ram_clk,
  output reg oam_slot
`ifdef NES_4K_AUDIO_SLOTS
  , output wire shared_ce
`endif
);
  reg [2:0] divide_count = 0;
  reg ppu_clk_reg = 0;
  reg [1:0] reset_sync = 2'b11;

  always @(posedge user_clk) begin
    if (divider_reset) begin
      divide_count <= 0;
      ppu_clk_reg <= 0;
    end else begin
      if (divide_count == 3'd6) begin
        divide_count <= 0;
        ppu_clk_reg <= ~ppu_clk_reg;
      end else begin
        divide_count <= divide_count + 1'b1;
      end
    end
  end


`ifdef NES_4K_AUDIO_SLOTS
  // The shared SDPB samples at each PPU transition and three ticks later.
  assign shared_ce = !divider_reset && (divide_count == 6 || divide_count == 2);
`endif
  // Two read slots per dot, three user cycles after either PPU edge.
  always @(posedge user_clk) begin
    if (divider_reset) ram_clk <= 0;
    else ram_clk <= (divide_count >= 3'd2 && divide_count < 3'd6);
  end

  // Launch the selector on the opposite user edge to keep it away from
  // the RAM sampling edge, including after clock-tree skew.
  always @(negedge user_clk) oam_slot <= ppu_clk_reg;

  always @(posedge ppu_clk_reg) begin
    if (reset_request)
      reset_sync <= 2'b11;
    else
      reset_sync <= {reset_sync[0], 1'b0};
  end

  assign ppu_clk = ppu_clk_reg;
  assign reset_nes = reset_sync[1];
  assign run_nes = 1'b1;
endmodule
