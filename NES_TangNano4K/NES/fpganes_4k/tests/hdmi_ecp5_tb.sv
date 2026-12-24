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
  // Mix adjacent words so each level can follow every running disparity.
  wire [31:0] mix1 = pattern ^ (pattern << 13);
  wire [31:0] mix2 = mix1 ^ (mix1 >> 17);
  always @(posedge pixel_clk) pattern <= mix2 ^ (mix2 << 5);
  // Independent data also exercises unequal left/right parity.
  wire [15:0] right_pcm = pattern[31:16];
  wire [2:0] tmds;
  wire tmds_clock;
  `ifdef HDMI_GENERIC
  localparam COMPACT = 0;
  wire [23:0] rgb = pattern[23:0];
  `else
  localparam COMPACT = 1;
  // Exercise all 16 palette levels and FF, including mixed-lane bars.
  wire [23:0] rgb = {pattern[16] ? 8'hff : {pattern[15:12],4'd0},
                     pattern[11] ? 8'hff : {pattern[10:7],4'd0},
                     pattern[6]  ? 8'hff : {pattern[5:2],4'd0}};
  `endif
  localparam CW = COMPACT ? 10 : 12;
  wire [CW-1:0] raw_x, raw_y;
  assign cx = 12'(raw_x);
  assign cy = 12'(raw_y);
  hdmi #(.VIDEO_ID_CODE(1),.DVI_OUTPUT(0),.COMPACT_AUDIO(COMPACT),
         .RGB444_BARS(COMPACT),.COUNTER_WIDTH(CW)) dut(
    .clk_pixel(pixel_clk),.clk_pixel_x5(pixel_clk),.reset(reset),
    .sample_strobe(strobe),.rgb(rgb),
    .audio_sample_word_0(pcm),.audio_sample_word_1(right_pcm),
    .frame_height_i({CW{1'b0}}),.cx(raw_x),.cy(raw_y),.tmds(tmds),.tmds_clock(tmds_clock),
    .frame_width(),.frame_height(),.screen_width(),.screen_height(),.tmds_p(),.tmds_n());
  `ifdef HDMI_COMPARE_BASELINE
  reg [7:0] blue_r;
  always @(posedge pixel_clk) blue_r <= dut.video_data[7:0];
  reg [16:0] covered [0:8];
  integer level, disparity;
  initial for (int j=0; j<9; j++) covered[j]=0;
  reference_hdmi golden(
    .clk_pixel(pixel_clk),.clk_pixel_x5(pixel_clk),.reset(reset),
    .sample_strobe(strobe),.rgb(rgb),
    .audio_sample_word_0(pcm),.audio_sample_word_1(right_pcm),
    .frame_height_i(12'd0),.cx(),.cy(),.tmds(),.tmds_clock(),
    .frame_width(),.frame_height(),.screen_width(),.screen_height(),.tmds_p(),.tmds_n());
  always @(negedge pixel_clk) if (!reset) begin
    if (dut.data_island_period !== golden.data_island_period)
      $fatal(1,"data island period mismatch");
    if ({dut.u_tmds_b.acc_h,dut.u_tmds_g.acc_h,dut.u_tmds_r.acc_h} !==
        {golden.u_tmds_b.acc_h,golden.u_tmds_g.acc_h,golden.u_tmds_r.acc_h})
      $fatal(1,"running disparity mismatch");
    if (COMPACT && golden.u_tmds_b.mode_r == 1) begin
        // The word in stage one is about to consume this accumulator.
        disparity = 4 + $signed(golden.u_tmds_b.acc_h);
        level = (blue_r == 8'hff) ? 16 : int'(blue_r[7:4]);
        if (disparity < 0 || disparity > 8) $fatal(1,"disparity out of range");
        covered[disparity][level] = 1'b1;
    end
    if ({dut.tmds_internal_0,dut.tmds_internal_1,dut.tmds_internal_2} !==
        {golden.tmds_internal_0,golden.tmds_internal_1,golden.tmds_internal_2})
      $fatal(1,"V3.1.20 TMDS mismatch at (%0d,%0d)", cx, cy);
    if (dut.data_island_period && dut.packet_data !== golden.packet_data)
      $fatal(1,"V3.1.20 packet mismatch at (%0d,%0d)", cx, cy);
  end
  `endif
  // The original VgaDriver starts h=0 at HDMI x=736. Model its two
  // free-running counters, signed frame anchor and one-cycle RGB stage
  // independently of the compact decoder, starting at the first active dot.
  wire [11:0] decoded_rgb;
  wire line_start, read_active, last_visible, frame_release;
  NES4KVideoTiming timing_480p(.clk_pixel(pixel_clk), .x(cx[9:0]), .y(cy[9:0]),
    .pixel(pattern[14:0]), .rgb(decoded_rgb), .line_start(line_start),
    .read_active(read_active), .last_visible(last_visible), .frame_release(frame_release));
  reg [9:0] h=64, v=0;
  reg [11:0] old_rgb=0;
  reg rgb_valid=0;
  wire [9:0] old_next_x = ((h==799) ? 10'd0 : h+10'd1) - 10'd64;
  wire signed [10:0] old_x = cx<640 ? $signed(cx[10:0]) : $signed(cx[10:0])-11'sd800;
  wire [9:0] line_y = cx<640 ? cy[9:0] : (cy==524 ? 10'd0 : cy[9:0]+10'd1);
  wire signed [9:0] old_y = line_y<480 ? line_y : line_y-10'd525;
  always @(posedge pixel_clk) if (!reset) begin
    if (line_start !== (h==63) || read_active !== (old_next_x<640) ||
        last_visible !== (old_x==639 && old_y==479) ||
        frame_release !== (old_x==-65 && old_y==-4) ||
        (rgb_valid && decoded_rgb!==old_rgb))
      $fatal(1,"4K video timing mismatch at x=%0d y=%0d h=%0d v=%0d",cx,cy,h,v);
    rgb_valid <= 1;
    if (old_x==-65 && old_y==0) begin
      h <= 0;
      v <= 0;
    end else begin
      h <= (h==799) ? 10'd0 : h+10'd1;
      if (h==799) v <= (v==524) ? 10'd0 : v+10'd1;
      old_rgb <= (h>=64 && h<704 && v<480) ?
                 {pattern[4:1],pattern[9:6],pattern[14:11]} : 12'd0;
    end
  end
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
        if (COMPACT) begin
          for (int j=0; j<9; j++)
            if (covered[j] != 17'h1ffff)
              $fatal(1,"missing input coverage at acc=%0d, mask=%h",j-4,covered[j]);
          $display("PASS: all 17 lane values x 9 running disparities");
        end
        $display("PASS: V3.1.20 packet and three-lane TMDS comparison, %0d pixels, %0d ASPs",ticks,checked_packets);
        `endif
        $display("PASS: %0d HDMI pixels against VGA look-ahead, frame events and registered RGB",ticks);
        $display("PASS: 640x480 raster, HDMI audio/ACR/AVI packets, 48 kHz cadence and PCM mailbox");
        $finish;
      end
    end
  end
  // Check the actual PCM words selected for each audio packet.
  reg [31:0] collected[0:3], completed[0:3];
  integer sample_index=0, checked_packets=0;
  always @(posedge pixel_clk) begin
    if (reset) begin
      sample_index <= 0;
      checked_packets <= 0;
    end else begin
      if (strobe) begin
        collected[sample_index] <= {right_pcm, pcm};
        if (sample_index==3) begin
          completed[0] <= collected[0];
          completed[1] <= collected[1];
          completed[2] <= collected[2];
          completed[3] <= {right_pcm, pcm};
          sample_index <= 0;
        end else sample_index <= sample_index+1;
      end
      if (dut.hdmi_aux.u_packet_picker.packet_enable) begin
        #1;
        if (dut.hdmi_aux.u_packet_picker.packet_type==8'd2) begin
          if (dut.hdmi_aux.u_packet_picker.asp_00 !== {completed[0][15:0],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_10 !== {completed[1][15:0],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_20 !== {completed[2][15:0],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_30 !== {completed[3][15:0],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_01 !== {completed[0][31:16],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_11 !== {completed[1][31:16],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_21 !== {completed[2][31:16],8'd0} ||
              dut.hdmi_aux.u_packet_picker.asp_31 !== {completed[3][31:16],8'd0})
            $fatal(1,"HDMI PCM packet contents");
          checked_packets <= checked_packets+1;
        end
      end
      if (ticks==839999 && checked_packets<100) $fatal(1,"too few PCM packets");
    end
  end
  initial begin repeat(8) @(negedge pixel_clk); reset=0; end
endmodule
