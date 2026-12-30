`timescale 1ns/1ps
module apu_timer_regression_tb;
  reg clk=0, reset=1, ce=1;
  always #5 clk=~clk;
  reg [1:0] addr=0;
  reg [7:0] din=0;
  reg mw1=0,mw2=0,mwn=0;
  wire [3:0] s1,s2,sn;
  wire [10:0] period1,period2;
  wire [2:0] shift1,shift2;
  wire neg1,neg2;
  wire [11:0] target1,target2;
  PulseSweep sweep(clk,reset,period1,period2,shift1,shift2,neg1,neg2,target1,target2);
  SquareChan p1(.clk(clk),.ce(ce),.reset(reset),.Addr(addr),
    .DIN(din),.MW(mw1),.LenCtr_Clock(1'b0),.Env_Clock(1'b0),
    .Enabled(1'b1),.LenCtr_In(8'd10),.Sample(s1),.IsNonZero(),
    .Period(period1),.SweepShift(shift1),.SweepNegate(neg1),.NewSweepPeriod(target1));
  SquareChan p2(.clk(clk),.ce(ce),.reset(reset),.Addr(addr),
    .DIN(din),.MW(mw2),.LenCtr_Clock(1'b0),.Env_Clock(1'b0),
    .Enabled(1'b1),.LenCtr_In(8'd10),.Sample(s2),.IsNonZero(),
    .Period(period2),.SweepShift(shift2),.SweepNegate(neg2),.NewSweepPeriod(target2));
  NoiseChan noise(.clk(clk),.ce(ce),.reset(reset),.Addr(addr),
    .DIN(din),.MW(mwn),.LenCtr_Clock(1'b0),.Env_Clock(1'b0),
    .Enabled(1'b1),.LenCtr_In(8'd10),.Sample(sn),.IsNonZero());
  task automatic wr(input integer channel,input [1:0] a,input [7:0] d);
    @(negedge clk); addr=a; din=d;
    mw1=channel==1; mw2=channel==2; mwn=channel==3;
    @(negedge clk); mw1=0; mw2=0; mwn=0;
  endtask
  task automatic check_pulse(input bit second,input integer expected);
    reg [2:0] prev;
    integer cycles,edges;
    begin
      prev=second?p2.SeqPos:p1.SeqPos; cycles=0; edges=0;
      while(edges<3) begin
        @(negedge clk); cycles=cycles+1;
        if((second?p2.SeqPos:p1.SeqPos)!=prev) begin
          if(edges!=0 && cycles!=expected)
            $fatal(1,"Pulse %0d interval %0d expected %0d",second+1,cycles,expected);
          prev=second?p2.SeqPos:p1.SeqPos; cycles=0; edges=edges+1;
        end
        if(cycles>expected+5000) $fatal(1,"Pulse timer timeout");
      end
    end
  endtask
  function automatic integer noise_period(input integer index);
    case(index)
      0:noise_period=4; 1:noise_period=8; 2:noise_period=16; 3:noise_period=32;
      4:noise_period=64; 5:noise_period=96; 6:noise_period=128; 7:noise_period=160;
      8:noise_period=202; 9:noise_period=254; 10:noise_period=380; 11:noise_period=508;
      12:noise_period=762; 13:noise_period=1016; 14:noise_period=2034; 15:noise_period=4068;
    endcase
  endfunction
  task automatic check_noise(input integer expected,input bit short_mode);
    integer cycles,edges;
    reg [14:0] old_shift, next_shift;
    begin
      cycles=0; edges=0;
      while(edges<3) begin
        @(negedge clk); cycles=cycles+1;
        if(noise.TimerCtr==0) begin
          if(edges!=0 && cycles!=expected)
            $fatal(1,"Noise interval %0d expected %0d",cycles,expected);
          old_shift=noise.Shift;
          next_shift={old_shift[0] ^ (short_mode?old_shift[6]:old_shift[1]),old_shift[14:1]};
          @(posedge clk); #1;
          if(noise.Shift!==next_shift) $fatal(1,"Noise feedback mismatch");
          edges=edges+1; cycles=0;
        end
        if(cycles>expected+5) $fatal(1,"Noise timer timeout");
      end
    end
  endtask
  integer i;
  initial begin
    repeat(3) @(negedge clk); reset=0;
    wr(1,0,8'hff); wr(2,0,8'hff);
    wr(1,1,8'h08); wr(2,1,8'h08); // negate sweep avoids target overflow
    wr(1,2,64); wr(1,3,0);
    wr(2,2,128); wr(2,3,0);
    check_pulse(0,130); check_pulse(1,258);
    wr(1,2,7); #1;
    if(p1.ValidFreq || s1!=0) $fatal(1,"Timer 7 must be muted");
    wr(1,2,8); #1;
    if(!p1.ValidFreq) $fatal(1,"Timer 8 must be valid");
    check_pulse(0,18);
    // Positive sweep target overflow mutes even with sweep disabled.
    wr(1,2,0); wr(1,3,4); wr(1,1,0); #1;
    if(p1.ValidFreq || s1!=0) $fatal(1,"Sweep overflow must mute");
    wr(1,1,8); #1;
    if(!p1.ValidFreq) $fatal(1,"Negate sweep should be valid");
    wr(3,0,8'h3f); wr(3,3,0);
    for(i=0;i<16;i=i+1) begin
      wr(3,2,i[7:0]); check_noise(noise_period(i),0);
      wr(3,2,8'h80 | i[7:0]); check_noise(noise_period(i),1);
    end
    $display("PASS: pulse timer, mute boundaries, sweep overflow and all noise periods");
    $finish;
  end
  initial begin #2000000; $fatal(1,"APU timer test timeout"); end
endmodule
