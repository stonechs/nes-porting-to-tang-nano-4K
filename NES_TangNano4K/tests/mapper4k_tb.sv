`timescale 1ns/1ps
module mapper4k_tb;
  reg clk=0, reset=1, ce=1, wr=0;
  always #5 clk=~clk;
  reg [15:0] flags=0, addr=0;
  reg [7:0] data=0;
  reg [13:0] ppu=0;
  wire [21:0] prg, chr;
  wire allow, ram, nt, writable;
  NES4KMapper dut(clk,reset,ce,flags,addr,wr,data,prg,allow,ram,ppu,chr,nt,writable);
  task automatic cycle(input [15:0] a,input [7:0] d,input bit w);
    addr=a;data=d;wr=w;@(negedge clk);
  endtask
  task automatic serial(input [15:0] a,input [4:0] v);
    for(integer i=0;i<5;i=i+1) begin
      cycle(0,0,0);
      cycle(a,v[i],1);
      cycle(a,~v[i] & 1,1); // ignored second write of RMW
    end
    cycle(0,0,0);
  endtask
  task automatic windows(input integer lo,hi);
    addr='h8123;#1;
    if(!allow || prg!==lo*16384+'h123) $fatal(1,"low bank %h expected %d",prg,lo);
    addr='hfffc;#1;
    if(!allow || prg!==hi*16384+'h3ffc) $fatal(1,"high bank %h expected %d",prg,hi);
  endtask

  reg cyc=0,we=0;
  reg [31:0] wa=0,wd=0;
  wire [31:0] rd;
  wire [21:0] pa;
  wire ack,err;
  NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(0)) bridge(
    .clk(clk),.reset(reset),.wb_cyc(cyc),.wb_we(we),.wb_addr(wa),.wb_wdata(wd),
    .wb_rdata(rd),.wb_ack(ack),.wb_error(err),.prg_addr(pa),.prg_ack_async(1'b0));
  task automatic meta(input [31:0] a,d,input bit w);
    wa=a;wd=d;we=w;cyc=1;
    repeat(2) @(negedge clk);
    if(!ack || err) $fatal(1,"META %h rejected",wa);
    cyc=0; repeat(2) @(negedge clk);
  endtask
  initial begin
    repeat(3) @(negedge clk); reset=0;
    windows(0,0);
    flags='h4100; windows(0,1);
    if(writable) $fatal(1,"NROM CHR ROM writable");
    addr='h1fff;#1;if(prg!=='h3807ff || !allow) $fatal(1,"local RAM");
    for(integer size=1;size<=4;size=size+1) begin
      flags='h8002+(size<<8);
      cycle('hffff,8'hbe,1);cycle(0,0,0);
      windows(14 & ((1<<size)-1),(1<<size)-1);
      if(!writable || ram) $fatal(1,"UxROM RAM");
    end
    reset=1;flags='h8401;@(negedge clk); reset=0;
    windows(0,15);
    serial('he000,7);windows(7,15);
    for(integer mode=0;mode<4;mode=mode+1) begin
      serial('h8000,(mode<<2)|mode);
      case(mode)
        0,1:windows(6,7);
        2:windows(0,7);
        3:windows(7,15);
      endcase
      for(integer i=0;i<4;i=i+1) begin
        ppu='h2000+(i<<10);#1;
        if(!nt || chr!=='h300000+((mode<2?mode:mode==2?i%2:i/2)<<10))
          $fatal(1,"mirror mode %d nt %d -> %h",mode,i,chr);
      end
    end
    serial('h8000,16);
    serial('ha000,31); serial('hc000,30);
    ppu=3;#1;if(chr!=='h201003) $fatal(1,"CHR0");
    ppu='h1003;#1;if(chr!=='h200003) $fatal(1,"CHR1");
    cycle('he000,1,1); cycle('he000,128,1);cycle(0,0,0);
    windows(7,15);
    ce=0;cycle('he000,1,1);ce=1;
    serial('he000,18);windows(2,15);
    addr='h6000;#1;if(ram || allow) $fatal(1,"WRAM disable");
    serial('he000,0);
    addr='h7fff;#1;if(!ram || !allow || prg!=='h3c1fff) $fatal(1,"WRAM");
    serial('h8000,12);
    if(chr!=='h201003) $fatal(1,"8 KiB CHR");
    for(integer page=0;page<4;page=page+1) begin
      meta('h12020,page,1);meta('h12020,0,0);
      if(rd!=='h4d415000+page) $fatal(1,"page readback");
      wa='hfffc;#1;if(pa!==page*65536+'hfffc) $fatal(1,"page addr");
    end
    meta('h12004,0,1);wa=0;#1;if(pa!==0) $fatal(1,"stale page");
    $display("PASS 4K NROM, UxROM, MMC1 PRG/CHR/mirroring/RMW/WRAM, USER1 pages");
    $finish;
  end
endmodule
