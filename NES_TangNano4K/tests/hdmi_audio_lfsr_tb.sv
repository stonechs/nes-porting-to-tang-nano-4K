`timescale 1ns/1ps
module hdmi_audio_lfsr_tb;
  reg pixel_clk=0, nes_clk=0, reset=1;
  always #5 pixel_clk=~pixel_clk;
  always #23.52 nes_clk=~nes_clk;
  reg [15:0] sample=16'h1234;
  always @(posedge nes_clk) sample <= sample + 16'd17;
  wire strobe;
  wire [15:0] pcm;
  NES4KHdmiAudio dut(.pixel_clk(pixel_clk), .nes_clk(nes_clk), .reset(reset),
    .nes_sample(sample), .sample_strobe(strobe), .pcm(pcm));

  // Independent binary reference with the original request and CDC behavior.
  reg [9:0] phase;
  reg req, ack, seen;
  reg [1:0] req_sync, ack_sync;
  reg [15:0] mailbox, reference_pcm;
  integer strobes=0;
  always @(posedge nes_clk) begin
    if (reset) begin req_sync<=0; ack<=0; mailbox<=0; end
    else begin
      req_sync<={req_sync[0],req};
      if (req_sync[1]!=ack) begin mailbox<=sample; ack<=req_sync[1]; end
    end
  end
  always @(posedge pixel_clk) begin
    if (reset) begin
      phase<=0; req<=0; ack_sync<=0; seen<=0; reference_pcm<=0;
    end else begin
      phase<=phase==524 ? 0 : phase+1'b1;
      if (phase==0) req<=~req;
      ack_sync<={ack_sync[0],ack};
      if (ack_sync[1]!=seen) begin reference_pcm<=mailbox; seen<=ack_sync[1]; end
    end
  end
  always @(negedge pixel_clk) if (!reset) begin
    if (strobe !== (phase==524)) $fatal(1,"strobe mismatch at phase %d",phase);
    if (dut.request_toggle !== req || pcm !== reference_pcm)
      $fatal(1,"request or PCM mismatch");
    if (strobe) strobes=strobes+1;
  end
  initial begin
    repeat (4) @(negedge pixel_clk);
    #1 reset=0;
    repeat (525*20+137) @(negedge pixel_clk);
    #1 reset=1;
    repeat (5) @(negedge pixel_clk);
    #1 reset=0;
    repeat (525*10+20) @(negedge pixel_clk);
    #2;
    if (strobes!=30) $fatal(1,"strobe count %d",strobes);
    $display("PASS HDMI audio LFSR: 30 periods, reset, CDC and PCM");
    $finish;
  end
endmodule
