`timescale 1ns/1ps
module hyperram_bist_top(
 input wire clk27M,
 output wire [0:0] O_hpram_ck, output wire [0:0] O_hpram_ck_n,
 inout wire [0:0] IO_hpram_rwds, inout wire [7:0] IO_hpram_dq,
 output wire [0:0] O_hpram_reset_n, output wire [0:0] O_hpram_cs_n
);
 wire phy, lock;
 GW_PLLVR cpuclk(.clkin(clk27M), .clkout(phy), .lock(lock));
 reg sys=0;
 always @(posedge phy or negedge lock) if (!lock) sys<=0; else sys<=~sys;
 wire req, we, wide, ack, ready;
 wire [21:0] addr;
 wire [7:0] data, status;
 wire [31:0] wdata, rword;
 hyperram_bist_engine test_engine(.clk(sys), .reset(!lock), .ready(ready),
  .req(req), .addr(addr), .data(data), .we(we), .wide(wide), .wdata(wdata),
  .ack(ack), .rword(rword), .status(status));
 hyperram_safe_bridge ram(.clk_dram(phy), .sys_clk(sys), .raw_reset(!lock), .pll_lock(lock),
  .req(req), .req_addr(addr), .req_data(data), .req_we(we), .req_wide(wide), .req_wdata(wdata),
  .ack(ack), .rdata(), .rword(rword), .rmask(), .init_done(ready), .user_clk(),
  .ck(O_hpram_ck), .ck_n(O_hpram_ck_n), .rwds(IO_hpram_rwds), .dq(IO_hpram_dq),
  .reset_n(O_hpram_reset_n), .cs_n(O_hpram_cs_n));


 // Keep the JTAG primitive even though its only consumer is the TAP itself.
 wire tck,tdi,cap,sel2;
 wire tdo /* synthesis syn_keep=1 */;
 reg [7:0] status_meta=0, status_sync=0, shift_q=0;
 reg cap_d=0;
 wire [7:0] encoded = status ^ 8'h5a;
 wire capture_start = cap && !cap_d;
 always @(posedge tck) begin
  status_meta<=encoded;
  status_sync<=status_meta;
  cap_d<=cap;
  if (sel2 && cap) begin
   if (capture_start) shift_q<={1'b0,status_sync[7:1]};
   else shift_q<={tdi,shift_q[7:1]};
  end
 end
 assign tdo=sel2 && capture_start ? status_sync[0] : shift_q[0];
 GW_JTAG tap(
  .tck_pad_i(1'b0), .tms_pad_i(1'b0), .tdi_pad_i(1'b0), .tdo_pad_o(),
  .tck_o(tck), .tdi_o(tdi), .test_logic_reset_o(), .run_test_idle_er1_o(),
  .run_test_idle_er2_o(), .shift_dr_capture_dr_o(cap), .pause_dr_o(),
  .update_dr_o(), .enable_er1_o(), .enable_er2_o(sel2),
  .tdo_er1_i(1'b0), .tdo_er2_i(tdo)
 ) /* synthesis syn_noprune=1 */;
endmodule
