`timescale 1ns/1ps
module apu_rom_tb;
  reg user_clk=0, divider_reset=1;
  always #6.667 user_clk=~user_clk;
  wire clk, ram_clk, oam_slot;
  NESClockGen divider(.user_clk(user_clk), .divider_reset(divider_reset),
    .reset_request(1'b0), .ppu_clk(clk), .run_nes(), .reset_nes(),
    .ram_clk(ram_clk), .oam_slot(oam_slot));
  reg [7:0] a=0, b=0;
  wire [15:0] actual, compact, expected;
  ApuLookupTable dut(clk,a,b,actual);
  ApuLookupTable #(.FOUR_CHANNEL(1)) four_channel(clk,a,b,compact);
  ApuLookupTableReference reference_lut(clk,a,b,expected);
  wire [15:0] pulse, tnd;
  wire [15:0] mixed = pulse + tnd;
  ApuLookupTable #(.FOUR_CHANNEL(1), .PULSE_ONLY(1)) pulse_rom(clk,a,b,pulse);
  reg [4:0] addr=0;
  reg [7:0] din=0;
  reg we=0;
  wire [7:0] dout;
  // After sweeping the lookup tables, compare two live APUs while the
  // same memory keeps accepting sprite writes.
  reg live=0;
  reg [4:0] cpu_addr=0;
  reg [7:0] cpu_data=0;
  reg cpu_write=0;
  wire [6:0] live_index;
  wire [15:0] sample_local, sample_shared;
  APU #(.ENABLE_DMC(0), .EXTERNAL_TND(1)) live_shared(
    .clk(clk), .ce(1'b1), .reset(!live), .ADDR(cpu_addr), .DIN(cpu_data),
    .DOUT(), .MW(cpu_write), .MR(1'b0), .audio_channels(5'b01111),
    .Sample(sample_shared), .DmaReq(), .DmaAck(1'b0), .DmaAddr(), .DmaData(8'd0),
    .odd_or_even(), .IRQ(), .tnd_index(live_index), .tnd_value(tnd));
  APU #(.ENABLE_DMC(0)) live_local(
    .clk(clk), .ce(1'b1), .reset(!live), .ADDR(cpu_addr), .DIN(cpu_data),
    .DOUT(), .MW(cpu_write), .MR(1'b0), .audio_channels(5'b01111),
    .Sample(sample_local), .DmaReq(), .DmaAck(1'b0), .DmaAddr(), .DmaData(8'd0),
    .odd_or_even(), .IRQ(), .tnd_index(), .tnd_value(16'd0));
  task automatic wr(input [4:0] a_in, input [7:0] d_in);
    @(negedge clk); cpu_addr=a_in; cpu_data=d_in; cpu_write=1;
    @(negedge clk); cpu_write=0;
  endtask
  OamTndRam shared_ram(.clk(clk), .ram_clk(ram_clk), .oam_slot(oam_slot),
    .oam_addr(addr), .oam_we(we), .oam_din(din), .oam_dout(dout),
    .tnd_index(live ? live_index : b[6:0]), .tnd_value(tnd));
  reg [7:0] shadow[0:31];
  integer i,j,n,changes;
  reg [15:0] prev_sample;
  initial begin
    repeat (4) @(negedge user_clk);
    divider_reset=0;
    @(posedge clk); #1;
    for(i=0;i<=30;i=i+1)
      for(j=0;j<=202;j=j+1) begin
        // PPU addresses and channel outputs change just after the rising edge.
        n=i*203+j;
        a=i[7:0]; b=j[7:0];
        if(n<32) addr=n[4:0];
        else if(n%3!=0) addr=5'(n*13+i);
        we=(n<32 || n%5!=0);
        din=8'(n*29+i);
        @(negedge clk); #1;
        if(n>=32 && dout!==shadow[addr])
          $fatal(1,"OAM mismatch n=%0d addr=%0d got=%h expected=%h",n,addr,dout,shadow[addr]);
        @(posedge clk); #1;
        if(we) shadow[addr]=din;
        if(actual !== expected || (j<=75 && (compact !== expected || mixed !== expected)))
          $fatal(1,"a=%0d b=%0d actual=%h compact=%h mixed=%h expected=%h",a,b,actual,compact,mixed,expected);
      end
    $display("PASS: 6293 full, 2356 shared and local four-channel mixes, 6261 OAM comparisons");
    live=1;
    wr(5'h15,8'h0F);
    wr(5'h00,8'hDF); wr(5'h02,8'h40); wr(5'h03,8'h08);
    wr(5'h04,8'h9F); wr(5'h06,8'h50); wr(5'h07,8'h08);
    wr(5'h08,8'hFF); wr(5'h0A,8'h40); wr(5'h0B,8'h08);
    wr(5'h0C,8'h1F); wr(5'h0E,8'h04); wr(5'h0F,8'h08);
    changes=0; prev_sample=0;
    for(n=0;n<35000;n=n+1) begin
      @(posedge clk); #1;
      we=1; addr=n[4:0]; din=n[7:0];
      if(sample_local !== sample_shared || live_index>75)
        $fatal(1,"shared APU n=%0d local=%h shared=%h index=%0d",n,sample_local,sample_shared,live_index);
      if(prev_sample!=sample_shared) changes=changes+1;
      prev_sample=sample_shared;
    end
    if(changes<100) $fatal(1,"insufficient live sample changes");
    $display("PASS: 35000 live APU samples with OAM writes, %0d changes",changes);
    $finish;
  end
endmodule
