// SPI mode 0. Start with CS low. The owner can pause indefinitely between words.
// SCK and MOSI are registered in the caller's domain. No generated fabric clock.
`timescale 1ns/1ps
`default_nettype none
module NES4KSpiShift(
    input wire clk, reset, start, byte_only, miso,
    input wire [31:0] tx,
    output reg [31:0] rx,
    output reg sck, done, active,
    output wire mosi
);
    reg [4:0] last;
    reg sample;
    assign mosi = rx[31];
    always @(posedge clk) begin
        done <= 0;
        if (reset) begin
            sck <= 0;
            active <= 0;
            rx <= 0;
        end else if (active) begin
            sck <= !sck;
            if (!sck) sample <= miso;
            else begin
                rx <= {rx[30:0], sample};
                last <= last - 1'b1;
                if (last == 0) begin
                    active <= 0;
                    done <= 1;
                end
            end
        end else if (start) begin
            last <= byte_only ? 5'd7 : 5'd31;
            rx <= tx;
            active <= 1;
        end
    end
endmodule
`default_nettype wire
