// Byte-wide mode 0 SPI, one clock domain for the boot and service programs.
`timescale 1ns/1ps
`default_nettype none
module NES4KSpiShift(
    input wire clk, reset, start, miso,
    input wire [7:0] tx,
    output reg [7:0] rx,
    output reg sck, active,
    output wire mosi
);
    reg [2:0] last;
    reg sample;
    assign mosi = rx[7];
    always @(posedge clk) begin
        if (reset) begin
            sck <= 0;
            active <= 0;
            rx <= 0;
        end else if (active) begin
            sck <= !sck;
            if (!sck) sample <= miso;
            else begin
                rx <= {rx[6:0], sample};
                last <= last - 1'b1;
                if (last == 0) active <= 0;
            end
        end else if (start) begin
            last <= 7;
            rx <= tx;
            active <= 1;
        end
    end
endmodule
`default_nettype wire
