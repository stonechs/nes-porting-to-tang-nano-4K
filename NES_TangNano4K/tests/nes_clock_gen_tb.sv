`timescale 1ns/1ps

module nes_clock_gen_tb;
  reg user_clk = 0;
  reg divider_reset = 1;
  reg reset_request = 1;
  wire ppu_clk, ram_clk, oam_slot;
  wire reset_nes;
  wire run_nes;
  integer user_cycles = 0;
  integer last_toggle_cycle = -1;
  integer last_rise_cycle = -1;
  integer toggle_count = 0;
  integer phase_test_toggle_count = 0;
  reg previous_level = 0;

  always #6.666667 user_clk = ~user_clk; // 75 MHz HyperRAM user clock

  NESClockGen dut(
    .user_clk(user_clk),
    .divider_reset(divider_reset),
    .reset_request(reset_request),
    .ppu_clk(ppu_clk),
    .reset_nes(reset_nes),
    .run_nes(run_nes), .ram_clk(ram_clk), .oam_slot(oam_slot)
  );

  // Count from the first active user edge, independently of the DUT's
  // divider. Both reset requests and a divider restart are exercised below.
  integer half_dot = 0;
  always @(posedge user_clk) begin
    if (divider_reset) half_dot = 0;
    else half_dot = (half_dot + 1) % 7;
    #1;
    if (ram_clk !== (half_dot >= 3))
      $fatal(1, "shared RAM read phase mismatch at user phase %0d",half_dot);
    if (ram_clk && oam_slot !== ppu_clk)
      $fatal(1, "wrong OAM/TND slot for PPU phase %0d",ppu_clk);
    user_cycles = user_cycles + 1;
    if (divider_reset && ppu_clk !== 1'b0)
      $fatal(1, "PPU clock did not stay low during divider reset");
  end

  // Divider reset starts a new PPU phase. Do not compare the first edge
  // after restart with the last edge from before the stopped-clock interval.
  always @(posedge divider_reset) begin
    last_toggle_cycle = -1;
    last_rise_cycle = -1;
  end

  always @(ppu_clk) begin
    #2;
    if (!divider_reset) begin
      if (last_toggle_cycle >= 0) begin
        if (user_cycles - last_toggle_cycle != 7)
          $fatal(1, "PPU half-period was %0d user cycles, expected exactly 7", user_cycles-last_toggle_cycle);
      end
      last_toggle_cycle = user_cycles;
      previous_level = ppu_clk;
      toggle_count = toggle_count + 1;
      if (ppu_clk) begin
        if (last_rise_cycle >= 0 && user_cycles - last_rise_cycle != 14)
          $fatal(1, "PPU period was %0d user cycles, expected exactly 14", user_cycles-last_rise_cycle);
        last_rise_cycle = user_cycles;
      end
    end
  end

  initial begin
    repeat (4) @(posedge user_clk);
    #2 divider_reset = 0;

    repeat (1000000) @(posedge user_clk);
    #3;
    if (toggle_count < 142856 || toggle_count > 142858)
      $fatal(1, "Unexpected PPU clock transitions over 1,000,000 user cycles: %0d", toggle_count);
    if (run_nes !== 1'b1)
      $fatal(1, "NES clock enable is not continuously asserted");
    if (reset_nes !== 1'b1)
      $fatal(1, "NES reset released before reset_request was removed");

    reset_request = 0;
    repeat (1) @(posedge ppu_clk);
    #3;
    if (reset_nes !== 1'b1)
      $fatal(1, "Reset released before two PPU clock edges");
    @(posedge ppu_clk);
    #3;
    if (reset_nes !== 1'b0)
      $fatal(1, "Reset did not release after two synchronized PPU edges");

    // Reset requests are sampled synchronously by the PPU domain; they must
    // not stop or rephase the /14 divider.
    reset_request = 1;
    #1;
    if (reset_nes !== 1'b0)
      $fatal(1, "Reset changed before a PPU edge sampled the request");
    phase_test_toggle_count = toggle_count;
    @(posedge ppu_clk);
    #3;
    if (reset_nes !== 1'b1)
      $fatal(1, "Reset request was not asserted on a PPU edge");
    repeat (50) @(posedge user_clk);
    #3;
    if (toggle_count < phase_test_toggle_count + 6)
      $fatal(1, "PPU divider stopped while NES reset was asserted");
    reset_request = 0;
    @(posedge ppu_clk);
    #3;
    if (reset_nes !== 1'b1)
      $fatal(1, "Reset released before two PPU edges after a running-clock reset");
    @(posedge ppu_clk);
    #3;
    if (reset_nes !== 1'b0)
      $fatal(1, "Reset did not release after two PPU edges with clock running");

    divider_reset = 1;
    repeat (3) @(posedge user_clk);
    #3;
    if (ppu_clk !== 1'b0)
      $fatal(1, "PPU clock did not reset to low");
    if (reset_nes !== 1'b0)
      $fatal(1, "Unexpected reset before pressing reset with PPU clock stopped");

    reset_request = 1;
    #1;
    if (reset_nes !== 1'b0)
      $fatal(1, "Reset changed while the PPU clock was stopped");
    reset_request = 0;
    #1;
    if (reset_nes !== 1'b0)
      $fatal(1, "Reset state changed without PPU clock edges");

    reset_request = 1;
    divider_reset = 0;
    @(posedge ppu_clk);
    #3;
    if (reset_nes !== 1'b1)
      $fatal(1, "Reset request was not sampled after the PPU clock restarted");
    reset_request = 0;
    @(posedge ppu_clk);
    #3;
    if (reset_nes !== 1'b1)
      $fatal(1, "Reset released before two PPU edges after restart");
    @(posedge ppu_clk);
    #3;
    if (reset_nes !== 1'b0)
      $fatal(1, "Reset did not release after two PPU edges after restart");

    $display("PASS: fixed /14 PPU clock, /7 RAM clock, slot selection and reset assertion/release with clock stopped");
    $finish;
  end
endmodule
