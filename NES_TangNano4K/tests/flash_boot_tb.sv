// Exercise the real ROM bridge, including level ACK return-to-zero and SPI stalls.
`timescale 1ns/1ps
module flash_boot_tb;
    reg clk=0,reset=1,cal=0,hold=0,cyc=0,we=0;
    always #5 clk=~clk;
    reg [31:0] ad=0,dat=0;
    wire [31:0] rd,ba,bd,br,flags,prg_data,chr_data;
    wire loaded,err,ack,bc,bw,bk,be,busy,cs,sck,mosi,req,pwe,cwe;
    wire [21:0] pa;
    wire [12:0] ca;
    reg pack=0;
    reg corrupt=0,blank=0,bad_flags=0;
    integer bits=0,reads=0,writes=0,timeout=0;
    reg [31:0] shift=0;
    reg [23:0] addr;
    function automatic [7:0] flash(input [23:0] a);
        if (blank) flash=255;
        else if (a[23:2]==('hf000>>2)) flash=32'h4e344b3f >> (24-8*a[1:0]);
        else if (a[23:16]!=63) flash=255;
        else if (a[15:0]<'ha000) flash=a[15:0]*13+a[15:8];
        else case (a[3:0])
            0: flash=0;
            1: flash=1;
            2: flash=0;
            3: flash=bad_flags ? 128 : 0;
            4: flash=5;
            5: flash=corrupt ? 8'h06 : 8'h07;
            6: flash=8'hfa;
            default: flash=8'hf8;
        endcase
    endfunction
    wire [7:0] out_byte=flash(addr);
    wire miso=(bits>=32) ? out_byte[7-(bits%8)] : 1;
    always @(posedge cs) bits=0;
    always @(posedge sck) if(!cs) begin
        shift={shift[30:0],mosi};
        if(bits==31) begin
            if(shift[31:24]!==3) $fatal(1,"boot used unsafe opcode %h",shift);
            addr=shift[23:0]; reads=reads+1;
        end
        if(bits>=32 && bits%8==7) addr=addr+1;
        bits=bits+1;
    end
    NES4KFlashBoot dut(clk,reset,cal,1'b0,16'h5000,1'b1,8'h06,,flags[31],loaded,
        hold,cyc,we,ad,dat,rd,ack,err,bc,bw,ba,bd,br,bk,be,busy,cs,sck,mosi,miso);
    NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(0)) bridge(
        .clk(clk),.reset(reset),.wb_cyc(bc),.wb_we(bw),.wb_addr(ba),.wb_wdata(bd),
        .wb_rdata(br),.wb_ack(bk),.wb_error(be),.prg_req(req),.prg_ack_async(pack),
        .prg_addr(pa),.prg_wdata(prg_data),.prg_we(pwe),.prg_rdata_async(0),
        .chr_addr(ca),.chr_we(cwe),.chr_wdata(chr_data),.chr_rdata(0),
        .mapper_flags(flags),.rom_valid(loaded));
    integer delay=0;
    reg [23:0] src;
    always @(posedge clk) begin
        timeout=timeout+1;
        if (timeout>6000000) $fatal(1,"timeout");
        if (req!=pack) begin
            if(delay==3) begin pack<=req;delay<=0;end else delay<=delay+1;
        end
        if (busy && bc && bk && ba<32'h12004) begin
            if (ba!==writes*4 || !bw) $fatal(1,"order %h %h",ba,writes);
            src=24'h3f0000+(ba>=32768 ? ba-32768 : ba);
            if(bd!=={flash(src+3),flash(src+2),flash(src+1),flash(src)})
                $fatal(1,"bad word index=%h data=%h",ba,bd);
            writes<=writes+1;
        end
        if(!busy && !reset && !cs) $fatal(1,"game can drive CS");
    end
    task automatic access(input [31:0] a,input [31:0] w,input write_en,input error);
        begin
            @(negedge clk);ad=a;dat=w;we=write_en;cyc=1;
            @(negedge clk);while(!ack && !err) @(negedge clk);
            if(err!==error) $fatal(1,"bad reject addr=%h e=%b",a,err);
            cyc=0;we=0;@(negedge clk);
        end
    endtask
    initial begin
        repeat(4) @(negedge clk);reset=0;
        repeat(10) @(negedge clk);if (!cs) $fatal(1,"started before calibration");
        cal=1;
        repeat(60) @(negedge clk);
        access('h12020,0,0,0);if (!rd[0]) $fatal(1,"lost boot busy");
        access(0,0,1,1);
        wait(!busy);repeat(4) @(negedge clk);
        if(!loaded || flags!='h100 || writes!=18433 || reads!=3) $fatal(1,"default boot %h %b %d %d",flags,loaded,writes,reads);
        access('h12020,'h4e344b3f,1,1);
        hold=1;writes=0;corrupt=1;
        access('h12020,'h4e344b3f,1,0);wait(!busy);
        if(loaded || !dut.failed) $fatal(1,"accepted bad CRC");
        writes=0;bad_flags=1;
        access('h12020,'h4e344b3f,1,0);wait(!busy);
        if(loaded || flags[31]) $fatal(1,"accepted service flags");
        blank=1;access('h12020,'h4e344b00,1,0);wait(!busy);
        if(loaded || !dut.failed) $fatal(1,"empty flash");
        access('h12000,'h8100,1,0);access('h12004,'h4c53454e,1,0);
        if(!loaded || flags!='h8100) $fatal(1,"JTAG fallback");
        $display("PASS boot default/slot63, mirror, CRC, privilege, blank and JTAG fallback");$finish;
    end
endmodule
