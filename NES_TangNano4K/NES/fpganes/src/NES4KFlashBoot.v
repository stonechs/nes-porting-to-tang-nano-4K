// CPU-only SPI peripheral. No loader bus, reply mailbox or slot register.
`timescale 1ns/1ps
`default_nettype none
module NES4KSpiPort(
    input wire clk, enable, write, input wire [2:0] regno,
    input wire [7:0] data, output wire [7:0] rx, output wire active,
    output wire cs_n, sck, mosi, input wire miso
);
    reg deselect;
    always @(posedge clk)
        if (!enable) deselect <= 1;
        else if (write && regno==1) deselect <= data[0];
    assign cs_n = deselect || !enable;
    NES4KSpiShift shift(
        .clk(clk), .reset(!enable),
        .start(write && regno==0 && !cs_n && !active),
        .tx(data), .rx(rx), .sck(sck), .active(active), .mosi(mosi), .miso(miso)
    );
endmodule

// A CPU warm boot passes a slot. The physical key always requests the cold menu.
// The slot travels in CPU zero page $02. The cartridge tag is for reporting.
module NES4KFlashBoot #(parameter POWER_ON_BOOT=1) (
    input wire clk, reset, cpu_reset, relinquish, input wire [15:0] cpu_addr,
    input wire cpu_we, input wire [7:0] cpu_data, output wire [7:0] cpu_rd,
    input wire manager, input wire [5:0] cart_tag,
    input wire menu_key_n, frame_tick, host_hold,
    output reg loading, output reg [2:0] bank, output wire restart,
    output wire meta_we, meta_valid, output wire [31:0] meta_data,
    output wire cs_n, sck, mosi, input wire miso
);
    wire enabled = !reset && !cpu_reset && (loading || manager);
    wire io_write = enabled && cpu_we && cpu_addr[15:3] == 13'hA00;
    wire [2:0] regno = cpu_addr[2:0];
    wire [7:0] rx, rom;
    wire active;
    NES4KSpiPort spi(.clk(clk),.enable(enabled),.write(io_write),.regno(regno),
        .data(cpu_data),.rx(rx),.active(active),.cs_n(cs_n),.sck(sck),.mosi(mosi),.miso(miso));
    NES4KBootRom boot_rom(.clk(~clk), .addr(cpu_addr[10:0]), .data(rom));
    assign cpu_rd = cpu_addr[15] ? rom : !cpu_addr[1] ? rx :
                    {cpu_addr[0] ? manager : active,7'd0};

    // $5003 ends a boot/job or re-enters the ROM. $5005 publishes the slot.
    // Synchronize the active-low key in the PPU domain. Two consecutive
    // frame samples qualify each edge, without a separate debounce counter.
    // Consume a press during SPI ownership or host HOLD, never queue it.
    reg key_meta, key_down, prev_down, armed;
    wire blocked = loading || manager || host_hold;
    wire menu_request = frame_tick && key_down && prev_down && armed && !blocked;
    always @(posedge clk) begin
        if (reset) begin
            key_meta <= 0;
            key_down <= 0;
            prev_down <= 0;
            armed <= 0;
        end else begin
            key_meta <= !menu_key_n;
            key_down <= key_meta;
            if (frame_tick) prev_down <= key_down;
            if ((blocked && key_down) || menu_request) armed <= 0;
            else if (frame_tick && !key_down && !prev_down) armed <= 1;
        end
    end

    assign restart = menu_request || (io_write && regno==3);
    wire enter = menu_request || (!loading && !cpu_data[7]);
    wire publish = loading && io_write && regno==5;
    assign meta_we = restart || publish || relinquish;
    assign meta_valid = !relinquish && restart && loading && !cpu_data[5];
    // Publishing bit 7 marks the interactive menu. A loader can now take
    // ownership without interrupting an in-progress PRG/CHR copy.
    assign meta_data = relinquish ? 0 :
                       publish ? {1'b0,~cpu_data[7],cpu_data[7],7'b0,cpu_data[5:0],16'b0} :
                       menu_request ? 32'h40000000 : // clear manager, ignore stale $02
                       enter ? 32'hc0000000 :
                       meta_valid ? {10'b0,cart_tag,cpu_data[7:6],3'b0,cpu_data[2:0],6'b0,cpu_data[4:3]} : 0;
    always @(posedge clk) begin
        if (reset) loading <= POWER_ON_BOOT;
        else if (relinquish) loading <= 0;
        else if (restart) loading <= enter;
        if (!enabled) bank <= 0;
        else if (io_write && regno==4) bank <= cpu_data[2:0];
    end
endmodule
`default_nettype wire
