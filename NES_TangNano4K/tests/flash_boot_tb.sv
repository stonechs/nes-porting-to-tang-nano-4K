// Real 6502, PPU, Gowin SP boot ROM, SPI and USER1 metadata. Model the PRG ACK.
`timescale 1ns/1ps
module flash_boot_tb;
    reg clk=0,reset=1,cal=0,hold=0,cyc=0,we=0;
    always #5 clk=~clk;
    reg [31:0] ad=0,dat=0;
    wire [31:0] rd,flags,prg_data,chr_data,sys_flags;
    wire loaded,err,ack,be,busy,cs,sck,mosi,req,pwe,cwe,sys_we,sys_valid;
    wire meta_read=!we && ad[31:3]==(32'h802000>>3);
    wire menu=busy && flags[29];
    wire deny=busy && !meta_read;
    reg [7:0] buttons=0;
    reg left_key_n=1,right_key_n=1,frame_tick=0;
    wire [7:0] virtual_pad_state;
    wire menu_request;
    integer returns=0;
    // Keep real thresholds but accelerate the 60 Hz tick for the CPU test.
    task automatic frames(input integer count);
        repeat(count) begin
            frame_tick=1; @(negedge clk);
            frame_tick=0; @(negedge clk);
        end
    endtask
    task automatic sample_key(input bit left, input bit right=0);
        begin
            @(negedge clk); left_key_n=!left; right_key_n=!right;
            repeat(3) @(negedge clk);
        end
    endtask
    wire [7:0] pad;
    wire strobe;
    wire [1:0] clocks;
    NES4KVirtualPad virtual_pad(.clk(clk),.reset(reset),.left_key_n(left_key_n),
        .right_key_n(right_key_n),.frame_tick(frame_tick),.menu_active(menu),.loading(busy),.manager(flags[31]),
        .host_hold(hold),.jtag_buttons(buttons),.virtual_pad_state(virtual_pad_state),
        .menu_request(menu_request));
    NES4KJoypadPort port(.clk(clk),.reset(reset),.controller1_buttons(virtual_pad_state),
        .joypad_strobe(strobe),.joypad_clock(clocks),.joypad_bits(pad));
    assign err=be || (cyc && deny);
    wire [21:0] pa;
    wire [12:0] ca;
    reg pack=0;
    reg blank=0,bad_flags=0,bad_magic=0;
    integer bits=0,reads=0,writes=0,timeout=0;
    reg [31:0] shift=0;
    reg [23:0] addr;
    reg [7:0] opcode=0;
    reg wel=0;
    reg [31:0] directory=32'h4e344b3f;
    reg [10:0] erased=0;
    reg [21:0] chain_erased=0;
    integer erase_count=0,program_count=0;
    wire delete_test=$test$plusargs("DELETE");
    wire last_game=$test$plusargs("LAST");
    reg bad_id=0;
    wire banked=$test$plusargs("IMAGE=");
    wire mmc1=$test$plusargs("MMC1");
    wire corrupt=$test$plusargs("CORRUPT");
    reg [7:0] image[0:524287];
    reg [7:0] physical[0:262143];
    reg [7:0] wram=0;
    reg chr_seen=0;
    string file_name;
    integer fd,bytes_read;
    function automatic [7:0] flash(input [23:0] a);
        if (banked && a[23:17]==28 && a[15:12]<11 &&
            chain_erased[a[16]*11+a[15:12]]) flash=255;
        else if (banked && a[23:16]>=56 && a[23:16]<64)
            flash=(corrupt && a==24'h390084) ? 57 : image[a[18:0]];
        else if (banked) flash=255;
        else if (blank) flash=255;
        else if (a[23:2]==('hf000>>2)) flash=directory >> (24-8*a[1:0]);
        else if (a[23:16]==63 && a[15:12]<11 && erased[a[15:12]]) flash=255;
        else if (last_game && a[23:16]!=63) flash=255;
        // Slot 9 looks like an old cartridge (valid old flags but no header).
        else if (a[23:16]==9 && a[15:2]==('ha000>>2)) flash=0;
        else if (a[23:16]!=63 && (a[23:16]<1 || a[23:16]>8)) flash=255;
        else if (a[15:0]<128) begin
            case (a[6:0])
                0: flash="z";
                1: flash=".";
                2: flash="N";
                3: flash="E";
                4: flash="S";
                default: flash=0;
            endcase
        end else if (a[15:0]<256) begin
            case (a[7:0])
                128: flash="N";
                129: flash="4";
                130: flash="K";
                131: flash=bad_magic ? "0" : "1";
                132: flash=0;
                133: flash=1;
                134: flash=0;
                135: flash=bad_flags ? 128 : 0;
                default: flash=255;
            endcase
        end else if (a[15:0]=='h80fc) flash=8'h23; // PRG offset $7FFC after header
        else if (a[15:0]=='h80fd) flash=8'hc1;
        else if (a[15:0]<'ha100) flash=a[15:0]*13+a[15:8];
        else flash=255;
    endfunction
    wire [7:0] out_byte=flash(addr);
    wire [23:0] jedec=bad_id ? 24'hffffff : 24'h856016;
    wire miso=(opcode==8'h9f && bits>=8 && bits<32) ? jedec[31-bits] :
              (opcode==5 && bits>=8) ? (wel && bits%8==6) :
              (opcode==3 && bits>=32) ? out_byte[7-(bits%8)] : 1;
    always @(posedge cs or posedge sck) begin
        if(cs) begin
            if(opcode==6) wel=1;
            if(opcode==2 || opcode=='h20) wel=0;
            bits=0;
            opcode=0;
        end else begin
            shift={shift[30:0],mosi};
            if(bits==7) begin
                opcode=shift[7:0];
                if(opcode!=3 && (!delete_test || !(opcode inside {8'h9f,5,6,2,8'h20})))
                    $fatal(1,"unexpected SPI command %h",opcode);
                if((opcode==2 || opcode=='h20) && (!wel || menu || !busy || bad_id))
                    $fatal(1,"unprotected write or unrecognized chip");
            end
            if(bits==31) begin
                addr=shift[23:0];
                if(opcode==3) reads=reads+1;
                if(opcode=='h20) begin
                    if(banked) begin
                        if(erase_count>=22 || addr!=24'h380000+(erase_count/11)*65536+
                           (erase_count%11)*4096) $fatal(1,"bad chain erase %h",addr);
                        chain_erased[erase_count]=1;
                    end else if(erase_count<11) begin
                        if(addr!=24'h3f0000+4096*erase_count) $fatal(1,"erase outside target %h",addr);
                        erased[erase_count]=1;
                    end else if(erase_count==11 && addr=='hf000) directory='1;
                    else $fatal(1,"illegal directory erase %h",addr);
                    erase_count=erase_count+1;
                end
                if(opcode==2 && (last_game || addr!='hf000 || erase_count!=12))
                    $fatal(1,"unexpected program %h",addr);
            end
            if(bits>=32 && bits%8==7) begin
                if(opcode==2) begin
                    if(program_count>=4) $fatal(1,"directory overflow");
                    directory={directory[23:0],shift[7:0]};
                    program_count=program_count+1;
                end
                if(!delete_test && addr==24'h3fa100) $fatal(1,"boot read beyond CHR");
                addr=addr+1;
            end
            bits=bits+1;
        end
    end
    wire [15:0] cpu_addr;
    wire [7:0] wr,spi_rd,chr_byte,hdata;
    wire [21:0] chr_addr,haddr;
    wire [2:0] bank;
    wire cpu_we,commit,chr_we,hreq,hwe;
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
        .joypad_data({1'b0,pad[0]}),.joypad_clock(clocks),.joypad_strobe(strobe),.audio_channels(0),.memory_din_cpu((cpu_addr[15] || cpu_addr[15:13]==3) ? game_byte : q),.memory_din_ppu(0),
        .chr_write(chr_we),.chr_linaddr(chr_addr),.chr_from_ppu(chr_byte),
        .hyperram_req(hreq),.hyperram_we(hwe),.hyperram_data(hdata),.hyperram_addr(haddr),
        .hyperram_ack(pack),.hyperram_word(game_word),.hyperram_word_mask(4'hf),
        .rxs(1'b1),.ppu_frame_start(0),.ram_clk(0),.oam_slot(0));
    NES4KFlashBoot dut(.clk(clk),.reset(reset),.cpu_reset(cpu_reset),
        .relinquish(menu && hold),.cpu_addr(cpu_addr),.cpu_we(cpu_we),.cpu_data(wr),.cpu_rd(spi_rd),
        .manager(flags[31]),.cart_tag(flags[21:16]),
        .menu_request(menu_request),
        .meta_we(sys_we),.meta_valid(sys_valid),.meta_data(sys_flags),
        .loading(busy),.bank(bank),.restart(commit),
        .cs_n(cs),.sck(sck),.mosi(mosi),.miso(miso));
    NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(0),.RESET_FLAGS(32'h40000000)) bridge(
        .clk(clk),.reset(reset),.wb_cyc(cyc && !deny),.wb_we(we),.wb_addr(ad),.wb_wdata(dat),
        .sys_meta_we(sys_we),.sys_valid(sys_valid),.sys_flags(sys_flags),
        .wb_rdata(rd),.wb_ack(ack),.wb_error(be),.prg_req(req),.prg_ack_async(0),
        .prg_addr(pa),.prg_wdata(prg_data),.prg_we(pwe),.prg_rdata_async(0),
        .chr_addr(ca),.chr_we(cwe),.chr_wdata(chr_data),.chr_rdata(0),
        .mapper_flags(flags),.rom_valid(loaded));
    integer delay=0,chr_count=0;
    reg vector_seen=0;
    wire [23:0] word_base = 24'h3f0100 + {haddr[14:2],2'b00};
    // PRG stub placed by the host at $FFF0: LDA #slot / STA $02 / STA $5003.
    reg [7:0] requested=63;
    reg [31:0] selector[0:3];
    always @* begin
        selector[0]={16'h0285,requested,8'ha9};
        selector[1]=32'h4c50038d;
        selector[2]=32'hfff0fff7;
        selector[3]=32'hfff0fff0;
    end
    wire [17:0] base = {haddr[17:2],2'b0};
    wire [31:0] game_word = flags[31] ? selector[haddr[3:2]] :
                             banked && haddr[21:18]==15 ? {wram,24'b0} :
                             banked ? {physical[base+3],physical[base+2],physical[base+1],physical[base]} : {flash(word_base+3),flash(word_base+2),
                             flash(word_base+1),flash(word_base)};
    wire [7:0] game_byte = game_word[haddr[1:0]*8 +: 8];
    always @(posedge clk) begin
        if (dut.menu_request) begin
            if ((busy && !menu) || flags[31] || hold || !commit || sys_valid || sys_flags!=32'h40000000)
                $fatal(1,"unsafe menu request");
            returns=returns+1;
        end
        timeout=timeout+1;
        if (timeout>110000000) $fatal(1,"timeout %h",cpu_addr);
        if(!hreq) begin pack<=0; delay<=0; end
        else if(!pack) begin
            if(!busy) begin
                // The 6502 reset BRK first does dummy reads at the old PC.
                if(hwe) begin
                    if(!banked || !mmc1 || haddr!='h3c0003 || hdata!='hb5)
                        $fatal(1,"unexpected game write %h",haddr);
                    wram<=hdata;
                end
                if(haddr=='h7ffc) vector_seen<=1;
                pack<=1;
            end else begin
                if(!hwe || haddr!=writes || hdata!==flash((banked ? 'h380100+((writes>>15)<<16) : 'h3f0100)+(writes & 'h7fff)))
                    $fatal(1,"bad PRG %h=%h wr=%b expected index=%h pc=%h",haddr,hdata,hwe,writes,cpu_addr);
                if(delay==writes%7) begin
                    physical[haddr[17:0]]<=hdata;
                    pack<=1;writes<=writes+1;
                end
                else delay<=delay+1;
            end
        end
        if(!busy && !reset && !cs) $fatal(1,"game can drive CS");
    end
    always @(negedge clk) if (banked && !busy && !cpu_reset && chr_we) begin
        if(chr_addr!==(mmc1?'h201005:'h200005) || chr_byte!='h75)
            $fatal(1,"game CHR %h=%h",chr_addr,chr_byte);
        chr_seen=1;
    end
    integer menu_chr=0;
    reg title_seen=0;
    always @(negedge clk) if (chr_we && busy && !cpu_reset && writes==0) begin
        if (chr_addr=='h200410 && chr_byte=='h38) menu_chr=menu_chr+1;
        if (chr_addr=='h3000ea && chr_byte=="Z") title_seen=1;
    end
    always @(negedge clk) if (chr_we && busy && !cpu_reset && writes!=0) begin
        if(chr_addr!=='h200000+chr_count || chr_byte!==(banked ? 0 : flash('h3f8100+chr_count)))
            $fatal(1,"CHR %h=%h expected index=%h",chr_addr,chr_byte,chr_count);
        chr_count=chr_count+1;
    end
    task automatic access(input [31:0] a,input [31:0] w,input write_en,input error);
        begin
            @(negedge clk);ad=a;dat=w;we=write_en;cyc=1;
            // Only the existing memory and metadata addresses are accepted.
            #1;
            while(!ack && !err) begin @(negedge clk); #1; end
            if(err!==error) $fatal(1,"bad reject addr=%h e=%b",a,err);
            @(negedge clk);cyc=0;we=0;repeat(2) @(negedge clk);
        end
    endtask
    task automatic select_slot(input [7:0] x);
        begin
            hold=1;requested=x;repeat(12) @(negedge clk);
            writes=0;chr_count=0;
            access('h802004,0,1,0);
            access('h802000,'h80008100,1,0);
            access('h802004,'h4c53454e,1,0);
            hold=0;
            wait(busy);hold=1;
            if(ram[2]!==x) $fatal(1,"selector failed to pass slot via zero page");
            access('h802000,0,0,0);
            if(!rd[30]) $fatal(1,"metadata poll missed busy");
            wait(!busy);
        end
    endtask
    task automatic press(input [7:0] value);
        begin
            buttons=value;
            repeat(250000) @(negedge clk);
            buttons=0;
            repeat(250000) @(negedge clk);
        end
    endtask
    initial begin
        if ($value$plusargs("IMAGE=%s",file_name)) begin
            fd=$fopen(file_name,"rb");
            bytes_read=$fread(image,fd);
            $fclose(fd);
            if(bytes_read!=(mmc1 ? 131072 : 524288)) $fatal(1,"bad fixture");
        end
        repeat(4) @(negedge clk);reset=0;
        ram[2]=8'hff;
        repeat(10) @(negedge clk);if (!cs) $fatal(1,"started before calibration");
        cal=1;
        repeat(60) @(negedge clk);
        access('h802000,0,0,0);if (!rd[30]) $fatal(1,"lost boot busy");
        access(0,0,1,1);
        wait(menu);
        sample_key(0); sample_key(0);
        if (banked) begin
            if (ram[4]!=(corrupt ? 0 : 1)) $fatal(1,"bad chain scan %d",ram[4]);
            if (delete_test) begin
                press(3);
                buttons=1; repeat(200000) @(negedge clk); buttons=0; wait(!menu);
                wait(menu);
                if (ram[4] || erase_count!=22 || !(&chain_erased) || program_count)
                    $fatal(1,"incomplete multi-slot delete");
                $display("PASS menu erased exactly 22 sectors of a two-slot game");
                $finish;
                @(negedge clk);
            end
            if (corrupt) begin
                select_slot(56);
                if (loaded || writes || erase_count) $fatal(1,"bad chain accepted");
                $display("PASS reject foreign continuation before boot");
                $finish;
                @(negedge clk);
            end
            buttons=8;
            wait(!menu);buttons=0;
            wait(!busy);
            if (!loaded || flags!=(mmc1?'h388201:'h388402) ||
                writes!=(mmc1?65536:262144) || chr_count!=8192)
                $fatal(1,"banked handoff %h %d %d",flags,writes,chr_count);
            repeat(4000) begin
                @(negedge clk);
                if(ram[516]=='ha5) break;
            end
            if(ram[512]!='h40 || ram[513]!=(mmc1?'h42:'h4e) ||
               ram[514]!=(mmc1?'h43:'h4f) || (mmc1 && ram[515]!='hb5) ||
               ram[516]!='ha5 || !chr_seen)
                $fatal(1,"banked CPU %h data %h %h %h %h %h chr=%b",cpu_addr,
                       ram[512],ram[513],ram[514],ram[515],ram[516],chr_seen);
            $display("PASS SPI -> %d PRG bytes -> 6502 bank switch, CHR, mapper %d",writes,mmc1?1:2);
            $finish;
            @(negedge clk);
        end
        if(delete_test) begin
            if(ram[4]!=(last_game?1:9) || ram[5]!=(last_game?0:8)) $fatal(1,"bad selected row");
            press(2); press(1); // B alone must not open a prompt
            press(3); press(2); // request and cancel
            press(3); press(3); // a second chord cannot confirm
            if(erase_count || !menu || wel) $fatal(1,"cancel changed flash");
            sample_key(1,1); repeat(350000) @(negedge clk);
            frames(599);
            if(returns || erase_count || !menu || wel) $fatal(1,"unsafe held chord");
            frames(1);
            if(returns!=1 || !busy || menu || wel) $fatal(1,"menu reset failed");
            wait(menu); sample_key(0); repeat(250000) @(negedge clk);
            if(erase_count || wel) $fatal(1,"reset erased game");
            if(!last_game) begin
                bad_id=1;
                press(3);
                buttons=1; repeat(200000) @(negedge clk); buttons=0;
                // Confirmation commits on A release. Wait for the ID check
                // and the fault screen's all-released poll before pressing Start.
                wait(!menu); wait(menu);
                repeat(250000) @(negedge clk);
                if(erase_count || !menu || wel) $fatal(1,"unknown ID allowed");
                bad_id=0;
                press(8); // acknowledge error
                repeat(450000) @(negedge clk);
                wait(menu);
            end
            sample_key(0,1); repeat(150000) @(negedge clk);
            sample_key(1,1); repeat(250000) @(negedge clk);
            sample_key(0); repeat(250000) @(negedge clk);
            if(erase_count || !menu || wel) $fatal(1,"erase before confirmation");
            sample_key(1); repeat(200000) @(negedge clk);
            if(!menu || wel) $fatal(1,"erase before A release");
            sample_key(0); wait(!menu);
            wait(erase_count==1);
            sample_key(1,1); frames(601); sample_key(0);
            if (returns!=1 || !busy || menu) $fatal(1,"interrupted erase");
            wait(menu);
            if(erase_count!=12 || erased!=11'h7ff || !cs || wel) $fatal(1,"erase failed");
            if(last_game) begin
                if(directory!='1 || program_count || ram[4]!=0) $fatal(1,"default not cleared");
            end else if(directory!=32'h4e344b01 || program_count!=4 || ram[4]!=8 || ram[5]!=0)
                $fatal(1,"default not reassigned: %h",directory);
            $display("PASS menu delete cancel, guarded erase, blank verify, default %h",directory);
            $finish;
            @(negedge clk);
        end
        if (loaded || flags!='h20000000 || ram[4]!=9 || ram[5]!=8 || !cs)
            $fatal(1,"bad menu count/default: %h %d %d",flags,ram[4],ram[5]);
        if (!menu_chr) $fatal(1,"font not installed");
        sample_key(0,1); frames(4);
        if (virtual_pad_state!=2) $fatal(1,"right tap did not send B");
        repeat(150000) @(negedge clk);
        sample_key(0); frames(5); sample_key(0,1); frames(9);
        if (virtual_pad_state!=8'h10) $fatal(1,"first right double hold is not Up");
        frames(180);
        if (virtual_pad_state!=8'h10) $fatal(1,"held Up became Select");
        repeat(500000) @(negedge clk);
        if (ram[5]!=7 || !menu || !title_seen) $fatal(1,"up page/name %d %b",ram[5],title_seen);
        sample_key(0);
        if (virtual_pad_state!=0) $fatal(1,"Up did not release");
        repeat(150000) @(negedge clk);
        sample_key(0,1); frames(4); sample_key(0); frames(3);
        sample_key(0,1); frames(9);
        if (virtual_pad_state!=8'h10) $fatal(1,"second double hold reversed Up");
        repeat(250000) @(negedge clk);
        if (ram[5]!=6) $fatal(1,"repeated Up did not reach row 6");
        sample_key(0); frames(3);
        repeat(150000) @(negedge clk);
        repeat(2) begin
            sample_key(0,1); frames(4); sample_key(0); frames(3);
        end
        sample_key(0,1); @(negedge clk); // register the newly toggled direction
        if (virtual_pad_state!=8'h20) $fatal(1,"right triple click did not select Down");
        repeat(250000) @(negedge clk);
        if (ram[5]!=7) $fatal(1,"triple click did not reach row 7");
        sample_key(0); frames(3);
        repeat(150000) @(negedge clk);
        sample_key(0,1); frames(4); sample_key(0); frames(3);
        sample_key(0,1); frames(9);
        if (virtual_pad_state!=8'h20) $fatal(1,"Down was not retained");
        repeat(500000) @(negedge clk);
        if (ram[5]!=8) $fatal(1,"Down did not advance exactly one row");
        sample_key(0);
        repeat(150000) @(negedge clk);
        press(8'h20);
        if (ram[5]!=0) $fatal(1,"Down did not wrap");
        buttons='h10;
        repeat(400000) @(negedge clk);
        if (ram[5]!=8 || !menu) $fatal(1,"up wrap or repeat %d",ram[5]);
        buttons=0;
        repeat(150000) @(negedge clk);
        sample_key(1); frames(4); sample_key(0); frames(3);
        sample_key(1); frames(200);
        if (virtual_pad_state!=8'h40) $fatal(1,"held Left became Start");
        repeat(150000) @(negedge clk);
        if (!menu) $fatal(1,"double hold launched a game");
        sample_key(0); frames(3);
        sample_key(1); frames(179);
        if (virtual_pad_state!=1 || !menu) $fatal(1,"early Start");
        frames(1);
        if (virtual_pad_state!=8'h08) $fatal(1,"left key is not Start");
        wait(!menu);
        if (!busy || flags!='h403f0000) $fatal(1,"Start failed");
        $display("PASS repeat Up, triple Down, page, wrap, single B and 3s Start");
        sample_key(1); sample_key(1);
        if(returns) $fatal(1,"interrupted game load");
        wait(!busy);
        if(!loaded || flags!='h3f0100 || writes!=65536 || chr_count!=8192)
            $fatal(1,"default boot %h %b %d %d %d",flags,loaded,writes,chr_count,reads);
        $display("PASS resident boot: %d clocks, PRG %d, CHR %d",timeout,writes,chr_count);
        wait(vector_seen);
        repeat(30) begin
            @(negedge clk);
            if(cpu_addr==16'hc123) break;
        end
        if(cpu_addr!==16'hc123) $fatal(1,"game entry not reached: got %h, expected C123",cpu_addr);
        // Holding Start through the copy must not reset the game.
        sample_key(1); sample_key(1);
        sample_key(0); sample_key(0);
        sample_key(0,1);
        if (virtual_pad_state!=2) $fatal(1,"right key did not send B");
        sample_key(0); sample_key(0);
        if(returns || busy || !loaded) $fatal(1,"queued Start or right key reset");
        ram[2]=63; buttons=8; // stale slot and Start must not auto-launch
        sample_key(1,1); frames(599);
        if (returns || busy || !loaded) $fatal(1,"early reset");
        frames(1);
        if(returns!=1 || !busy || loaded || !cpu_reset || flags!='h40000000)
            $fatal(1,"key did not reset NES to boot ROM");
        writes=0;chr_count=0;menu_chr=0;
        wait(menu);
        sample_key(1,1);frames(601);
        buttons=0;
        repeat(3) @(negedge clk);
        if (virtual_pad_state) $fatal(1,"held reset became Start");
        repeat(250000) @(negedge clk);
        if(!menu || loaded || !menu_chr || flags!='h20000000 || ram[4]!=9 || ram[5]!=8 ||
           !cs || erase_count || program_count || returns!=1) $fatal(1,"menu not restored");
        sample_key(0);sample_key(0);
        $display("PASS game -> 10s chord -> menu, held Start, B, blocked copy");
        hold=1;
        repeat(12) @(negedge clk);
        sample_key(1,1);frames(601);
        if(busy || returns!=1) $fatal(1,"interrupted host HOLD");
        sample_key(0);sample_key(0);
        access('h802020,'h4e344b3f,1,1);
        access('h802024,0,0,1);
        // Direct PC selection uses the same header validation.
        select_slot(63);
        if(!loaded || flags!='h3f0100 || writes!=65536 || chr_count!=8192)
            $fatal(1,"warm boot or erased tail");
        bad_magic=1;
        select_slot(63);
        if(loaded || flags!=0 || writes!=0 || chr_count!=0) $fatal(1,"accepted bad signature");
        bad_magic=0;
        select_slot(9);
        if(loaded || flags!=0 || writes!=0 || chr_count!=0) $fatal(1,"accepted old slot");
        bad_flags=1;
        select_slot(63);
        if(loaded || flags!=0 || writes!=0 || chr_count!=0) $fatal(1,"accepted service flags");
        blank=1;select_slot(0);
        if(loaded || flags!=0) $fatal(1,"empty flash");
        reset=1;hold=0;repeat(10) @(negedge clk);reset=0;
        wait(menu);
        if(ram[4]!=0) $fatal(1,"blank Flash has entries");
        buttons=8;repeat(150000) @(negedge clk);
        if(!menu) $fatal(1,"Start on empty menu");
        hold=1;repeat(12) @(negedge clk);
        if(busy || loaded || flags!=0) $fatal(1,"host takeover from menu");
        access('h802000,'h8100,1,0);access('h802004,'h4c53454e,1,0);
        if(!loaded || flags!='h8100) $fatal(1,"JTAG fallback");
        hold=0;
        sample_key(0);sample_key(1,1);frames(600);
        wait(menu);
        if(returns!=2 || loaded || flags!='h20000000 || ram[4]!=0)
            $fatal(1,"JTAG game did not return to empty menu");
        $display("PASS JTAG game -> key reset -> empty menu and host HOLD protection");
        $display("PASS 6502 boot default/slot63, mirror, N4K1 header, reject old slots, privilege, blank and JTAG fallback");$finish;
    end
endmodule
