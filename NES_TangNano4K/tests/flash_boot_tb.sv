// Real 6502, PPU, Gowin SP boot ROM, SPI and USER1 metadata. Model the PRG ACK.
`timescale 1ns/1ps
module flash_boot_tb;
    reg clk=0,reset=1,cal=0,hold=0,cyc=0,we=0;
    always #5 clk=~clk;
    reg [31:0] ad=0,dat=0;
    wire [31:0] rd,br,flags,prg_data,chr_data;
    wire loaded,err,ack,bc,bk,be,busy,cs,sck,mosi,req,pwe,cwe;
    wire [21:0] pa;
    wire [12:0] ca;
    reg pack=0;
    reg legacy=1,blank=0,bad_flags=0;
    integer bits=0,reads=0,writes=0,timeout=0;
    reg [31:0] shift=0;
    reg [23:0] addr;
    function automatic [7:0] flash(input [23:0] a);
        if (blank) flash=255;
        else if (a[23:2]==('hf000>>2)) flash=32'h4e344b3f >> (24-8*a[1:0]);
        else if (a[23:16]!=63) flash=255;
        else if (a[15:0]<'ha000) flash=a[15:0]*13+a[15:8];
        else if (!legacy && a[15:0]>='ha004) flash=8'hff;
        else case (a[3:0])
            0: flash=0;
            1: flash=1;
            2: flash=0;
            3: flash=bad_flags ? 128 : 0;
            4: flash=5;
            5: flash=8'h07;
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
        if(bits>=32 && addr==24'h3fa004) $fatal(1,"boot read beyond flags");
        if(bits>=32 && bits%8==7) addr=addr+1;
        bits=bits+1;
    end
    wire [15:0] cpu_addr;
    wire [7:0] wr,spi_rd,chr_byte,hdata;
    wire [21:0] chr_addr,haddr;
    wire cpu_we,bank,commit,chr_we,hreq,hwe;
    reg [7:0] ram[0:2047];
    reg [7:0] q;
    reg [1:0] rst_pipe=3;
    wire cpu_reset=rst_pipe[1];
    always @(posedge clk)
        if(reset || !cal || commit || (!busy && (!loaded || hold))) rst_pipe<=3;
        else rst_pipe<={rst_pipe[0],1'b0};
    always @(negedge clk) if(cpu_addr<8192) begin
        if(cpu_we) ram[cpu_addr[10:0]]<=wr;
        q<=ram[cpu_addr[10:0]];
    end
    NES #(.USE_LOGIC_MICROCODE(1),.USE_HYPERRAM_HANDSHAKE(1),
          .USE_CPU_PRG_WORD_CACHE(1),.ENABLE_DMC(0),.ENABLE_APU(0),.ENABLE_UART(0)) nes(
        .clk(clk),.reset(cpu_reset),.ce(1'b1),.mapper_flags(busy ? 32'h8100 : flags),
        .flash_data(spi_rd),.flash_boot(busy),.flash_bank(bank),
        .addr(cpu_addr),.prg_din(wr),.prg_write(cpu_we),
        .joypad_data(0),.audio_channels(0),.memory_din_cpu(cpu_addr[15] ? game_byte : q),.memory_din_ppu(0),
        .chr_write(chr_we),.chr_linaddr(chr_addr),.chr_from_ppu(chr_byte),
        .hyperram_req(hreq),.hyperram_we(hwe),.hyperram_data(hdata),.hyperram_addr(haddr),
        .hyperram_ack(pack),.hyperram_word(game_word),.hyperram_word_mask(4'hf),
        .rxs(1'b1),.ppu_frame_start(0),.ram_clk(0),.oam_slot(0));
    NES4KFlashBoot dut(.clk(clk),.reset(reset),.cpu_reset(cpu_reset),
        .cpu_addr(cpu_addr),.cpu_we(cpu_we),.cpu_data(wr),.cpu_rd(spi_rd),
        .manager(flags[31]),.rom_valid(loaded),.jtag_hold(hold),
        .j_cyc(cyc),.j_we(we),.j_addr(ad),.j_data(dat),.j_rd(rd),.j_ack(ack),.j_error(err),
        .b_cyc(bc),.b_rd(br),.b_ack(bk),.b_error(be),.loading(busy),.bank(bank),.commit(commit),
        .cs_n(cs),.sck(sck),.mosi(mosi),.miso(miso));
    NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(0)) bridge(
        .clk(clk),.reset(reset),.wb_cyc(bc),.wb_we(we),.wb_addr(ad),.wb_wdata(dat),
        .boot_busy(busy),.boot_commit(commit),.boot_flags(wr),
        .wb_rdata(br),.wb_ack(bk),.wb_error(be),.prg_req(req),.prg_ack_async(0),
        .prg_addr(pa),.prg_wdata(prg_data),.prg_we(pwe),.prg_rdata_async(0),
        .chr_addr(ca),.chr_we(cwe),.chr_wdata(chr_data),.chr_rdata(0),
        .mapper_flags(flags),.rom_valid(loaded));
    integer delay=0,chr_count=0;
    reg vector_seen=0;
    wire [23:0] word_base = 24'h3f0000 + {haddr[14:2],2'b00};
    wire [31:0] game_word = {flash(word_base+3),flash(word_base+2),
                             flash(word_base+1),flash(word_base)};
    wire [7:0] game_byte = game_word[haddr[1:0]*8 +: 8];
    always @(posedge clk) begin
        timeout=timeout+1;
        if (timeout>85000000) $fatal(1,"timeout %h",cpu_addr);
        if(!hreq) begin pack<=0; delay<=0; end
        else if(!pack) begin
            if(!busy) begin
                // The 6502 reset BRK first does dummy reads at the old PC.
                if(hwe) $fatal(1,"unexpected game write %h",haddr);
                if(haddr=='h7ffc) vector_seen<=1;
                pack<=1;
            end else begin
                if(!hwe || haddr!=writes || hdata!==flash('h3f0000+(writes & 'h7fff)))
                    $fatal(1,"bad PRG %h=%h wr=%b expected index=%h pc=%h",haddr,hdata,hwe,writes,cpu_addr);
                if(delay==writes%7) begin pack<=1;writes<=writes+1; end
                else delay<=delay+1;
            end
        end
        if(!busy && !reset && !cs) $fatal(1,"game can drive CS");
    end
    always @(negedge clk) if (chr_we && busy && !cpu_reset) begin
        if(chr_addr!=='h200000+chr_count || chr_byte!==flash('h3f8000+chr_count))
            $fatal(1,"CHR %h=%h expected index=%h",chr_addr,chr_byte,chr_count);
        chr_count=chr_count+1;
    end
    task automatic access(input [31:0] a,input [31:0] w,input write_en,input error);
        begin
            @(negedge clk);ad=a;dat=w;we=write_en;cyc=1;
            // Local registers complete in one edge, memory uses a held request.
            #1;
            while(!ack && !err) begin @(negedge clk); #1; end
            if(err!==error) $fatal(1,"bad reject addr=%h e=%b",a,err);
            if (a=='h12020 && write_en) begin
                @(negedge clk);
                if (!ack || err!==error) $fatal(1,"select response changed while pending");
            end
            @(negedge clk);cyc=0;we=0;@(negedge clk);
        end
    endtask
    initial begin
        repeat(4) @(negedge clk);reset=0;
        repeat(10) @(negedge clk);if (!cs) $fatal(1,"started before calibration");
        cal=1;
        repeat(60) @(negedge clk);
        access('h12020,0,0,0);if (!rd[0]) $fatal(1,"lost boot busy");
        access(0,0,1,1);
        hold=1;
        access('h12020,'h4e344b02,1,1);
        hold=0;
        wait(!busy);
        if(!loaded || flags!='h100 || writes!=65536 || chr_count!=8192 || reads!=3)
            $fatal(1,"default boot %h %b %d %d %d",flags,loaded,writes,chr_count,reads);
        $display("PASS resident boot: %d clocks, PRG %d, CHR %d",timeout,writes,chr_count);
        wait(vector_seen);
        repeat(30) begin
            @(negedge clk);
            if(cpu_addr=={flash(24'h3f7ffd),flash(24'h3f7ffc)}) break;
        end
        if(cpu_addr!={flash(24'h3f7ffd),flash(24'h3f7ffc)}) $fatal(1,"game entry not reached");
        access('h12020,'h4e344b3f,1,1);
        hold=1;repeat(12) @(negedge clk);writes=0;chr_count=0;legacy=0;
        access('h12020,'h4e344b3f,1,0);wait(!busy);
        if(!loaded || dut.failed || writes!=65536 || chr_count!=8192) $fatal(1,"erased tail");
        repeat(12) @(negedge clk);writes=0;chr_count=0;bad_flags=1;
        access('h12020,'h4e344b3f,1,0);wait(!busy);
        if(loaded || flags[31] || writes!=65536) $fatal(1,"accepted service flags");
        repeat(12) @(negedge clk);blank=1;access('h12020,'h4e344b00,1,0);wait(!busy);
        if(loaded || !dut.failed) $fatal(1,"empty flash");
        access('h12000,'h8100,1,0);access('h12004,'h4c53454e,1,0);
        if(!loaded || flags!='h8100) $fatal(1,"JTAG fallback");
        $display("PASS 6502 boot default/slot63, mirror, legacy and erased tails, privilege, blank and JTAG fallback");$finish;
    end
endmodule
