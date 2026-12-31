// Execute the assembled service ROM on the project's 6502, including stack RAM.
// The NROM test memory and SPI device below are behavioral, not vendor models.
`timescale 1ns/1ps
module flash_cpu_tb;
    reg clk=0, rst=1, stop_cpu=1;
    always #5 clk=~clk;
    wire [15:0] addr;
    wire [7:0] wr, spi_rd;
    wire cpu_we, loaded, cs, sck, mosi, loading;
    reg [31:0] reply;
    wire [21:0] chr_addr;
    wire [7:0] chr_byte;
    wire ctrl,meta_we,meta_valid,chr_we;
    integer reply_count=0, header_bytes=0;
    always @(negedge clk) begin
        if(stop_cpu) begin reply=0;reply_count=0;header_bytes=0; end
        else if(chr_we && chr_addr>='h200004) begin
            if(chr_addr!='h200004+header_bytes || header_bytes>=136 ||
               chr_byte!==flash[header_bytes]) $fatal(1,"header[%0d] %h",header_bytes,chr_byte);
            header_bytes=header_bytes+1;
        end else if(chr_we) begin
            if(chr_addr!='h200000+reply_count || reply_count>=4)
                $fatal(1,"bad service reply address %h",chr_addr);
            reply[reply_count*8 +: 8]=chr_byte;
            reply_count=reply_count+1;
        end
    end
    reg [7:0] rom[0:32767], ram[0:2047], flash[0:4095];
    wire [7:0] din = addr[15] ? rom[addr[14:0]] : ram[addr[10:0]];
    always @(posedge clk) if (cpu_we && addr<8192) ram[addr[10:0]]<=wr;
    NES #(.USE_LOGIC_MICROCODE(1),.ENABLE_DMC(0),.ENABLE_APU(0),.ENABLE_UART(0)) nes(
        .clk(clk),.reset(stop_cpu),.ce(1'b1), .mapper_flags(32'h80008100),
        .chr_write(chr_we),.chr_linaddr(chr_addr),.chr_from_ppu(chr_byte),
        .flash_data(spi_rd),.flash_boot(1'b0),.flash_bank(1'b0),.addr(addr),.prg_din(wr),.prg_write(cpu_we),
        .joypad_data(0),.audio_channels(0),.memory_din_cpu(din),.memory_din_ppu(0),
        .hyperram_ack(0),.hyperram_word(0),.hyperram_word_mask(0),
        .rxs(1'b1),.ppu_frame_start(0),.ram_clk(0),.oam_slot(0));
    integer bits=0, timeout=0, writes=0, erases=0;
    reg [7:0] byte_in=0, op=0, response=255;
    reg [23:0] spi_address=0;
    reg wel=0;
    wire miso=response[7-bits%8];
    NES4KFlashBoot #(.POWER_ON_BOOT(0)) dut(.clk(clk),.reset(rst),.relinquish(1'b0),
        .menu_key_n(1'b0),.frame_tick(1'b1),.host_hold(1'b0),
        .cpu_reset(stop_cpu),.cpu_addr(addr),.cpu_we(cpu_we),.cpu_data(wr),
        .cpu_rd(spi_rd),.manager(1'b1),.cart_tag(0),
        .meta_we(meta_we),.meta_valid(meta_valid),.restart(ctrl),.loading(loading),
        .cs_n(cs),.sck(sck),.mosi(mosi),.miso(miso));
    always @(posedge sck or posedge cs) begin
        if(cs) begin
            if(op==6) wel=1;
            if(op==2 || op=='h20) wel=0;
            bits=0;op=0;response=255;
        end else begin
            byte_in={byte_in[6:0],mosi};
            bits=bits+1;
            if(bits==8) begin
                op=byte_in;
                if(op==8'h9f) response=8'h85;
                if(op==5) response=wel?2:0;
                if((op==2 || op=='h20)&&!wel) $fatal(1,"write without WEL");
            end
            if(op==8'h9f && bits==16) response=8'h60;
            if(op==8'h9f && bits==24) response=8'h16;
            if((op==3 || op==2 || op=='h20) && bits>8 && bits<=32)
                spi_address={spi_address[22:0],mosi};
            if(op==8'h20 && bits==32) begin
                if(spi_address!=24'h010000) $fatal(1,"erase address");
                for(integer k=0;k<4096;k=k+1) flash[k]=255;
                erases=erases+1;
            end
            if(bits>=32 && bits%8==0) begin
                if(op==3 && spi_address[23:16]==1) begin
                    response=flash[spi_address[11:0]];spi_address=spi_address+1;
                end
                if(op==2 && bits>32) begin
                    if(spi_address[23:16]!=1) $fatal(1,"bad program address");
                    flash[spi_address[11:0]]=flash[spi_address[11:0]] & byte_in;
                    spi_address=spi_address+1;writes=writes+1;
                end
            end
        end
    end
    always @(posedge clk) begin
        timeout=timeout+1;
        if(timeout>7000000) $fatal(1,"CPU timed out %h %h",addr,reply);
    end
    reg [7:0] page=0;
    task automatic job(input [7:0] cmd,input [7:0] count,input [7:0] expected);
        begin
            stop_cpu=1; repeat(12) @(negedge clk);
            rom['h7b00]=cmd;rom['h7b01]=1;rom['h7b02]=page;rom['h7b03]=count;
            stop_cpu=0; wait(ctrl);
            if(!meta_we || meta_valid || reply_count!=4 || wr!=8'h80)
                $fatal(1,"service handoff before reply was complete");
            if(reply[7:0]!==expected) $fatal(1,"job=%d result=%h",cmd,reply);
            if(cmd==0 && reply!==32'h85601680) $fatal(1,"ID mismatch %h",reply);
            @(negedge clk);
        end
    endtask
    string path;
    integer fd;
    initial begin
        if(!$value$plusargs("ROM=%s",path)) $fatal(1,"missing firmware");
        fd=$fopen(path,"rb");
        if(!fd || $fread(rom,fd,31744,1024)!=1024) $fatal(1,"bad binary");
        $fclose(fd);
        for(integer k=0;k<512;k=k+1) rom[k]=k*7+1;
        repeat(5) @(negedge clk);rst=0;wait(!loading);
        job(0,1,'h80);job(3,16,'h80);job(1,1,'h80);
        job(2,2,'h80);job(4,2,'h80);job(1,1,'he2);
        job(5,1,'h80);
        if(header_bytes!=136) $fatal(1,"header length");
        job(5,33,'he1);
        page=1;job(5,1,'he1);page=0;
        if(writes!=512 || erases!=1) $fatal(1,"wrong transaction count");
        for(integer k=0;k<512;k=k+1) if(rom[k]!==flash[k]) $fatal(1,"byte %d",k);
        // A004..A007 now hold CHR data and must be verified too.
        // The 4 KiB test memory aliases page A0 to 00.
        page='ha0;
        job(4,1,'h80);
        for(integer k=4;k<8;k=k+1) begin
            rom[k]=~rom[k];job(4,1,'he2);rom[k]=~rom[k];
        end
        page=0;
        rom[12]=~rom[12];job(4,2,'he2);
        $display("PASS CHR reply and header batch, 6502 RDID, sector erase, blank, page program, verify, mismatch");$finish;
    end
endmodule
