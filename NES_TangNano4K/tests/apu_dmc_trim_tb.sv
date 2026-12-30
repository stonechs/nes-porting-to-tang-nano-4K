`timescale 1ns/1ps
module apu_dmc_trim_tb;
  reg clk=0, reset=1, mw=0, ack=0;
  always #5 clk=~clk;
  reg [4:0] addr=0;
  reg [7:0] data=0;
  wire [15:0] trimmed_sample, reference_sample, trimmed_addr, reference_addr;
  wire [7:0] trimmed_status, reference_status;
  wire trimmed_req, reference_req, trimmed_irq, reference_irq;
  APU #(.ENABLE_DMC(0)) trimmed(
    .clk(clk), .ce(1'b1), .reset(reset), .ADDR(addr), .DIN(data),
    .DOUT(trimmed_status), .MW(mw), .MR(1'b0), .audio_channels(5'b11111),
    .Sample(trimmed_sample), .DmaReq(trimmed_req), .DmaAck(ack),
    .DmaAddr(trimmed_addr), .DmaData(8'hA5), .odd_or_even(), .IRQ(trimmed_irq));
  APU #(.ENABLE_DMC(1)) reference_apu(
    .clk(clk), .ce(1'b1), .reset(reset), .ADDR(addr), .DIN(data),
    .DOUT(reference_status), .MW(mw), .MR(1'b0), .audio_channels(5'b01111),
    .Sample(reference_sample), .DmaReq(reference_req), .DmaAck(ack),
    .DmaAddr(reference_addr), .DmaData(8'hA5), .odd_or_even(), .IRQ(reference_irq));
  task write_reg(input [4:0] a, input [7:0] d);
    begin
      @(negedge clk); addr=a; data=d; mw=1;
      @(negedge clk); mw=0;
    end
  endtask
  reg [3:0] heard=0;
  integer cycles=0;
  always @(negedge clk) if (!reset) begin
    cycles=cycles+1;
    if (trimmed_req || trimmed_addr!=0 || trimmed.DmcIrq ||
        trimmed.DmcSample!=0 || trimmed_status[4] || trimmed_status[7])
      $fatal(1,"trimmed DMC active");
    if (trimmed_sample !== reference_sample) $fatal(1,"four-channel mix mismatch");
    if (trimmed.Sq1Sample!=0) heard[0]=1;
    if (trimmed.Sq2Sample!=0) heard[1]=1;
    if (trimmed.TriSample!=0 && trimmed.TriNonZero) heard[2]=1;
    if (trimmed.NoiSample!=0) heard[3]=1;
  end
  initial begin
    repeat(4) @(negedge clk);
    reset=0;
    write_reg(5'h15,8'h1F);
    write_reg(5'h00,8'hDF); write_reg(5'h02,8'h40); write_reg(5'h03,8'h08);
    write_reg(5'h04,8'h9F); write_reg(5'h06,8'h50); write_reg(5'h07,8'h08);
    write_reg(5'h08,8'hFF); write_reg(5'h0A,8'h40); write_reg(5'h0B,8'h08);
    write_reg(5'h0C,8'h1F); write_reg(5'h0E,8'h04); write_reg(5'h0F,8'h08);
    write_reg(5'h10,8'h80); write_reg(5'h11,8'h7F);
    write_reg(5'h12,8'h00); write_reg(5'h13,8'h00); write_reg(5'h15,8'h1F);
    wait(reference_req);
    if (reference_addr!=16'hC000) $fatal(1,"DMC reference address");
    @(negedge clk); ack=1;
    @(negedge clk); ack=0;
    if (!reference_apu.DmcIrq) $fatal(1,"DMC reference IRQ");
    repeat(35000) @(posedge clk);
    @(negedge clk);
    if (heard!=4'b1111) $fatal(1,"missing four-channel activity %b",heard);
    $display("PASS: DMC trimmed, DMA/IRQ inactive, four voices and mixer match (%0d cycles)",cycles);
    $finish;
  end
  initial begin #1000000; $fatal(1,"APU test timeout"); end
endmodule
