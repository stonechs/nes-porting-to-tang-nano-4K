`timescale 1ns/1ps

module frame_pulse_sync_tb;
  reg dst_clk = 0;
  reg src_clk = 0;
  reg reset = 1;
  reg async_level = 0;
  wire dst_pulse;
  reg src_pulse = 0;
  wire toggle_dst_pulse;
  integer pulse_count = 0;
  integer toggle_pulse_count = 0;

  always #20 dst_clk = ~dst_clk;
  always #7 src_clk = ~src_clk;

  FramePulseSync dut(
    .dst_clk(dst_clk), .reset(reset),
    .async_level(async_level), .dst_pulse(dst_pulse));

  FrameToggleSync toggle_dut(
    .src_clk(src_clk), .dst_clk(dst_clk), .reset(reset),
    .src_pulse(src_pulse), .dst_pulse(toggle_dst_pulse));

  always @(posedge dst_clk)
    if (!reset && dst_pulse)
      pulse_count = pulse_count + 1;
  always @(posedge dst_clk)
    if (!reset && toggle_dst_pulse)
      toggle_pulse_count = toggle_pulse_count + 1;

  initial begin
    repeat (3) @(posedge dst_clk);
    #1 reset = 0;
    repeat (3) @(posedge dst_clk);

    // Hold an asynchronous source pulse long enough to be captured.
    #7 async_level = 1;
    repeat (3) @(posedge dst_clk);
    #1 async_level = 0;
    repeat (5) @(posedge dst_clk);
    #1;

    if (pulse_count != 1)
      $fatal(1, "Expected one synchronized pulse, observed %0d", pulse_count);
    if (dst_pulse !== 1'b0)
      $fatal(1, "Destination pulse did not return low");

    // A source pulse shorter than one destination period must still arrive.
    @(negedge src_clk);
    src_pulse = 1;
    @(negedge src_clk);
    src_pulse = 0;
    repeat (6) @(posedge dst_clk);
    #1;
    if (toggle_pulse_count != 1)
      $fatal(1, "Expected one toggle-synchronized event, observed %0d", toggle_pulse_count);
    if (toggle_dst_pulse !== 1'b0)
      $fatal(1, "Toggle-synchronized destination pulse did not return low");

    $display("PASS: level and short-event CDC each produce one destination-clock pulse");
    $finish;
  end
endmodule
