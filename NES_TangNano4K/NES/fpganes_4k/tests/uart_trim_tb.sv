`timescale 1ns/1ps
module uart_trim_tb;
  reg clk=0, reset=1;
  always #5 clk=~clk;
  wire tx_off;
  NES #(.ENABLE_UART(0),.ENABLE_DMC(0)) trimmed(
    .clk(clk),.reset(reset),.ce(1'b1),.rxs(1'b0),.txs(tx_off),
    .mapper_flags(32'd0),.joypad_data(2'd0),.audio_channels(5'd0),
    .hyperram_ack(1'b0),.hyperram_word(32'd0),.hyperram_word_mask(4'd0),
    .memory_din_cpu(8'd0),.memory_din_ppu(8'd0),.ppu_frame_start(1'b0));
  NES #(.ENABLE_UART(1),.ENABLE_DMC(0)) enabled(
    .clk(clk),.reset(reset),.ce(1'b1),.rxs(1'b1),
    .mapper_flags(32'd0),.joypad_data(2'd0),.audio_channels(5'd0),
    .hyperram_ack(1'b0),.hyperram_word(32'd0),.hyperram_word_mask(4'd0),
    .memory_din_cpu(8'd0),.memory_din_ppu(8'd0),.ppu_frame_start(1'b0));
  initial begin
    #1;
    force trimmed.addr=16'h4020;
    force enabled.addr=16'h4020;
    #1;
    if (tx_off !== 1'b1 || trimmed.sarcs !== 1'b0 || enabled.sarcs !== 1'b1)
      $fatal(1,"UART decode or idle mismatch");
    force trimmed.addr=16'h4022;
    force enabled.addr=16'h4022;
    #1;
    if (trimmed.txen !== 1'b0 || enabled.sarcs !== 1'b1)
      $fatal(1,"UART write decode mismatch");
    release trimmed.addr;
    release enabled.addr;
    $display("UART trim decode/idle PASS");
    $finish;
  end
endmodule
