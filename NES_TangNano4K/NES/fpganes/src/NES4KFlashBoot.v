// Tang Nano 4K: single-pin SPI, PPU domain. Boot is strictly READ (03h).
// USER1 and the boot master share the existing 32-bit PRG/CHR/META bridge.
`timescale 1ns/1ps
`default_nettype none
module NES4KFlashBoot(
    input wire clk, reset, calibrated,
    input wire cpu_reset, input wire [15:0] cpu_addr,
    input wire cpu_we, input wire [7:0] cpu_data, output wire [7:0] cpu_rd,
    input wire manager, rom_valid, jtag_hold,
    input wire j_cyc, j_we, input wire [31:0] j_addr, j_data,
    output wire [31:0] j_rd, output wire j_ack, j_error,
    output wire b_cyc, b_we, output wire [31:0] b_addr, b_data,
    input wire [31:0] b_rd, input wire b_ack, b_error,
    output wire loading, cs_n, sck, mosi, input wire miso
);
    localparam WAIT_RAM=0, INVALIDATE=1, ISSUE=2, HEADER=3, FETCH=4,
               RECEIVE=5, STORE=6, CHECKSUM=7, COMMIT=8, IDLE=9, GAP=10;
    reg [3:0] state;
    reg [5:0] slot;
    reg [14:0] index;
    reg [15:0] crc;
    reg failed, boot_cs_n, cpu_cs_n;
    reg [23:0] reply;
    reg [7:0] result;
    wire [31:0] rx;
    wire done, active;
    wire [31:0] word_le = {rx[7:0],rx[15:8],rx[23:16],rx[31:24]};
    wire [31:0] command = {8'h03,2'b00,slot,(slot==0 ? 16'hf000 : 16'h0000)};
    wire control = j_addr[31:2] == (32'h12020 >> 2);
    wire mailbox = j_addr[31:2] == (32'h12024 >> 2);
    wire local_reg = control || mailbox;
    wire select_cmd = jtag_hold && control && j_we && j_data[31:6] == {24'h4e344b,2'b00};
    assign loading = state != IDLE;
    wire accept = j_cyc && select_cmd && !loading;
    // Reads of status/result are nonintrusive even during a boot or firmware job.
    assign j_rd = control ? {16'h4e34,2'b00,slot,4'd0,manager,failed,rom_valid,loading} :
                  mailbox ? {reply,result} : b_rd;
    assign j_ack = local_reg ? j_cyc : (!loading && b_ack);
    assign j_error = j_cyc && (local_reg ? (j_we && !select_cmd) : (loading || b_error));
    assign b_cyc = loading ? (state==INVALIDATE || state==STORE || state==COMMIT) :
                            (j_cyc && !local_reg);
    assign b_we = loading || j_we;
    assign b_addr = !loading ? j_addr : state==STORE ? {15'b0,index,2'b0} : 32'h12004;
    assign b_data = !loading ? j_data : state==COMMIT ? 32'h4c53454e :
                    state==STORE ? word_le : 32'd0;

    // $5000 exchanges a byte, $5001 drives CS#, $5002 polls bit 7 (busy)
    // or appends a reply byte, $5003 publishes the completion code.
    wire service = !reset && !loading && manager && !cpu_reset && !jtag_hold;
    wire io_write = service && cpu_we && cpu_addr[15:2] == 14'h1400;
    wire send_byte = io_write && cpu_addr[1:0]==0 && !cpu_cs_n && !active;
    assign cpu_rd = cpu_addr[1] ? {active,7'd0} : rx[7:0];
    assign cs_n = loading ? boot_cs_n : (cpu_cs_n || !service);
    always @(posedge clk) begin
        if (!service) begin
            cpu_cs_n <= 1;
            reply <= 0;
            result <= 0;
        end else if (io_write) begin
            case (cpu_addr[1:0])
                1: cpu_cs_n <= cpu_data[0];
                2: reply <= {reply[15:0],cpu_data};
                3: result <= cpu_data;
                default: ;
            endcase
        end
    end
    wire [31:0] tx = loading ? (state==ISSUE ? command : 32'b0) : {cpu_data,24'd0};
    NES4KSpiShift spi(
        .clk(clk), .reset(reset || (!loading && !service)),
        .start(state==ISSUE || state==FETCH || send_byte), .byte_only(!loading),
        .miso(miso), .tx(tx), .rx(rx), .sck(sck), .active(active), .done(done), .mosi(mosi)
    );

    // 0x00F000: 'N4K' and a one-byte default slot. Slot 0 is reserved.
    // Slots 1..63: PRG32K, CHR8K, little-endian flags, CRC16 and complement.
    // Reread the first 32K to reproduce USER1's 64K PRG mirror exactly.
    // CRC-CCITT covers both copies, CHR and flags in wire byte order.
    always @(posedge clk) begin
        if (reset) begin
            state <= WAIT_RAM;
            slot <= 0;
            boot_cs_n <= 1;
            failed <= 0;
        end else begin
            if (state==RECEIVE && active && !sck && slot!=0 && index<=15'h4800)
                crc <= {crc[14:0],1'b0} ^ ((crc[15]^miso) ? 16'h1021 : 16'h0000);
            case (state)
                WAIT_RAM: if (calibrated) state <= INVALIDATE;
                INVALIDATE: if (b_ack) begin
                    index <= 0;
                    crc <= 16'hffff;
                    state <= GAP;
                end
                GAP: begin boot_cs_n <= 0; state <= ISSUE; end
                ISSUE: state <= HEADER;
                HEADER: if (done) state <= FETCH;
                FETCH: state <= RECEIVE;
                RECEIVE: if (done) begin
                    if (slot==0) begin
                        boot_cs_n <= 1;
                        if (rx[31:6]=={24'h4e344b,2'b00} && rx[5:0]!=0) begin
                            slot <= rx[5:0];
                            state <= GAP;
                        end else begin state <= IDLE; failed <= 1; end
                    end else if (index==15'h4801) begin
                        boot_cs_n <= 1;
                        state <= CHECKSUM;
                    end else if (index==15'h4800 && |(word_le & 32'hffff3eff)) begin
                        // A cartridge may never request service mode.
                        boot_cs_n <= 1; failed <= 1; state <= IDLE;
                    end else state <= STORE;
                end
                STORE: if (b_ack) begin
                    index <= index + 1'b1;
                    if (index==15'h1fff) begin boot_cs_n <= 1; state <= GAP; end
                    else state <= FETCH;
                end
                CHECKSUM: if (rx=={crc,~crc}) state <= COMMIT;
                          else begin failed <= 1; state <= IDLE; end
                COMMIT: if (b_ack) state <= IDLE;
                IDLE: if (accept) begin
                    slot <= j_data[5:0];
                    state <= WAIT_RAM;
                    failed <= 0;
                end
                default: begin boot_cs_n <= 1; failed <= 1; state <= IDLE; end
            endcase
            if (loading && b_error) begin
                boot_cs_n <= 1; failed <= 1; state <= IDLE;
            end
        end
    end
endmodule
`default_nettype wire
