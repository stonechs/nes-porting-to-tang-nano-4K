`timescale 1ns/1ps

module hyperram_prg_cache_tb;
  logic ref_clk=0, memory_clk=0, reset=1, pll_lock=1;
  always #18.518519 ref_clk=~ref_clk;
  always #3.144654 memory_clk=~memory_clk;

  wire user_clk, calibrated, ack;
  logic req=0, req_we=0;
  logic [21:0] req_addr=0;
  logic [7:0] req_wdata=0;
  wire [7:0] req_rdata;
  wire [31:0] req_word;
  wire [3:0] req_word_mask;
  wire [0:0] hck,hck_n,hrst_n,hcs_n;
  tri [0:0] hrwds;
  tri [7:0] hdq;
  integer commands=0, read_requests=0, cache_hits=0;

  NES4KMemoryController dut(
    .clk(user_clk), .ref_clk(ref_clk), .cycle(9'b0),
    .read_cpu(1'b0), .read_ppu(1'b0), .write_ppu(1'b0),
    .addr_ppu(24'b0), .din_ppu(8'b0), .dout_cpu(), .dout_ppu(),
    .cart_cpu_addr(24'b0), .cart_cpu_din(8'b0), .cart_cpu_we(1'b0),
    .cart_cpu_req(req), .reset(reset), .raw_reset(reset), .clk_dram(memory_clk),
    .pll_lock(pll_lock), .cart_cpu_req_addr(req_addr), .cart_cpu_req_data(req_wdata),
    .cart_cpu_req_we(req_we), .cart_cpu_ack(ack), .cart_cpu_req_rdata(req_rdata),
    .loader_chr_we(1'b0), .loader_chr_re(1'b0), .loader_chr_addr(13'b0),
    .loader_chr_wdata(8'b0), .loader_chr_rdata(), .ps_calib(calibrated),
    .clk_mctr(user_clk), .O_hpram_ck(hck), .O_hpram_ck_n(hck_n),
    .IO_hpram_rwds(hrwds), .IO_hpram_dq(hdq), .O_hpram_reset_n(hrst_n),
    .O_hpram_cs_n(hcs_n), .cart_cpu_req_word(req_word),
    .cart_cpu_req_word_mask(req_word_mask)
  );

  always @(posedge user_clk) begin
    if (!reset && dut.cmd_en_r) commands <= commands+1;
    if (!reset && req && !req_we && dut.req_sync && !ack &&
        dut.state==dut.IDLE && dut.prg_cache_valid &&
        dut.prg_cache_tag==req_addr[21:1]) cache_hits <= cache_hits+1;
  end

  task automatic transact(input logic [21:0] address,
                          input logic write_enable,
                          input logic [7:0] write_data,
                          input logic [7:0] expected,
                          input integer id);
    @(negedge user_clk);
    req_addr=address; req_we=write_enable; req_wdata=write_data; req=1;
    wait(ack===1'b1);
    if (!write_enable && req_rdata !== expected)
      $fatal(1,"read[%0d] @%06x=%02x expected %02x",id,address,req_rdata,expected);
    if (!write_enable && (!req_word_mask[address[1:0]] ||
        req_word[address[1:0]*8 +: 8] !== expected))
      $fatal(1,"word response[%0d] @%06x word=%08x mask=%x expected byte=%02x",
             id,address,req_word,req_word_mask,expected);
    @(negedge user_clk); req=0;
    wait(ack===1'b0);
  endtask

  initial begin
    repeat (8) @(posedge user_clk);
    @(negedge user_clk); reset=0;
    wait(calibrated);
    for (integer i=0;i<64;i++) begin
      transact(22'h000100 | i[5:0],1'b0,8'b0,8'(i^8'h5a),i);
    end
    if (commands != 32)
      $fatal(1,"expected 32 physical reads for 32 cached halfwords; got %0d",commands);
    if (cache_hits < 32)
      $fatal(1,"expected at least 32 local halfword cache hits, got %0d",cache_hits);
    transact(22'h000101,1'b1,8'hc3,8'b0,64);
    transact(22'h000101,1'b0,8'b0,8'hc3,65);
    if (commands != 34)
      $fatal(1,"write should invalidate cache and force read miss; commands=%0d",commands);
    $display("PASS: 64 sequential PRG reads used 32 HyperRAM bursts and %0d halfword cache hits; write invalidation verified",cache_hits);
    $finish;
  end

  initial begin
    #20ms;
    $fatal(1,"timeout waiting for HyperRAM requests");
  end
endmodule
