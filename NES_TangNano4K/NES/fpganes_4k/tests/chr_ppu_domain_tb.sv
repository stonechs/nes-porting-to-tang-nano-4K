`timescale 1ns/1ps
module chr_ppu_domain_tb;
  reg ppu_clk=0, sys_clk=0, rst=1, tck=0;
  always #93.333333 ppu_clk=~ppu_clk;
  always #13.333333 sys_clk=~sys_clk;
  reg tdi=0, shift=0, update_dr=0, user1=0;
  wire tdo, cyc, we, ack, err, hold_serv;
  wire [31:0] adr, wd, rd, flags;
  wire [3:0] sel;
  wire [7:0] pad;
  wire valid, preq, pwe, cwe, cre;
  wire [21:0] pa;
  wire [31:0] pd;
  wire [7:0] cd, cr;
  wire [12:0] ca;
  reg pack=0;
  reg [31:0] prdata=0;
  reg [7:0] prg[0:65535];
  reg [31:0] last_read=0;
  integer read_count=0;
  always @(posedge ppu_clk)
    if (cyc && ack && !we) begin last_read<=rd; read_count<=read_count+1; end
  // Model the system-clock HyperRAM bridge's level request/ack protocol.
  always @(posedge sys_clk) begin
    if (rst) pack<=0;
    else if (!preq) pack<=0;
    else if (!pack) begin
      if (pwe) begin
        prg[pa[15:0]]<=pd[7:0]; prg[pa[15:0]+1]<=pd[15:8];
        prg[pa[15:0]+2]<=pd[23:16]; prg[pa[15:0]+3]<=pd[31:24];
      end
      prdata<={prg[pa[15:0]+3],prg[pa[15:0]+2],prg[pa[15:0]+1],prg[pa[15:0]]};
      pack<=1;
    end
  end
  jtag_user1_word_loader_sync_ip #(.MEM_BYTES(32'h12020)) loader(
    .i_sys_clk(ppu_clk), .i_rst(rst), .i_jtag_tck(tck), .i_jtag_tdi(tdi),
    .i_jtag_capture_shift(shift), .i_jtag_update(update_dr),
    .i_jtag_user1(user1), .i_jtag_user2(1'b0), .o_jtag_tdo(tdo),
    .o_wb_adr(adr), .o_wb_dat(wd), .o_wb_sel(sel), .o_wb_we(we),
    .o_wb_cyc(cyc), .i_wb_rdt(rd), .i_wb_ack(ack), .i_wb_error(err),
    .o_serv_hold(hold_serv), .o_pad_state(pad), .o_status());
  NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(0)) bridge(
    .clk(ppu_clk), .reset(rst), .wb_cyc(cyc), .wb_we(we), .wb_addr(adr),
    .wb_wdata(wd), .wb_rdata(rd), .wb_ack(ack), .wb_error(err),
    .prg_req(preq), .prg_addr(pa), .prg_wdata(pd), .prg_we(pwe),
    .prg_ack_async(pack), .prg_rdata_async(prdata),
    .chr_we(cwe), .chr_re(cre), .chr_addr(ca), .chr_wdata(cd),
    .chr_rdata(cr), .mapper_flags(flags), .rom_valid(valid),
    .probe_sample_count(8'd0), .probe_first_ready_count(8'd0),
    .probe_missed_opportunities(8'd0), .probe_ack_min_ticks(8'd0),
    .probe_ack_max_ticks(8'd0), .probe_ack_sum_ticks(16'd0),
    .diag_cpu_pc(16'd0), .diag_cpu_addr(16'd0), .diag_scanline(9'd0),
    .diag_cycle(9'd0), .diag_ppumask(8'd0), .diag_render_enable(2'd0),
    .diag_cpu_commit(15'd0), .diag_sprite_pixel_count(16'd0),
    .diag_runtime_flags(6'd0));
  reg [23:0] cpu_addr=0;
  reg [7:0] cpu_data=0;
  reg cpu_we=0;
  wire [7:0] cpu_q;
  reg rp=0, wp=0;
  reg [23:0] paddr=0;
  reg [7:0] pdat=0;
  wire [7:0] pdata;
  NES4KMemoryController mem(
    .clk(sys_clk), .ref_clk(sys_clk), .cycle(9'd0), .read_cpu(1'b0),
    .read_ppu(rp), .write_ppu(wp), .addr_ppu(paddr), .din_ppu(pdat),
    .dout_ppu(pdata), .dout_cpu(cpu_q), .cart_cpu_addr(cpu_addr),
    .cart_cpu_din(cpu_data), .cart_cpu_we(cpu_we), .cart_cpu_req(1'b0),
    .cart_cpu_req_addr(22'd0), .cart_cpu_req_data(8'd0),
    .cart_cpu_req_we(1'b0), .cart_cpu_ack(), .cart_cpu_req_rdata(),
    .loader_chr_we(cwe), .loader_chr_re(cre), .loader_chr_addr(ca),
    .loader_chr_wdata(cd), .loader_chr_rdata(cr),
    .reset(rst), .raw_reset(rst), .clk_dram(sys_clk), .pll_lock(!rst),
    .ps_calib(), .clk_mctr(), .O_hpram_ck(), .O_hpram_ck_n(),
    .IO_hpram_rwds(), .IO_hpram_dq(), .O_hpram_reset_n(), .O_hpram_cs_n(),
    .ppu_clk(ppu_clk), .dbg_nes_read_enable(1'b0),
    .dbg_ppu_frame_start(1'b0), .dbg_oam_dma_start(1'b0),
    .dbg_oam_dma_page(8'd0));

  reg [1:0] physical=2'b11;
  reg physical_strobe=0;
  wire [7:0] physical_events;
  NES4KPhysicalButtons #(.TICK_CYCLES(4)) physical_buttons(
    .clk(ppu_clk), .reset(rst), .button_sync(physical),
    .joypad_strobe(physical_strobe), .button_event_bits(physical_events));
  task check_physical;
    begin
      @(negedge ppu_clk); physical=2'b10;
      repeat(3) @(negedge ppu_clk);
      physical=2'b11;
      repeat(2) @(negedge ppu_clk);
      if(physical_events!==8'h01) $fatal(1,"short button %h",physical_events);
      physical_strobe=1; @(negedge ppu_clk);
      physical_strobe=0; repeat(2) @(negedge ppu_clk);
      if(physical_events!==0) $fatal(1,"button clear %h",physical_events);
      physical=2'b01;
      repeat(405) @(negedge ppu_clk);
      if(physical_events!==8'h08) $fatal(1,"long button %h",physical_events);
      physical=2'b11; repeat(3) @(negedge ppu_clk);
      if(physical_events!==8'h08) $fatal(1,"long release %h",physical_events);
    end
  endtask

  reg joy_strobe=0;
  reg [1:0] joy_clock=0;
  wire [7:0] joy_bits;
  wire [7:0] buttons=8'h95 | pad;
  NES4KJoypadPort joy(.clk(ppu_clk), .reset(rst), .joypad_strobe(joy_strobe),
    .joypad_clock(joy_clock), .controller1_buttons(buttons),
    .joypad_bits(joy_bits), .joypad_bits2(), .last_joypad_clock());
  task check_joy;
    integer i;
    begin
      @(negedge ppu_clk); joy_strobe=1;
      @(negedge ppu_clk); joy_strobe=0;
      for(i=0;i<8;i=i+1) begin
        if(joy_bits[0]!==buttons[i]) $fatal(1,"joy bit %d",i);
        joy_clock=1; @(negedge ppu_clk);
        joy_clock=0; @(negedge ppu_clk);
      end
    end
  endtask

  // USER1 is oversampled at 5.357 MHz. Model 1 MHz external TCK,
  // with TDI held through the falling-edge sample window.
  task token(input [32:0] value);
    integer i;
    begin
      user1=1; shift=1; update_dr=0; tdi=0;
      #500; tck=1; #500; tck=0; #500;
      for(i=0;i<33;i=i+1) begin
        tdi=value[i]; shift=(i!=32);
        tck=1; #500; tck=0; #500;
      end
      shift=0; update_dr=1; tck=1; #500; tck=0; #500;
      user1=0; update_dr=0;
      #32000;
    end
  endtask
  task write_at(input [23:0] a,input [31:0] d);
    begin
      token({1'b1,8'h01,a});
      token({1'b1,8'h02,24'd0});
      token({1'b0,d});
    end
  endtask
  initial begin
    #2000; rst=0;
    write_at(24'h012000,32'h00001234);
    if(flags!==32'h00001234) $fatal(1,"flags %h",flags);
    write_at(24'h010120,32'h78563412);
    if(mem.chr_mem[13'h120]!==8'h12 || mem.chr_mem[13'h123]!==8'h78)
      $fatal(1,"USER1 CHR write failed");
    token({1'b1,8'h01,24'h010120});
    token({1'b1,8'h03,24'd0});
    if(read_count==0 || last_read!==32'h78563412)
      $fatal(1,"USER1 CHR read %h count %d",last_read,read_count);
    write_at(24'h000040,32'hdeadbeef);
    if({prg[16'h43],prg[16'h42],prg[16'h41],prg[16'h40]}!==32'hdeadbeef)
      $fatal(1,"PRG handshake failed");
    write_at(24'h012004,32'h4c53454e);
    if(!valid) $fatal(1,"ROM valid failed");
    @(posedge ppu_clk); #1;
    paddr={11'h100,13'h120}; pdat=8'ha5; wp=1;
    @(negedge ppu_clk); #1; wp=0;
    @(posedge ppu_clk); #1; rp=1;
    @(negedge ppu_clk); #1;
    if(pdata!==8'ha5) $fatal(1,"PPU CHR read %h",pdata);
    rp=0;
    // CPU RAM is written/read at the falling PPU edge, before the
    // CPU's cycle-2 commit edge. Mirrored addresses share 2 KiB.
    @(posedge ppu_clk); #1;
    cpu_addr=24'h380123; cpu_data=8'h6d; cpu_we=1;
    @(negedge ppu_clk); #1; cpu_we=0;
    cpu_addr=24'h380923;
    @(negedge ppu_clk); #1;
    if(cpu_q!==8'h6d) $fatal(1,"CPU RAM read %h",cpu_q);
    check_joy();
    check_physical();
    $display("PASS: USER1 1 MHz, flags, CHR, PRG handshake, ROM valid and PPU CHR");
    $finish;
  end
  initial begin #5000000; $fatal(1,"timeout"); end
endmodule
