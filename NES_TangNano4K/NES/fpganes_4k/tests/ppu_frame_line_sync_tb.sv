`timescale 1ns/1ps
module ppu_frame_line_sync_tb;
  reg clk = 0;
  reg reset = 1;
  reg frame_pulse = 0;
  reg line_end = 0;
  wire reanchor;

  always #5 clk = ~clk;

  PpuFrameLineSync dut(
    .clk(clk), .reset(reset), .frame_pulse(frame_pulse),
    .line_end(line_end), .reanchor(reanchor));

  initial begin
    repeat (2) @(posedge clk);
    #1 reset = 0;

    // A mid-line frame pulse waits for the next complete line boundary.
    @(negedge clk);
    frame_pulse = 1;
    @(posedge clk);
    #1 frame_pulse = 0;
    if (reanchor) $fatal(1, "re-anchored before a line boundary");
    @(negedge clk);
    line_end = 1;
    #1;
    if (!reanchor) $fatal(1, "pending frame pulse missed line boundary");
    @(posedge clk);
    #1 line_end = 0;
    if (reanchor) $fatal(1, "re-anchor repeated after pending pulse was consumed");

    // A pulse coincident with line end is applied without an extra line delay.
    @(negedge clk);
    frame_pulse = 1;
    line_end = 1;
    #1;
    if (!reanchor) $fatal(1, "coincident frame pulse and line end were missed");
    @(posedge clk);
    #1 frame_pulse = 0;
    line_end = 0;
    #1;
    if (reanchor) $fatal(1, "coincident pulse was not consumed");

    // Reset cancels a pending re-anchor.
    @(negedge clk);
    frame_pulse = 1;
    @(posedge clk);
    #1 frame_pulse = 0;
    @(negedge clk);
    reset = 1;
    @(posedge clk);
    #1 reset = 0;
    line_end = 1;
    #1;
    if (reanchor) $fatal(1, "reset did not clear pending frame pulse");

    $display("PASS: PPU frame pulse re-anchors vertical scan at the next whole line");
    $finish;
  end
endmodule
