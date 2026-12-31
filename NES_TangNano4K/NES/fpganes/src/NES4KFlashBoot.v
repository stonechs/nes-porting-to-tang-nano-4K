// 6502 owns the byte-wide SPI peripheral during boot or a USER1 service job.
// Boot ROM is permanent. A slot change starts another reset with the ROM mapped.
`timescale 1ns/1ps
`default_nettype none
module NES4KFlashBoot #(parameter POWER_ON_BOOT=1) (
    input wire clk, reset,
    input wire cpu_reset, input wire [15:0] cpu_addr,
    input wire cpu_we, input wire [7:0] cpu_data, output wire [7:0] cpu_rd,
    input wire manager, rom_valid, jtag_hold,
    input wire j_cyc, j_we, input wire [31:0] j_addr, j_data,
    output wire [31:0] j_rd, output wire j_ack, j_error,
    output wire b_cyc, input wire [31:0] b_rd, input wire b_ack, b_error,
    output reg loading, bank, output wire commit,
    output wire cs_n, sck, mosi, input wire miso
);
    reg [5:0] slot;
    reg failed, cpu_cs_n;
    reg [23:0] reply;
    reg [7:0] result;
    wire [7:0] rx, rom;
    wire active;
    wire control = j_addr[31:2] == (32'h12020 >> 2);
    wire mailbox = j_addr[31:2] == (32'h12024 >> 2);
    wire local_reg = control || mailbox;
    // USER1 presents a request immediately, then samples ACK on its pending
    // cycle. Keep the accepted response legal until CYC drops.
    reg selecting;
    wire select_cmd = jtag_hold && control && j_we &&
                      j_data[31:6] == {24'h4e344b,2'b00};
    // HOLD blocks the game, but the boot CPU must run until the image is ready.
    // A status poll never touches the memory bus or resets the CPU.
    assign j_rd = control ? {16'h4e34,2'b00,slot,4'd0,manager,failed,rom_valid,loading} :
                  mailbox ? {reply,result} : b_rd;
    assign j_ack = local_reg ? j_cyc : (!loading && b_ack);
    assign j_error = j_cyc && (local_reg ? (j_we && (!select_cmd || (loading && !selecting))) : (loading || b_error));
    assign b_cyc = j_cyc && !local_reg && !loading;

    wire service = !reset && !cpu_reset && (loading || (manager && !jtag_hold));
    wire io_write = service && cpu_we && cpu_addr[15:3] == 13'hA00;
    wire send_byte = io_write && cpu_addr[2:0]==0 && !cpu_cs_n && !active;
    wire finish = io_write && cpu_addr[2:0]==3 && loading;
    assign commit = finish && !cpu_data[5];
    assign cs_n = cpu_cs_n || !service;
    NES4KBootRom boot_rom(.clk(~clk), .addr(cpu_addr[10:0]), .data(rom));
    assign cpu_rd = cpu_addr[15] ? rom : cpu_addr[1] ? {active,7'd0} :
                    cpu_addr[0] ? {2'b0,slot} : rx;

    always @(posedge clk) begin
        selecting <= !reset && j_cyc && select_cmd && (!loading || selecting);
        if (reset) begin
            loading <= POWER_ON_BOOT;
            slot <= 0;
            failed <= 0;
        end else if (j_cyc && select_cmd && !loading) begin
            slot <= j_data[5:0];
            loading <= 1;
            failed <= 0;
        end else if (finish) begin
            loading <= 0;
            failed <= cpu_data[5];
        end else if (loading && io_write && cpu_addr[2:0]==5)
            slot <= cpu_data[5:0];

        if (!service) begin
            cpu_cs_n <= 1;
            bank <= 0;
            reply <= 0;
            result <= 0;
        end else if (io_write) begin
            case (cpu_addr[2:0])
                1: cpu_cs_n <= cpu_data[0];
                2: reply <= {reply[15:0],cpu_data};
                3: if (!loading) result <= cpu_data;
                4: bank <= cpu_data[0];
                default: ;
            endcase
        end
    end
    NES4KSpiShift spi(
        .clk(clk), .reset(!service), .start(send_byte), .miso(miso),
        .tx(cpu_data), .rx(rx), .sck(sck), .active(active), .mosi(mosi)
    );
endmodule
`default_nettype wire
