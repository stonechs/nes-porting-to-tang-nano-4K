`timescale 1ns/1ps
module nes4k_memory_controller_tb;
  reg core_clk=0, ref_clk=0, memory_clk=0;
  reg ppu_clk=0;
  always #93.333 ppu_clk=~ppu_clk;
  always #20 core_clk=~core_clk;
  always #18.5 ref_clk=~ref_clk;
  always #3.1447 memory_clk=~memory_clk;

  reg reset=1, raw_reset=1;
  reg [8:0] cycle=0;
  reg read_cpu=0, read_ppu=0, write_ppu=0;
  reg [23:0] addr_ppu=0;
  reg [7:0] din_ppu=0;
  reg [23:0] cart_cpu_addr=0;
  reg [7:0] cart_cpu_din=0;
  reg cart_cpu_we=0, cart_cpu_req=0, pll_lock=1;
  wire [7:0] dout_cpu, dout_ppu;
  reg [21:0] cart_cpu_req_addr=0;
  reg [7:0] cart_cpu_req_data=0;
  reg cart_cpu_req_we=0;
  wire cart_cpu_ack;
  reg loader_chr_we=0, loader_chr_re=0;
  reg [12:0] loader_chr_addr=0;
  reg [7:0] loader_chr_wdata=0;
  wire [7:0] loader_chr_rdata;
  wire ps_calib, clk_mctr;
  wire [0:0] hck, hck_n, hrst_n, hcs_n;
  tri [0:0] hrwds;
  tri [7:0] hdq;

  NES4KMemoryController dut(
    .clk(core_clk),.loader_prg_wide(1'b0),.loader_prg_wdata(32'b0),.ppu_clk(ppu_clk),.ref_clk(ref_clk),.cycle(cycle),
    .read_cpu(read_cpu),.read_ppu(read_ppu),.write_ppu(write_ppu),
    .addr_ppu(addr_ppu),.din_ppu(din_ppu),
    .dout_cpu(dout_cpu),.dout_ppu(dout_ppu),
    .cart_cpu_addr(cart_cpu_addr),.cart_cpu_din(cart_cpu_din),
    .cart_cpu_we(cart_cpu_we),.cart_cpu_req(cart_cpu_req),
    .cart_cpu_req_addr(cart_cpu_req_addr),.cart_cpu_req_data(cart_cpu_req_data),
    .cart_cpu_req_we(cart_cpu_req_we),.cart_cpu_ack(cart_cpu_ack),
    .loader_chr_we(loader_chr_we),.loader_chr_re(loader_chr_re),
    .loader_chr_addr(loader_chr_addr),.loader_chr_wdata(loader_chr_wdata),
    .loader_chr_rdata(loader_chr_rdata),
    .reset(reset),.raw_reset(raw_reset),.clk_dram(memory_clk),.pll_lock(pll_lock),
    .ps_calib(ps_calib),.clk_mctr(clk_mctr),
    .O_hpram_ck(hck),.O_hpram_ck_n(hck_n),
    .IO_hpram_rwds(hrwds),.IO_hpram_dq(hdq),
    .O_hpram_reset_n(hrst_n),.O_hpram_cs_n(hcs_n));

  task wait_idle;
    begin
      wait(dut.gowin_bridge.state==0 && dut.gowin_bridge.command_gap==0);
      repeat(2) @(posedge clk_mctr);
    end
  endtask

  task cpu_write(input [23:0] a,input [7:0] d);
    begin
      @(negedge core_clk); cart_cpu_addr=a; cart_cpu_din=d; cart_cpu_we=1;
      cart_cpu_req_addr=a[21:0]; cart_cpu_req_data=d; cart_cpu_req_we=1; cart_cpu_req=1;
      wait(cart_cpu_ack===1'b1);
      @(negedge core_clk); cart_cpu_req=0; cart_cpu_we=0; cart_cpu_req_we=0;
      wait(cart_cpu_ack===1'b0);
    end
  endtask

  task cpu_read_check(input [23:0] a,input [7:0] expected);
    begin
      @(negedge core_clk); cart_cpu_addr=a; cart_cpu_we=0;
      cart_cpu_req_addr=a[21:0]; cart_cpu_req_data=0; cart_cpu_req_we=0; cart_cpu_req=1;
      wait(cart_cpu_ack===1'b1);
      if (dout_cpu!==expected) $fatal(1,"CPU read %h returned %h at ACK expected %h",a,dout_cpu,expected);
      @(negedge core_clk); cart_cpu_req=0;
      wait(cart_cpu_ack===1'b0);
      if (dout_cpu!==expected) $fatal(1,"CPU read %h returned %h expected %h",a,dout_cpu,expected);
    end
  endtask

  task ppu_write(input [23:0] a,input [7:0] d);
    begin
      if (a[21:18]==4'hC) begin
        @(posedge ppu_clk); #1; addr_ppu=a; din_ppu=d; write_ppu=1;
        @(negedge ppu_clk); #1; write_ppu=0;
      end else begin
        @(posedge ppu_clk); #1; addr_ppu=a; din_ppu=d; write_ppu=1;
        @(negedge ppu_clk); #1; write_ppu=0;
      end
      repeat(3) @(posedge core_clk);
    end
  endtask

  task ppu_read_check(input [23:0] a,input [7:0] expected);
    begin
      if (a[21:18]==4'hC) begin
        @(posedge ppu_clk); #1; addr_ppu=a; read_ppu=1;
        @(negedge ppu_clk); #1; read_ppu=0;
      end else begin
        @(posedge ppu_clk); #1; addr_ppu=a; read_ppu=1;
        @(negedge ppu_clk); #1; read_ppu=0;
      end
      repeat(3) @(posedge core_clk);
      if (dout_ppu!==expected) $fatal(1,"PPU read %h returned %h expected %h",a,dout_ppu,expected);
    end
  endtask

  initial begin
    integer writes_before_local, reads_before_local;
    integer burst_index, beat_index, lane_index, byte_index;
    integer calc_addr, calc_data;
    integer test_bases [0:3];
    reg [23:0] test_addr;
    reg [7:0] test_data;
    reg [7:0] expected_mem [0:8191];
    for (byte_index=0; byte_index<8192; byte_index=byte_index+1)
      expected_mem[byte_index]=byte_index[7:0]^8'h5a;
    test_bases[0]=0;
    test_bases[1]=128;
    test_bases[2]=256;
    test_bases[3]=8064; // final 128-byte span in the behavioral model

    repeat(8) @(posedge clk_mctr);
    raw_reset=0; reset=0;
    wait(ps_calib);
    repeat(4) @(posedge clk_mctr);

    // Addresses cover different byte lanes and adjacent 16-byte bursts.
    cpu_write(24'h000043,8'hA6); // byte lane 3 in 16-byte block 4
    cpu_read_check(24'h000043,8'hA6);
    cpu_read_check(24'h000040,8'h1a); // beat zero must stay masked
    cpu_read_check(24'h000041,8'h1b);
    cpu_read_check(24'h000042,8'h18); // masked neighbor stays unchanged
    cpu_read_check(24'h000044,8'h1e);
    cpu_read_check(24'h000003,8'h59); // beat zero of the burst was not modified
    cpu_write(24'h000082,8'h3d); // next burst, byte lane 2
    cpu_read_check(24'h000082,8'h3d);

    // Exhaust every byte in four 128-byte spans (eight Burst16 blocks each),
    // including the model's final block. The expected array detects writes
    // to neighboring lanes as well as wrong beat/lane selection on reads.
    for (burst_index=0; burst_index<4; burst_index=burst_index+1) begin
      for (beat_index=0; beat_index<32; beat_index=beat_index+1) begin
        for (lane_index=0; lane_index<4; lane_index=lane_index+1) begin
          calc_addr=test_bases[burst_index]+beat_index*4+lane_index;
          calc_data=(burst_index*8'h31)^(beat_index*8'h17)^
                    (lane_index*8'hC3)^8'hA5;
          test_addr=calc_addr[23:0];
          test_data=calc_data[7:0];
          cpu_write(test_addr,test_data);
          expected_mem[test_addr[12:0]]=test_data;
        end
      end
    end
    for (burst_index=0; burst_index<4; burst_index=burst_index+1) begin
      for (byte_index=0; byte_index<128; byte_index=byte_index+1) begin
        calc_addr=test_bases[burst_index]+byte_index;
        test_addr=calc_addr[23:0];
        cpu_read_check(test_addr,expected_mem[test_addr[12:0]]);
      end
    end

    // Alternate writes and reads at varying lanes/beats after the exhaustive
    // sweep, exercising request/ACK release and command-gap re-entry.
    for (byte_index=0; byte_index<48; byte_index=byte_index+1) begin
      calc_addr=24'h00000800+((byte_index*37)%128);
      calc_data=8'hD3^(byte_index*8'h29);
      test_addr=calc_addr[23:0];
      test_data=calc_data[7:0];
      cpu_write(test_addr,test_data);
      expected_mem[test_addr[12:0]]=test_data;
      cpu_read_check(test_addr,test_data);
    end

    wait_idle();

    writes_before_local=dut.gowin_bridge.hyperram_i.write_beat_count;
    reads_before_local=dut.gowin_bridge.hyperram_i.read_beat_count;
    ppu_write(24'h20005B,8'h91); // on-chip CHR RAM write
    ppu_read_check(24'h20005B,8'h91);
    ppu_read_check(24'h20005A,8'h00);
    ppu_write(24'h200003,8'h59); // second page lane must work locally too
    ppu_read_check(24'h200003,8'h59);
    ppu_write(24'h30005B,8'h73); // existing 2 KiB nametable RAM
    ppu_read_check(24'h30005B,8'h73);
    if (dut.gowin_bridge.hyperram_i.write_beat_count!=writes_before_local || dut.gowin_bridge.hyperram_i.read_beat_count!=reads_before_local)
      $fatal(1,"PPU local CHR/VRAM access reached HyperRAM");
    if (dut.gowin_bridge.state!=0 || cart_cpu_req || cart_cpu_ack)
      $fatal(1,"PPU local CHR/VRAM access entered HyperRAM arbitration");

    $display("PASS: HyperRAM CPU burst and on-chip CHR/VRAM tests");
    $finish;
  end

  initial begin
    #2000000;
    $fatal(1,"test timed out");
  end
endmodule
