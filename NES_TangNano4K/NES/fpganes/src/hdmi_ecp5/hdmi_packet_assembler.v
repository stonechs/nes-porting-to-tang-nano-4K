// SPDX-License-Identifier: MIT
// Ported from hdl-util/hdmi packet_assembler.sv (Verilog-2001)

module hdmi_packet_assembler (
    input  wire        clk_pixel,
    input  wire        reset,
    input  wire        data_island_period,
    input  wire [8:0]  packet_bits,
    output wire [8:0]  packet_data,
    output reg  [4:0]  counter
);

    reg [7:0] parity_0;
    reg [7:0] parity_1;
    reg [7:0] parity_2;
    reg [7:0] parity_3;
    reg [7:0] parity_4;

    // packet_bits carries the selected header bit (bit 8), one bit from each
    // subpacket at counter*2 (bits 7:4), and the same at counter*2 + 1
    // (bits 3:0). The parity bytes are still local, so the packet_data bits
    // that come from parity are selected here instead of in the sidebar.
    wire       h_bit = packet_bits[8];
    wire [3:0] s_bit = packet_bits[7:4];
    wire [3:0] s_bit_n = packet_bits[3:0];

    // Shift out the low bits of the BCH registers during the check byte.
    // Feeding the outgoing bit back as data cancels the XOR feedback.
    wire header_ecc = counter >= 5'd24;
    wire sub_ecc = counter >= 5'd28;
    wire [3:0] lo = sub_ecc ? {parity_3[0], parity_2[0], parity_1[0], parity_0[0]} : s_bit;
    wire [3:0] hi = sub_ecc ? {parity_3[1], parity_2[1], parity_1[1], parity_0[1]} : s_bit_n;
    wire header_out = header_ecc ? parity_4[0] : h_bit;
    assign packet_data = {hi, lo, header_out};

    function [7:0] next_ecc;
        input [7:0] ecc;
        input       next_bch_bit;
        begin
            next_ecc = (ecc >> 1) ^ ((ecc[0] ^ next_bch_bit) ? 8'b10000011 : 8'd0);
        end
    endfunction

    always @(posedge clk_pixel) begin
        if (reset)
            counter <= 5'd0;
        else if (data_island_period) begin
            counter[2:0] <= counter[2:0] + 3'd1;
            if (&counter[2:0])
                counter[4:3] <= counter[4:3] + 2'd1;
        end
    end

    always @(posedge clk_pixel) begin
        if (reset || !data_island_period) begin
            parity_0 <= 8'd0;
            parity_1 <= 8'd0;
            parity_2 <= 8'd0;
            parity_3 <= 8'd0;
            parity_4 <= 8'd0;
        end else begin
            // The final check bits shift out at count 31, leaving all
            // registers zero for a back-to-back packet without a reset mux.
            parity_0 <= next_ecc(next_ecc(parity_0, lo[0]), hi[0]);
            parity_1 <= next_ecc(next_ecc(parity_1, lo[1]), hi[1]);
            parity_2 <= next_ecc(next_ecc(parity_2, lo[2]), hi[2]);
            parity_3 <= next_ecc(next_ecc(parity_3, lo[3]), hi[3]);
            parity_4 <= next_ecc(parity_4, header_out);
        end
    end
endmodule
