`timescale 1ns/1ps
module ppu_sprite0_reanchor_tb;
  reg clk=0, reset=1, frame_start=0, ce=1;
  always #5 clk=~clk;
  wire hit;
  PPU dut(.clk(clk),.ce(ce),.reset(reset),.frame_start(frame_start),
    .din(8'h00),.ain(3'd0),.read(1'b0),.write(1'b0),
    .vram_din(8'h00),.sprite0_hit(hit));
  task automatic tick;
    @(posedge clk); #1;
  endtask
  initial begin
    tick();
    @(negedge clk); reset=0;
    // Exercise the real hit latch with a visible opaque overlap.
    force dut.is_rendering=1'b1;
    force dut.cycle=9'd10;
    force dut.is_pre_render_line=1'b0;
    force dut.obj0_on_line=1'b1;
    force dut.is_obj0_pixel=1'b1;
    force dut.show_obj_on_pixel=1'b1;
    force dut.bg_pixel=4'd1;
    force dut.exiting_vblank=1'b0;
    tick();
    if (!hit) $fatal(1,"Sprite 0 overlap did not latch");
    @(negedge clk);
    force dut.is_rendering=1'b0;
    tick();
    if (!hit) $fatal(1,"Hit must remain set until frame boundary");
    @(negedge clk); frame_start=1;
    tick();
    if (hit) $fatal(1,"Frame re-anchor failed to clear hit");
    @(negedge clk); frame_start=0;
    force dut.is_rendering=1'b1;
    tick();
    if (!hit) $fatal(1,"Hit did not latch in next frame");
    @(negedge clk);
    force dut.is_rendering=1'b0;
    force dut.exiting_vblank=1'b1;
    tick();
    if (hit) $fatal(1,"Native vblank exit failed to clear hit");
    $display("PASS: Sprite 0 hit clears on frame re-anchor and native vblank exit");
    $finish;
  end
endmodule
