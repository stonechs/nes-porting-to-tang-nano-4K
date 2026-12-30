`timescale 1ns/1ps

module nes4k_memory_controller_burst16_tb;
  logic core_clk=0, ref_clk=0, memory_clk=0;
  always #20 core_clk=~core_clk;
  always #18.518519 ref_clk=~ref_clk;
  always #3.144654 memory_clk=~memory_clk;

  logic reset=1, raw_reset=1;
  logic [21:0] req_addr=0;
  logic [7:0] req_wdata=0;
  logic req_we=0, req=0;
  wire ack, user_clk, calibrated;
  wire [7:0] req_rdata;
  wire [31:0] req_word;
  wire [3:0] req_word_mask;
  wire [0:0] hck,hck_n,hrst_n,hcs_n;
  tri [0:0] hrwds;
  tri [7:0] hdq;
  integer write_commands=0, read_commands=0;
  logic [7:0] expected_mem [0:8191];
  integer base [0:3];

  NES4KMemoryController dut(
    .clk(core_clk),.ref_clk(ref_clk),.cycle(9'b0),
    .read_cpu(1'b0),.read_ppu(1'b0),.write_ppu(1'b0),
    .addr_ppu(24'b0),.din_ppu(8'b0),.dout_cpu(),.dout_ppu(),
    .cart_cpu_addr(24'b0),.cart_cpu_din(8'b0),.cart_cpu_we(1'b0),
    .ppu_clk(core_clk),.loader_prg_wide(1'b0),.loader_prg_wdata(32'b0),.cart_cpu_req(req),.cart_cpu_req_addr(req_addr),
    .cart_cpu_req_data(req_wdata),.cart_cpu_req_we(req_we),
    .cart_cpu_ack(ack),.cart_cpu_req_rdata(req_rdata),
    .cart_cpu_req_word(req_word),.cart_cpu_req_word_mask(req_word_mask),
    .loader_chr_we(1'b0),.loader_chr_re(1'b0),.loader_chr_addr(13'b0),
    .loader_chr_wdata(8'b0),.loader_chr_rdata(),
    .reset(reset),.raw_reset(raw_reset),.clk_dram(memory_clk),.pll_lock(1'b1),
    .ps_calib(calibrated),.clk_mctr(user_clk),
    .O_hpram_ck(hck),.O_hpram_ck_n(hck_n),
    .IO_hpram_rwds(hrwds),.IO_hpram_dq(hdq),
    .O_hpram_reset_n(hrst_n),.O_hpram_cs_n(hcs_n),
    .dbg_nes_read_enable(1'b0),.dbg_ppu_frame_start(1'b0),
    .dbg_oam_dma_start(1'b0),.dbg_oam_dma_page(8'b0));

  always @(posedge user_clk) begin
    if (!reset && dut.gowin_bridge.cmd_en) begin
      if (dut.gowin_bridge.cmd) write_commands<=write_commands+1;
      else read_commands<=read_commands+1;
    end
  end

  task automatic transact(input logic [21:0] address,
                          input logic write_enable,
                          input logic [7:0] write_data,
                          input logic [7:0] expected,
                          input integer id);
    @(negedge user_clk);
    req_addr=address; req_we=write_enable; req_wdata=write_data; req=1;
    wait(ack===1'b1);
    if (!write_enable) begin
      if (req_rdata !== expected)
        $fatal(1,"read[%0d] @%06x=%02x expected %02x",id,address,req_rdata,expected);
      if (!req_word_mask[address[1:0]] ||
          req_word[address[1:0]*8 +: 8] !== expected)
        $fatal(1,"word response[%0d] @%06x word=%08x mask=%x expected=%02x",
               id,address,req_word,req_word_mask,expected);
    end
    @(negedge user_clk); req=0;
    wait(ack===1'b0);
    wait(dut.gowin_bridge.state==dut.gowin_bridge.IDLE);
    repeat(1) @(posedge user_clk);
  endtask

  initial begin
    integer idx, region, lane, address;
    repeat(8) @(posedge user_clk);
    raw_reset=0; reset=0;
    wait(calibrated);
    repeat(4) @(posedge user_clk);

    base[0]=0;
    base[1]=16;
    base[2]=32;
    base[3]=8176; // final complete 16-byte block in the test model

    // Write and then read every byte in four aligned 16-byte blocks. This
    // covers all four 32-bit beats and all byte lanes, plus first/final blocks.
    for (region=0; region<4; region=region+1) begin
      for (lane=0; lane<16; lane=lane+1) begin
        address=base[region]+lane;
        idx=(region*16)+lane;
        expected_mem[address]=8'((idx*8'h35)^(address*8'h17)^8'hA5);
        transact(address[21:0],1'b1,expected_mem[address],8'b0,idx);
      end
    end

    for (region=0; region<4; region=region+1) begin
      for (lane=0; lane<16; lane=lane+1) begin
        address=base[region]+lane;
        transact(address[21:0],1'b0,8'b0,expected_mem[address],64+(region*16)+lane);
      end
    end

    if (write_commands!=64 || read_commands!=64)
      $fatal(1,"command count mismatch: writes=%0d reads=%0d",write_commands,read_commands);
    if (dut.gowin_bridge.hyperram_i.write_beat_count!=256 || dut.gowin_bridge.hyperram_i.read_beat_count!=256)
      $fatal(1,"each command must transfer four beats: write beats=%0d read beats=%0d",
             dut.gowin_bridge.hyperram_i.write_beat_count,dut.gowin_bridge.hyperram_i.read_beat_count);
    $display("PASS: Burst16 aligned address, 4 beats, byte lanes, masks, ACK, and boundary data verified");
    $finish;
  end

  initial begin
    #20ms;
    $fatal(1,"Burst16 unit test timed out");
  end
endmodule
