`timescale 1ns/1ps
module OSER10(input D0,D1,D2,D3,D4,D5,D6,D7,D8,D9,PCLK,FCLK,RESET, output Q);
  assign Q = D0;
endmodule
module hdmi_ecp5_tb;
  reg pixel_clk=0, nes_clk=0, reset=1;
  always #5 pixel_clk=~pixel_clk;
  always #23.52 nes_clk=~nes_clk;
  reg [15:0] nes_sample=16'h1234;
  always @(posedge nes_clk) nes_sample <= nes_sample + 16'd17;
  wire strobe;
  wire [15:0] pcm;
  NES4KHdmiAudio audio(.nes_clk(nes_clk),.pixel_clk(pixel_clk),.reset(reset),
      .nes_sample(nes_sample),.sample_strobe(strobe),.pcm(pcm));
  wire [11:0] cx,cy;
  reg [31:0] pattern = 32'h9163cafe;
  always @(posedge pixel_clk)
    pattern <= {pattern[30:0], pattern[31]^pattern[21]^pattern[1]^pattern[0]};
  wire [15:0] right_pcm = pcm ^ 16'ha3c5;
  wire [2:0] tmds;
  wire tmds_clock;
  hdmi #(.VIDEO_ID_CODE(1),.DVI_OUTPUT(0),.COMPACT_AUDIO(1)) dut(
    .clk_pixel(pixel_clk),.clk_pixel_x5(pixel_clk),.reset(reset),
    .sample_strobe(strobe),.rgb(pattern[23:0]),
    .audio_sample_word_0(pcm),.audio_sample_word_1(right_pcm),
    .frame_height_i(12'd0),.cx(cx),.cy(cy),.tmds(tmds),.tmds_clock(tmds_clock),
    .frame_width(),.frame_height(),.screen_width(),.screen_height(),.tmds_p(),.tmds_n());
  `ifdef HDMI_COMPARE_BASELINE
  reference_hdmi golden(
    .clk_pixel(pixel_clk),.clk_pixel_x5(pixel_clk),.reset(reset),
    .sample_strobe(strobe),.rgb(pattern[23:0]),
    .audio_sample_word_0(pcm),.audio_sample_word_1(right_pcm),
    .frame_height_i(12'd0),.cx(),.cy(),.tmds(),.tmds_clock(),
    .frame_width(),.frame_height(),.screen_width(),.screen_height(),.tmds_p(),.tmds_n());
  always @(negedge pixel_clk) if (!reset) begin
    if ({dut.tmds_internal_0,dut.tmds_internal_1,dut.tmds_internal_2} !==
        {golden.tmds_internal_0,golden.tmds_internal_1,golden.tmds_internal_2})
      $fatal(1,"V3.1.20 TMDS mismatch at (%0d,%0d)", cx, cy);
    if (dut.data_island_period && dut.packet_data !== golden.packet_data)
      $fatal(1,"V3.1.20 packet mismatch at (%0d,%0d)", cx, cy);
  end
  `endif
  integer ticks=0, last_strobe=-1, samples=0;
  reg saw_audio=0, saw_acr=0, saw_avi=0, saw_mailbox=0;
  reg [11:0] prev_x,prev_y;
  reg previous_valid=0;
  always @(posedge pixel_clk) begin
    if (reset) previous_valid=0;
    else begin
      ticks=ticks+1;
      if (previous_valid) begin
        if (cx !== (prev_x==799 ? 12'd0 : prev_x+12'd1))
          $fatal(1,"horizontal counter");
        if (cy !== (prev_x==799 ? (prev_y==524 ? 12'd0 : prev_y+12'd1) : prev_y))
          $fatal(1,"vertical counter");
      end
      previous_valid=1; prev_x=cx; prev_y=cy;
      if (dut.hsync !== !((cx>=656)&&(cx<752))) $fatal(1,"hsync");
      if (dut.vsync !== !((cy==489 && cx>=656) || cy==490 || (cy==491 && cx<656)))
        $fatal(1,"vsync");
      if (strobe) begin
        if (last_strobe>=0 && ticks-last_strobe!=525) $fatal(1,"sample cadence");
        last_strobe=ticks; samples=samples+1;
      end
      if (audio.acknowledge_seen && pcm!=0) saw_mailbox=1;
      if (dut.hdmi_aux.u_packet_picker.packet_type==8'd2) saw_audio=1;
      if (dut.hdmi_aux.u_packet_picker.packet_type==8'd1) saw_acr=1;
      if (dut.hdmi_aux.u_packet_picker.packet_type==8'h82) saw_avi=1;
      if (ticks==840000) begin
        if (!saw_audio || !saw_acr || !saw_avi || !saw_mailbox || samples<1599)
          $fatal(1,"missing packets/mailbox: audio=%d acr=%d avi=%d mailbox=%d samples=%d",
             saw_audio,saw_acr,saw_avi,saw_mailbox,samples);
        `ifdef HDMI_COMPARE_BASELINE
        $display("PASS: V3.1.20 packet and three-lane TMDS comparison, %0d pixels, %0d ASPs",ticks,checked_packets);
        `endif
        $display("PASS: 640x480 raster, HDMI audio/ACR/AVI packets, 48 kHz cadence and PCM mailbox");
        $finish;
      end
    end
  end
  // Check the actual PCM words selected for each audio packet.
  reg [15:0] collected[0:3], completed[0:3];
  integer sample_index=0, checked_packets=0;
  always @(posedge pixel_clk) begin
    if (reset) begin
      sample_index <= 0;
      checked_packets <= 0;
    end else begin
      if (strobe) begin
        collected[sample_index] <= pcm;
        if (sample_index==3) begin
          completed[0] <= collected[0];
          completed[1] <= collected[1];
          completed[2] <= collected[2];
          completed[3] <= pcm;
          sample_index <= 0;
        end else sample_index <= sample_index+1;
      end
      if (dut.hdmi_aux.u_packet_picker.packet_enable) begin
        #1;
        if (dut.hdmi_aux.u_packet_picker.packet_type==8'd2) begin
          if (dut.hdmi_aux.u_packet_picker.asp_00 !== {completed[0],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_10 !== {completed[1],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_20 !== {completed[2],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_30 !== {completed[3],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_01 !== {completed[0]^16'ha3c5,8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_11 !== {completed[1]^16'ha3c5,8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_21 !== {completed[2]^16'ha3c5,8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_31 !== {completed[3]^16'ha3c5,8'd0})
            $fatal(1,"HDMI PCM packet contents");
          checked_packets <= checked_packets+1;
        end
      end
      if (ticks==839999 && checked_packets<100) $fatal(1,"too few PCM packets");
    end
  end
  initial begin repeat(8) @(negedge pixel_clk); reset=0; end
endmodule
