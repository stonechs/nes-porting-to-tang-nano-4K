`timescale 1ns/1ps
module apu_slots_tb;
  GSR GSR(.GSRI(1'b1));
  reg user_clk=0, init=1, reset=1, mw=0, mr=0;
  always #6.667 user_clk=!user_clk;
  wire clk, ram_clk, slot, shared_ce;
  wire [31:0] state_hi, state_next;
  wire [1:0] state_addr;
  wire state_we, state_clear;
  NESClockGen clocks(user_clk,init,reset,clk,,,ram_clk,slot,shared_ce);
  reg [1:0] phase=0;
  always @(posedge clk) phase <= reset || phase==2 ? 0 : phase+1'b1;
  wire ce=phase==2;
  reg [4:0] addr=0;
  reg [7:0] data=0;
  wire [7:0] status, gold_status;
  wire [15:0] sample, reference, mix;
  wire [6:0] index;
  wire irq, ref_irq, parity, ref_parity;
  APU #(.ENABLE_DMC(0),.EXTERNAL_TND(1)) dut(clk,ce,reset,addr,data,status,mw,mr,5'hf,
    sample,,1'b0,,8'b0,parity,irq,index,mix,ram_clk,slot,
    state_hi,state_next,state_addr,state_we,state_clear);
  APU #(.ENABLE_DMC(0)) gold(clk,ce,reset,addr,data,gold_status,mw,mr,5'hf,
    reference,,1'b0,,8'b0,ref_parity,ref_irq,,16'b0,ram_clk,slot,32'd0,,,,);
  wire [15:0] decoded;
  reg [7:0] opcode=0;
  wire [37:0] code;
  MicroCodeTable #(.USE_LOGIC_DECODE(1)) ref_decode(clk,1'b1,reset,opcode,3'd1,code);
  wire [7:0] oam_dout;
  OamTndRam store(.clk(clk),.ram_clk(ram_clk),.oam_slot(slot),
    .oam_addr(data[4:0]),.oam_we(mw),.oam_din(data),.oam_dout(oam_dout),
    .tnd_index(index),.tnd_value(mix),.opcode(opcode),.opcode_slot(phase==0),
    .decoded(decoded),.user_clk(user_clk),.shared_ce(shared_ce),
    .state_hi(state_hi),.state_next(state_next),.state_addr(state_addr),
    .state_we(state_we),.state_clear(state_clear));
  reg [7:0] oam_ref [0:31];
  reg [31:0] written=0;
  always @(posedge clk) if (mw) begin
    oam_ref[data[4:0]] <= data;
    written[data[4:0]] <= 1;
  end
  reg [4:0] read_oam_addr;
  always @(posedge ram_clk) if (slot) read_oam_addr <= data[4:0];
  always @(negedge clk) begin
    #1;
    if (!reset && written[read_oam_addr] && oam_dout !== oam_ref[read_oam_addr])
      $fatal(1,"secondary OAM %h got %h expected %h",read_oam_addr,oam_dout,oam_ref[read_oam_addr]);
  end
  always @(posedge user_clk) if (shared_ce && store.wr && !reset)
    if (store.read_row == store.write_row) $fatal(1,"SDPB collision");
  always @(posedge clk) if (!reset && phase==0) begin
    #1;
    if (decoded !== {code[37:28],code[26:24],code[21:19]} || code[8] !== 0)
      $fatal(1,"opcode %h, got %h expected %h, MW=%b",opcode,decoded,
             {code[37:28],code[26:24],code[21:19]},code[8]);
    opcode=opcode+1'b1;
  end
  integer count=0, events=0, since_reset=0;
  always @(posedge clk)
    if (reset) since_reset <= 0;
    else if (ce) since_reset <= since_reset + 1;
  reg [15:0] prev_channels,prev_pcm;
  reg [31:0] random_word=32'ha319387b;
  always @(posedge clk) if (ce && !reset) begin
    if ({status,irq,parity} !== {gold_status,ref_irq,ref_parity})
      $fatal(1,"status %h vs %h at %0d",status,gold_status,count);
    if (since_reset>0 && {dut.Sq1Sample,dut.Sq2Sample,dut.TriSample,dut.NoiSample} !== prev_channels)
      $fatal(1,"audio tick %d got %h vs %h",count,
           {dut.Sq1Sample,dut.Sq2Sample,dut.TriSample,dut.NoiSample},prev_channels);
    prev_channels={gold.Sq1Sample,gold.Sq2Sample,gold.TriSample,gold.NoiSample};
    if (gold.ClkL) events=events+1;
    count=count+1;
    #1;
    if (since_reset>1 && (sample!==prev_pcm || ^sample===1'bx))
      $fatal(1,"mix %d got %h vs %h",count,sample,prev_pcm);
    prev_pcm=reference;
  end
  initial begin
    #100; init=0; repeat(5) @(negedge clk); reset=0;
    repeat(100000) begin
      // Interrupt a channel update, retaining the old physical RAM.
      if (count==32768) begin
        mw=0; mr=0; reset=1;
        repeat(5) @(negedge clk);
        reset=0;
      end
      while (!ce) @(negedge clk);
      random_word={random_word[30:0],^(random_word & 32'h80200003)};
      mw=random_word[2:0]==0; mr=!mw;
      addr=random_word[12:8]; data=random_word[31:24];
      if (count%128==0) begin addr=21; data=15; mw=1; mr=0; end
      if (count<40000 && addr==23) mw=0;
      @(negedge clk);
    end
    if (events<2 || count!=100000) $fatal(1,"coverage");
    if (written !== 32'hffffffff) $fatal(1,"OAM address coverage");
    $display("PASS %d APU ticks, %d half frames, four channels, status, IRQ, mixed PCM",count,events);
    $finish;
  end
endmodule
