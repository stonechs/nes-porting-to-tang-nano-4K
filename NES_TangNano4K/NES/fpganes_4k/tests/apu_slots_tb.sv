`timescale 1ns/1ps
module apu_slots_tb;
  GSR GSR(.GSRI(1'b1));
  reg user_clk=0, init=1, reset=1, mw=0, mr=0;
  always #6.667 user_clk=!user_clk;
  wire clk, ram_clk, slot;
  NESClockGen clocks(user_clk,init,reset,clk,,,ram_clk,slot);
  reg [1:0] phase=0;
  always @(posedge clk) phase <= reset || phase==2 ? 0 : phase+1'b1;
  wire ce=phase==2;
  reg [4:0] addr=0;
  reg [7:0] data=0;
  wire [7:0] status, gold_status;
  wire [15:0] sample, reference, mix;
  wire [8:0] index;
  wire irq, ref_irq, parity, ref_parity;
  APU #(.ENABLE_DMC(0),.EXTERNAL_TND(1)) dut(clk,ce,reset,addr,data,status,mw,mr,5'hf,
    sample,,1'b0,,8'b0,parity,irq,index,mix,ram_clk,slot);
  APU #(.ENABLE_DMC(0)) gold(clk,ce,reset,addr,data,gold_status,mw,mr,5'hf,
    reference,,1'b0,,8'b0,ref_parity,ref_irq,,16'b0,ram_clk,slot);
  wire [15:0] decoded;
  reg [7:0] opcode=0;
  wire [37:0] code;
  MicroCodeTable #(.USE_LOGIC_DECODE(1)) ref_decode(clk,1'b1,reset,opcode,3'd1,code);
  OamTndRam store(clk,ram_clk,slot,data[4:0],mw,data,,index,mix,opcode,phase==0,decoded);
  always @(posedge clk) if (!reset && phase==0) begin
    #1;
    if (decoded !== {code[37:28],code[26:24],code[21:19]} || code[8] !== 0)
      $fatal(1,"opcode %h, got %h expected %h, MW=%b",opcode,decoded,
             {code[37:28],code[26:24],code[21:19]},code[8]);
    opcode=opcode+1'b1;
  end
  // Read all 512 expanded words through the primitive, including both
  // sides of the address boundary. Isolate each term by zeroing its peer.
  reg [8:0] pair_addr = 0;
  wire [15:0] pair_mix, pair_reference;
  integer pair;
  wire [7:0] first = {4'd0,pair[7:4]};
  wire [7:0] second = {4'd0,pair[3:0]};
  wire [7:0] pulse_index = pair[8] ? first + second : 0;
  wire [7:0] tnd_index = pair[8] ? 0 : 3*first + 2*second;
  OamTndRam pair_store(clk,ram_clk,slot,5'd0,1'b0,8'd0,,pair_addr,pair_mix,8'd0,1'b0,);
  ApuLookupTableReference expected(clk,pulse_index,tnd_index,pair_reference);
  reg pairs_done = 0;
  initial begin
    wait (!reset);
    for (pair = 0; pair < 512; pair = pair+1) begin
      @(posedge clk); #1;
      pair_addr = {1'b1,pair[8] ? pair[7:0] : 8'd0};
      @(posedge clk); #1;
      pair_addr = {1'b0,pair[8] ? 8'd0 : pair[7:0]};
      @(posedge clk); #1;
      if (pair_mix !== pair_reference || ^pair_mix === 1'bx)
        $fatal(1,"pair %h got %h expected %h",pair,pair_mix,pair_reference);
    end
    pairs_done = 1;
    $display("PASS 512 expanded mixer words against original lookup");
  end

  integer count=0, events=0;
  reg [15:0] prev_channels,prev_pcm;
  reg [31:0] random_word=32'ha319387b;
  always @(posedge clk) if (ce && !reset) begin
    if ({status,irq,parity} !== {gold_status,ref_irq,ref_parity})
      $fatal(1,"status %h vs %h at %0d",status,gold_status,count);
    if (count>1 && {dut.Sq1Sample,dut.Sq2Sample,dut.TriSample,dut.NoiSample} !== prev_channels)
      $fatal(1,"audio tick %d got %h vs %h",count,
           {dut.Sq1Sample,dut.Sq2Sample,dut.TriSample,dut.NoiSample},prev_channels);
    prev_channels={gold.Sq1Sample,gold.Sq2Sample,gold.TriSample,gold.NoiSample};
    if (gold.ClkL) events=events+1;
    count=count+1;
    #1;
    if (count>2 && (sample!==prev_pcm || ^sample===1'bx))
      $fatal(1,"mix %d got %h vs %h",count,sample,prev_pcm);
    prev_pcm=reference;
  end
  initial begin
    #100; init=0; repeat(5) @(negedge clk); reset=0;
    repeat(100000) begin
      while (!ce) @(negedge clk);
      random_word={random_word[30:0],^(random_word & 32'h80200003)};
      mw=random_word[2:0]==0; mr=!mw;
      addr=random_word[12:8]; data=random_word[31:24];
      if (count%128==0) begin addr=21; data=15; mw=1; mr=0; end
      if (count<40000 && addr==23) mw=0;
      @(negedge clk);
    end
    if (!pairs_done || events<2 || count!=100000) $fatal(1,"coverage");
    $display("PASS %d APU ticks, %d half frames, four channels, status, IRQ, mixed PCM",count,events);
    $finish;
  end
endmodule
