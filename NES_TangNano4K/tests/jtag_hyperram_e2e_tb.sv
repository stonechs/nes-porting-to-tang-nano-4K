`timescale 1ns/1ps
module jtag_hyperram_e2e_tb;
 localparam N=8;
 reg phy=0, sys=0, rst=1, lock=0;
 wire ppu;
 always #6.666667 phy=~phy;
 always @(posedge phy) sys<=~sys;
 NESClockGen clocks(.user_clk(phy), .divider_reset(rst), .reset_request(rst), .ppu_clk(ppu), .reset_nes(), .run_nes());
 reg tck=0, tdi=0, cap=0, upd=0, user1=0;
 wire tdo, cyc, we, wb_ack, wb_err, hold_serv;
 wire [31:0] adr, wdat, rdat, flags;
 wire [3:0] sel;
 wire req, pwe;
 wire [21:0] pa;
 wire [31:0] pd, rword;
 wire ack, ready, user_clk;
 wire [7:0] rbyte, rmask;
 wire [0:0] ck, ckn, cs, reset_n, rwds;
 wire [7:0] dq;
 reg dev_oe=0, dev_rwds=0;
 reg [7:0] dev_dq=0;
 assign dq=dev_oe ? dev_dq : 8'bz;
 assign rwds[0]=dev_oe ? dev_rwds : 1'bz;
 jtag_user1_word_loader_sync_ip #(.MEM_BYTES(32'h0100_0000), .WORD_ADDR_WIDTH(22)) loader(
  .i_sys_clk(ppu), .i_rst(rst), .i_jtag_tck(tck), .i_jtag_tdi(tdi),
  .i_jtag_capture_shift(cap), .i_jtag_update(upd), .i_jtag_user1(user1), .i_jtag_user2(1'b0),
  .o_jtag_tdo(tdo), .o_wb_adr(adr), .o_wb_dat(wdat), .o_wb_sel(sel), .o_wb_we(we),
  .o_wb_cyc(cyc), .i_wb_rdt(rdat), .i_wb_ack(wb_ack), .i_wb_error(wb_err),
  .o_serv_hold(hold_serv), .o_pad_state(), .o_status());
 NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(0)) bridge(
  .clk(ppu), .reset(rst), .wb_cyc(cyc), .wb_we(we), .wb_addr(adr), .wb_wdata(wdat),
  .wb_rdata(rdat), .wb_ack(wb_ack), .wb_error(wb_err), .prg_req(req), .prg_addr(pa),
  .prg_wdata(pd), .prg_we(pwe), .prg_ack_async(ack), .prg_rdata_async(rword),
  .chr_we(), .chr_re(), .chr_addr(), .chr_wdata(), .chr_rdata(8'd0), .mapper_flags(flags), .rom_valid(),
  .probe_sample_count(8'd0), .probe_first_ready_count(8'd0), .probe_missed_opportunities(8'd0),
  .probe_ack_min_ticks(8'd0), .probe_ack_max_ticks(8'd0), .probe_ack_sum_ticks(16'd0),
  .diag_cpu_pc(16'd0), .diag_cpu_addr(16'd0), .diag_scanline(9'd0), .diag_cycle(9'd0),
  .diag_ppumask(8'd0), .diag_render_enable(2'd0), .diag_cpu_commit(15'd0),
  .diag_sprite_pixel_count(16'd0), .diag_runtime_flags(6'd0));
 NES4KLiteXHyperRAM #(.INIT_HALF_CYCLES(10)) ram(
  .clk_dram(phy), .sys_clk(sys), .raw_reset(rst), .pll_lock(lock), .req(req), .req_addr(pa),
  .req_data(8'd0), .req_we(pwe), .req_wide(req), .req_wdata(pd), .ack(ack), .rdata(rbyte),
  .rword(rword), .rmask(), .init_done(ready), .user_clk(user_clk), .ck(ck), .ck_n(ckn),
  .rwds(rwds), .dq(dq), .reset_n(reset_n), .cs_n(cs));

 // HyperBus CA addresses 16-bit words. Store each physical DDR byte separately.
 reg [7:0] mem[0:131071];
 reg [47:0] ca=0;
 integer edge_num=0, byte_base=0, index_byte=0, physical_writes=0;
 integer i, j, fd, ch, header_sum=0, read_count=0, failures=0, requests=0;
 reg [7:0] header[0:15];
 realtime request_time, last_write_ack_time=-1;
 reg read_op=0;
 reg [32:0] scan_rx=0;
 reg [31:0] expected[0:N-1];
 string rompath;
 real half_tck=500.0; integer tck_khz=1000;
 always @(posedge cs[0]) begin
  edge_num=0; ca=0; dev_oe=0; dev_rwds=0;
 end
 always @(posedge ck[0] or negedge ck[0]) begin
  #1;
  if (!cs[0]) begin
   if (edge_num<6) begin
    ca={ca[39:0],dq};
    if (edge_num==5) begin
     read_op=ca[47];
     byte_base=((((ca >> 16) & 29'h1fffffff) << 3) | (ca & 7))*2;
     if (byte_base<0 || byte_base+7>=131072) $fatal(1,"CA out of range %h",ca);
     $display("CA %s ca=%012h byte_base=%05h",read_op ? "READ" : "WRITE",ca,byte_base);
    end
   end else begin
    index_byte=edge_num-(4*(read_op ? 3 : 7)+4);
    if (index_byte>=0 && index_byte<(read_op ? 8 : 4)) begin
     if (read_op) begin
      dev_oe=1; dev_dq=mem[byte_base+index_byte]; dev_rwds=!(index_byte & 1);
     end else if (!rwds[0]) begin
      mem[byte_base+index_byte]=dq; physical_writes=physical_writes+1;
      if (index_byte==0 || index_byte==3)
       $display("DQ TIMING byte=%0d after_ack_ns=%0.1f",index_byte,$realtime-last_write_ack_time);
      $display("DQ WRITE addr=%05h data=%02h",byte_base+index_byte,dq);
     end
    end
   end
   edge_num=edge_num+1;
  end
 end
 always @(posedge req) begin
  requests=requests+1; request_time=$realtime;
  $display("JTAG REQ %s addr=%06h data=%08h",pwe ? "WRITE" : "READ",pa,pd);
 end
 always @(posedge ack) if (!rst) begin
  if (pwe) last_write_ack_time=$realtime;
  $display("RAM ACK %s addr=%06h elapsed_ns=%0.1f physical_bytes_so_far=%0d",pwe ? "WRITE" : "READ",pa,$realtime-request_time,physical_writes);
 end
 always @(posedge sys) begin
  if (!rst && ram.core.core_bus_latch) begin
   #1;
   $display("LITEX LATCH adr=%08h data=%08h we=%b sel=%h",ram.core.core_bus_adr1,
     ram.core.core_bus_dat_w1,ram.core.core_bus_we1,ram.core.core_bus_sel1);
  end
 end
 always @(posedge ppu) if (!rst && cyc && wb_ack && !we) begin
  if (adr < N*4) begin
   $display("WB READ addr=%05h got=%08h expected=%08h",adr,rdat,expected[adr>>2]);
   if (rdat!==expected[adr>>2]) failures=failures+1;
   read_count=read_count+1;
  end
 end
 task scan(input [32:0] value);
 integer b;
 begin
  user1=1; cap=1; upd=0; tdi=0;
  #(half_tck); tck=1; #(half_tck); tck=0; #(half_tck);
  for (b=0;b<33;b=b+1) begin
   tdi=value[b]; cap=(b!=32); scan_rx[b]=tdo; tck=1; #(half_tck); tck=0; #(half_tck);
  end
  cap=0; upd=1; tck=1; #(half_tck); tck=0; #(half_tck);
  user1=0; upd=0; #(64*half_tck);
 end
 endtask
 initial begin
  if ($value$plusargs("TCK_KHZ=%d",tck_khz)) half_tck=500000.0/tck_khz;
  if (!$value$plusargs("ROM=%s",rompath)) $fatal(1,"provide +ROM=path");
  fd=$fopen(rompath,"rb"); if (!fd) $fatal(1,"cannot open ROM");
  for (i=0;i<16;i=i+1) begin
   ch=$fgetc(fd); if (ch<0) $fatal(1,"short header");
   header[i]=ch[7:0]; header_sum=header_sum+ch;
  end
  if (header[0]!==8'h4e || header[1]!==8'h45 || header[2]!==8'h53 || header[3]!==8'h1a || header[6][2])
   $fatal(1,"expected iNES without trainer");
  $display("iNES header checksum=%0d PRG banks=%0d",header_sum,header[4]);
  for (i=0;i<N;i=i+1) begin
   expected[i]=0;
   for (j=0;j<4;j=j+1) begin
    ch=$fgetc(fd); if (ch<0) $fatal(1,"short ROM");
    expected[i][j*8 +: 8]=ch[7:0];
   end
  end
  $fclose(fd);
  for (i=0;i<131072;i=i+1) mem[i]=8'hcc;
  #2000; rst=0; lock=1; wait(ready); #1000;
  scan({1'b1,8'h04,24'd0}); // HOLD
  scan({1'b1,8'h01,24'd0}); // SET_ADDR
  scan({1'b1,8'h02,24'd0}); // WRITE
  for (i=0;i<N;i=i+1) scan({1'b0,expected[i]});
  // Wait for any final physical transaction to finish.
  #10000;
  scan({1'b1,8'h01,24'd0}); // SET_ADDR
  scan({1'b1,8'h03,24'd0}); // READ first word
  for (i=0;i<N;i=i+1) begin
   if (i==N-1) scan({1'b1,8'h06,24'd0}); // READ_DATA_END
   else scan(33'd0);
   $display("TDO READ word=%0d got=%08h expected=%08h",i,scan_rx[31:0],expected[i]);
   if (scan_rx[31:0]!==expected[i]) failures=failures+1;
  end
  #10000;
  $display("SUMMARY requests=%0d physical_bytes_written=%0d reads=%0d mismatches=%0d",requests,physical_writes,read_count,failures);
  if (read_count!=N || physical_writes!=N*4) $fatal(1,"transaction count mismatch");
  if (failures) $fatal(1,"PRG readback mismatch");
  $display("PASS USER1 to HyperBus PRG write/read"); $finish;
 end
 initial begin #100000000; $fatal(1,"global timeout"); end
endmodule
