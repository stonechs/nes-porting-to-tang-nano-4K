// SPDX-License-Identifier: MIT
// Ported from hdl-util/hdmi packet_picker.sv (Verilog-2001)

module hdmi_packet_picker #(
    parameter [6:0] VIDEO_ID_CODE = 7'd1,
    parameter IT_CONTENT = 1'b1,
    parameter AUDIO_BIT_WIDTH = 16,
    parameter COMPACT_AUDIO = 0
) (
    input  wire        clk_pixel,
    input  wire        sample_strobe,
    input  wire        reset,
    input  wire        video_field_end,
    input  wire        packet_enable,
    input  wire [4:0]  packet_pixel_counter,
    input  wire [AUDIO_BIT_WIDTH-1:0] audio_sample_word_0,
    input  wire [AUDIO_BIT_WIDTH-1:0] audio_sample_word_1,
    // The packet assembler consumes one header bit and two bits from each
    // subpacket per pixel. Selecting those bits here instead of muxing the
    // whole 248-bit packet pays the packet-type mux only nine times.
    output wire [8:0]  packet_bits
);

    reg [7:0] packet_type;

    wire clk_audio_counter_wrap;

    wire [23:0] header_acr;
    wire [55:0] sub_acr_0, sub_acr_1, sub_acr_2, sub_acr_3;

    wire [23:0] header_asp;
    wire [55:0] sub_asp_0, sub_asp_1, sub_asp_2, sub_asp_3;

    wire [23:0] header_avi;
    wire [55:0] sub_avi_0, sub_avi_1, sub_avi_2, sub_avi_3;

    wire [23:0] header_spd;
    wire [55:0] sub_spd_0, sub_spd_1, sub_spd_2, sub_spd_3;

    wire [23:0] header_aif;
    wire [55:0] sub_aif_0, sub_aif_1, sub_aif_2, sub_aif_3;

    reg [1:0] samples_remaining;
    wire [23:0] pcm_left = {audio_sample_word_0, 8'd0};
    wire [23:0] pcm_right = {audio_sample_word_1, 8'd0};
    // Compute PCM parity once at capture instead of reducing each stored word.
    wire [49:0] pcm_pair = {^pcm_right, ^pcm_left, pcm_right, pcm_left};
    wire [49:0] selected [0:3];
    wire [23:0] asp_00, asp_01, asp_10, asp_11, asp_20, asp_21, asp_30, asp_31;
    assign {asp_01, asp_00} = selected[0][47:0];
    assign {asp_11, asp_10} = selected[1][47:0];
    assign {asp_21, asp_20} = selected[2][47:0];
    assign {asp_31, asp_30} = selected[3][47:0];

    reg sample_buffer_used;
    reg sample_buffer_ready;

    reg [7:0] frame_counter;
    reg last_clk_audio_counter_wrap;

    reg audio_info_frame_sent;
    reg avi_info_frame_sent;
    reg spd_info_frame_sent;

    // IEC 60958 word-length field, LSB first. 16-bit audio -> 4'b0010.
    localparam [2:0] WL_SUB =
        (AUDIO_BIT_WIDTH < 20) ? (20 - AUDIO_BIT_WIDTH) :
        (AUDIO_BIT_WIDTH == 20) ? 5 :
        (AUDIO_BIT_WIDTH < 24) ? (24 - AUDIO_BIT_WIDTH) : 5;
    localparam [0:0] WL_LIMIT = (AUDIO_BIT_WIDTH <= 20) ? 1'b0 : 1'b1;
    localparam [3:0] WORD_LENGTH = {WL_SUB[0], WL_SUB[1], WL_SUB[2], WL_LIMIT};

    hdmi_audio_clock_regeneration_packet acr (
        .clk_pixel(clk_pixel),
        .reset(reset),
        .sample_strobe(sample_strobe),
        .clk_audio_counter_wrap(clk_audio_counter_wrap),
        .header(header_acr),
        .sub_0(sub_acr_0), .sub_1(sub_acr_1), .sub_2(sub_acr_2), .sub_3(sub_acr_3)
    );

    hdmi_audio_sample_packet #(
        .SAMPLING_FREQUENCY(4'b0010),
        .WORD_LENGTH(WORD_LENGTH)
    ) asp (
        .frame_counter(frame_counter),
        .pcm_parity({selected[3][49:48], selected[2][49:48],
                     selected[1][49:48], selected[0][49:48]}),
        .header(header_asp),
        .sub_0(sub_asp_0), .sub_1(sub_asp_1), .sub_2(sub_asp_2), .sub_3(sub_asp_3),
        .audio_sample_word_00(asp_00), .audio_sample_word_01(asp_01),
        .audio_sample_word_10(asp_10), .audio_sample_word_11(asp_11),
        .audio_sample_word_20(asp_20), .audio_sample_word_21(asp_21),
        .audio_sample_word_30(asp_30), .audio_sample_word_31(asp_31),
        // An ASP is selected only when the entire group of four is ready.
        .audio_sample_word_present(4'b1111)
    );

    hdmi_auxiliary_video_information_info_frame #(
        .VIDEO_ID_CODE(VIDEO_ID_CODE),
        .IT_CONTENT(IT_CONTENT)
    ) avi (
        .header(header_avi),
        .sub_0(sub_avi_0), .sub_1(sub_avi_1), .sub_2(sub_avi_2), .sub_3(sub_avi_3)
    );

    hdmi_source_product_description_info_frame spd (
        .header(header_spd),
        .sub_0(sub_spd_0), .sub_1(sub_spd_1), .sub_2(sub_spd_2), .sub_3(sub_spd_3)
    );

    hdmi_audio_info_frame aif (
        .header(header_aif),
        .sub_0(sub_aif_0), .sub_1(sub_aif_1), .sub_2(sub_aif_2), .sub_3(sub_aif_3)
    );

    // Packet-type is chosen once per 32-pixel packet. The assembler reads one
    // header bit and two bits from each subpacket on every pixel, so select
    // those bits before the packet-type mux. This turns a 248-bit 5-way mux
    // into nine 5-way muxes plus a small bit index.
    wire [4:0] hdr_idx = (packet_pixel_counter < 5'd24) ? packet_pixel_counter : 5'd0;
    wire [5:0] sub_idx = (packet_pixel_counter < 5'd28) ? {packet_pixel_counter, 1'b0} : 6'd0;

    reg       h_bit;
    reg [1:0] s0_bits, s1_bits, s2_bits, s3_bits;

    always @(*) begin
        h_bit   = 1'b0;
        s0_bits = 2'b00;
        s1_bits = 2'b00;
        s2_bits = 2'b00;
        s3_bits = 2'b00;
        case (packet_type)
            8'd1: begin
                h_bit   = header_acr[hdr_idx];
                s0_bits = sub_acr_0[sub_idx +: 2];
                s1_bits = sub_acr_1[sub_idx +: 2];
                s2_bits = sub_acr_2[sub_idx +: 2];
                s3_bits = sub_acr_3[sub_idx +: 2];
            end
            8'd2: begin
                h_bit   = header_asp[hdr_idx];
                s0_bits = sub_asp_0[sub_idx +: 2];
                s1_bits = sub_asp_1[sub_idx +: 2];
                s2_bits = sub_asp_2[sub_idx +: 2];
                s3_bits = sub_asp_3[sub_idx +: 2];
            end
            8'h82: begin
                h_bit   = header_avi[hdr_idx];
                s0_bits = sub_avi_0[sub_idx +: 2];
                s1_bits = sub_avi_1[sub_idx +: 2];
                s2_bits = sub_avi_2[sub_idx +: 2];
                s3_bits = sub_avi_3[sub_idx +: 2];
            end
            8'h83: begin
                h_bit   = header_spd[hdr_idx];
                s0_bits = sub_spd_0[sub_idx +: 2];
                s1_bits = sub_spd_1[sub_idx +: 2];
                s2_bits = sub_spd_2[sub_idx +: 2];
                s3_bits = sub_spd_3[sub_idx +: 2];
            end
            8'h84: begin
                h_bit   = header_aif[hdr_idx];
                s0_bits = sub_aif_0[sub_idx +: 2];
                s1_bits = sub_aif_1[sub_idx +: 2];
                s2_bits = sub_aif_2[sub_idx +: 2];
                s3_bits = sub_aif_3[sub_idx +: 2];
            end
            default: begin end
        endcase
    end

    assign packet_bits = {h_bit,
                          s3_bits[0], s2_bits[0], s1_bits[0], s0_bits[0],
                          s3_bits[1], s2_bits[1], s1_bits[1], s0_bits[1]};

    genvar i;
    generate
        if (COMPACT_AUDIO) begin : compact
            // At 800 pixels/line the largest slot gap is 704 clocks. Even
            // with ACR first, a complete packet drains in <= 768 clocks.
            // Sample 0 of the next group may arrive at +525, so park it.
            // Sample 1 arrives at +1050, when all four slots are safe.
            reg [49:0] first_sample;
            reg [49:0] words [0:3];
            always @(posedge clk_pixel) begin
                if (!reset && sample_strobe) begin
                    case (samples_remaining)
                        2'd0: first_sample <= pcm_pair;
                        2'd1: begin
                            words[0] <= first_sample;
                            words[1] <= pcm_pair;
                        end
                        2'd2: words[2] <= pcm_pair;
                        2'd3: words[3] <= pcm_pair;
                    endcase
                end
            end
            for (i = 0; i < 4; i = i + 1)
                assign selected[i] = words[i];
        end else begin : double_buffer
            reg [49:0] bank_a [0:3], bank_b [0:3];
            reg write_bank, read_bank;
            always @(posedge clk_pixel) begin
                if (reset)
                    write_bank <= 0;
                else if (sample_strobe) begin
                    if (write_bank)
                        bank_b[samples_remaining] <= pcm_pair;
                    else
                        bank_a[samples_remaining] <= pcm_pair;
                    if (samples_remaining == 2'd3)
                        write_bank <= ~write_bank;
                end
                if (packet_enable && sample_buffer_ready)
                    read_bank <= ~write_bank;
            end
            for (i = 0; i < 4; i = i + 1)
                assign selected[i] = read_bank ? bank_b[i] : bank_a[i];
        end
    endgenerate

    always @(posedge clk_pixel) begin
        if (reset) begin
            samples_remaining <= 2'd0;
            sample_buffer_ready <= 1'b0;
        end else begin
            if (sample_buffer_used)
                sample_buffer_ready <= 1'b0;
            if (sample_strobe) begin
                samples_remaining <= samples_remaining + 2'd1;
                if (samples_remaining == 2'd3)
                    sample_buffer_ready <= 1'b1;
            end
        end
    end

    always @(posedge clk_pixel) begin
        if (reset)
            frame_counter <= 8'd0;
        else if (packet_pixel_counter == 5'd31 && packet_type == 8'd2) begin
            // Each packet carries four frames. Wrap before the next block.
            if (frame_counter == 8'd188)
                frame_counter <= 8'd0;
            else
                frame_counter <= frame_counter + 8'd4;
        end
    end

    always @(posedge clk_pixel) begin
        if (sample_buffer_used)
            sample_buffer_used <= 1'b0;

        if (reset || video_field_end) begin
            if (reset) begin
                sample_buffer_used <= 1'b0;
                last_clk_audio_counter_wrap <= 1'b0;
            end
            audio_info_frame_sent <= 1'b0;
            avi_info_frame_sent <= 1'b0;
            spd_info_frame_sent <= 1'b0;
            packet_type <= 8'd0;
        end else if (packet_enable) begin
            if (last_clk_audio_counter_wrap ^ clk_audio_counter_wrap) begin
                packet_type <= 8'd1;
                last_clk_audio_counter_wrap <= clk_audio_counter_wrap;
            end else if (sample_buffer_ready) begin
                packet_type <= 8'd2;
                sample_buffer_used <= 1'b1;
            end else if (!audio_info_frame_sent) begin
                packet_type <= 8'h84;
                audio_info_frame_sent <= 1'b1;
            end else if (!avi_info_frame_sent) begin
                packet_type <= 8'h82;
                avi_info_frame_sent <= 1'b1;
            end else if (!spd_info_frame_sent) begin
                packet_type <= 8'h83;
                spd_info_frame_sent <= 1'b1;
            end else
                packet_type <= 8'd0;
        end
    end

endmodule
