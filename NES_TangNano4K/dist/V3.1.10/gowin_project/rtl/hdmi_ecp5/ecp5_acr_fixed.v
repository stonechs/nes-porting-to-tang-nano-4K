// SPDX-License-Identifier: MIT
// ACR for the fixed 25.2 MHz pixel clock and 48 kHz sample cadence.
// N=6144, CTS=25200: f_sample = f_pixel * N / (128 * CTS).
module hdmi_audio_clock_regeneration_packet #(
    parameter AUDIO_HZ = 48000
) (
    input wire clk_pixel, reset, sample_strobe,
    output reg clk_audio_counter_wrap,
    output wire [23:0] header,
    output wire [55:0] sub_0, sub_1, sub_2, sub_3
);
    localparam [19:0] N = 20'd6144;
    localparam [19:0] CTS = 20'd25200;
    reg [5:0] sample_count;
    assign header = 24'd1;
    assign sub_0 = {N[7:0], N[15:8], 4'd0, N[19:16],
                    CTS[7:0], CTS[15:8], 4'd0, CTS[19:16], 8'd0};
    assign sub_1 = sub_0;
    assign sub_2 = sub_0;
    assign sub_3 = sub_0;
    always @(posedge clk_pixel) begin
        if (reset) begin
            sample_count <= 0;
            clk_audio_counter_wrap <= 0;
        end else if (sample_strobe) begin
            if (sample_count == 6'd47) begin
                sample_count <= 0;
                clk_audio_counter_wrap <= ~clk_audio_counter_wrap;
            end else sample_count <= sample_count + 1'b1;
        end
    end
endmodule
