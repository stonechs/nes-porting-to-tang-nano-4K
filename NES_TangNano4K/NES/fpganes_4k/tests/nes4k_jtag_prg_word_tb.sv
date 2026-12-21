`timescale 1ns/1ps
module nes4k_jtag_prg_word_tb;
 reg clk=0, reset=1, cyc=0, we=0;
 always #93.333333 clk=~clk;
 reg [31:0] addr=0, data=0;
 wire [31:0] rd, pd;
 wire ack, err, req, pwe;
 wire [21:0] pa;
 reg pack=0;
 reg [31:0] prd=0;
 reg [31:0] mem[0:16383];
 integer transactions=0, delay_count=0;
 NES4KJtagRomBridge #(.ENABLE_DIAGNOSTICS(0)) dut(
  .clk(clk), .reset(reset), .wb_cyc(cyc), .wb_we(we), .wb_addr(addr),
  .wb_wdata(data), .wb_rdata(rd), .wb_ack(ack), .wb_error(err),
  .prg_req(req), .prg_addr(pa), .prg_wdata(pd), .prg_we(pwe),
  .prg_ack_async(pack), .prg_rdata_async(prd), .chr_rdata(8'd0),
  .chr_we(), .chr_re(), .chr_addr(), .chr_wdata(), .mapper_flags(), .rom_valid(),
  .probe_sample_count(8'd0), .probe_first_ready_count(8'd0),
  .probe_missed_opportunities(8'd0), .probe_ack_min_ticks(8'd0),
  .probe_ack_max_ticks(8'd0), .probe_ack_sum_ticks(16'd0),
  .diag_cpu_pc(16'd0), .diag_cpu_addr(16'd0), .diag_scanline(9'd0),
  .diag_cycle(9'd0), .diag_ppumask(8'd0), .diag_render_enable(2'd0),
  .diag_cpu_commit(15'd0), .diag_sprite_pixel_count(16'd0), .diag_runtime_flags(6'd0));
 always @(posedge clk) begin
  if (reset) begin pack<=0; delay_count<=0; end
  else if (!req) begin pack<=0; delay_count<=0; end
  else if (!pack) begin
   if (delay_count==3) begin
    if (pa[1:0]!=0) $fatal(1,"unaligned PRG request");
    if (pwe) mem[pa[15:2]]<=pd;
    else prd<=mem[pa[15:2]];
    pack<=1; transactions<=transactions+1;
   end else delay_count<=delay_count+1;
  end
 end
 task access_word(input wr, input [31:0] a, input [31:0] d, input [31:0] expected);
 integer before_count, timeout;
 begin
  before_count=transactions;
  @(negedge clk); addr=a; data=d; we=wr; cyc=1;
  timeout=0;
  while (!ack && !err && timeout<100) begin @(negedge clk); timeout=timeout+1; end
  if (!ack || err) $fatal(1,"WB failure addr=%h",a);
  if (transactions!=before_count+1) $fatal(1,"expected one PRG transaction");
  if (!wr && rd!==expected) $fatal(1,"read %h got %h expected %h",a,rd,expected);
  cyc=0; we=0;
  repeat(3) @(negedge clk);
 end
 endtask
 initial begin
  repeat(3) @(negedge clk); reset=0;
  access_word(1,0,32'h78563412,0);
  access_word(1,32'hfffc,32'ha5c35a96,0);
  access_word(0,0,0,32'h78563412);
  access_word(0,32'hfffc,0,32'ha5c35a96);
  $display("PASS JTAG PRG word read/write, one request per word"); $finish;
 end
 initial begin #1000000; $fatal(1,"timeout"); end
endmodule
