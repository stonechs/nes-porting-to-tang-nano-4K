`timescale 1ns/1ps
module apu_equivalence_tb;
  reg clk=0, ce=1, reset=1, mw=0, mr=0;
  reg [4:0] addr=0;
  reg [7:0] data=0;
  wire [7:0] status, ref_status;
  wire [15:0] pcm, ref_pcm;
  wire parity, ref_parity, irq, ref_irq;
  APU #(.ENABLE_DMC(0)) dut(clk,ce,reset,addr,data,status,mw,mr,5'h0f,
    pcm,,1'b0,,8'h00,parity,irq);
  reference_APU #(.ENABLE_DMC(0)) gold(clk,ce,reset,addr,data,ref_status,mw,mr,5'h0f,
    ref_pcm,,1'b0,,8'h00,ref_parity,ref_irq);

  integer ticks=0, quarter=0, half=0, irq_edges=0;
  reg last_irq=0;
  task automatic tick;
    begin
      // Check the mixer inputs and sweep targets immediately before
      // the rising edge where the mixer and channel registers use them.
      #4;
      if (!reset && {dut.Sq1Sample,dut.Sq2Sample,dut.Sq1.ValidFreq,dut.Sq2.ValidFreq,
                     dut.Sq1.NewSweepPeriod[10:0],dut.Sq2.NewSweepPeriod[10:0]} !==
                    {gold.Sq1Sample,gold.Sq2Sample,gold.Sq1.ValidFreq,gold.Sq2.ValidFreq,
                     gold.Sq1.NewSweepPeriod[10:0],gold.Sq2.NewSweepPeriod[10:0]})
        $fatal(1,"Pulse target/sample mismatch tick=%0d periods=%d/%d shift=%d/%d",
               ticks,gold.Sq1.Period,gold.Sq2.Period,gold.Sq1.SweepShift,gold.Sq2.SweepShift);
      #1 clk=1; #1;
      ticks=ticks+1;
      if ({status,pcm,parity,irq,dut.ClkE,dut.ClkL,dut.Noi.Shift,
           dut.Sq1.Period,dut.Sq2.Period,dut.TriSample,dut.NoiSample} !==
          {ref_status,ref_pcm,ref_parity,ref_irq,gold.ClkE,gold.ClkL,gold.Noi.Shift,
           gold.Sq1.Period,gold.Sq2.Period,gold.TriSample,gold.NoiSample})
        $fatal(1,"APU mismatch tick=%0d phase=%0d status=%h/%h pcm=%h/%h irq=%b/%b",
          ticks,gold.Cycles,status,ref_status,pcm,ref_pcm,irq,ref_irq);
      if (ce && dut.ClkE) quarter=quarter+1;
      if (ce && dut.ClkL) half=half+1;
      if (irq && !last_irq) irq_edges=irq_edges+1;
      last_irq=irq;
      #4 clk=0;
    end
  endtask
  task automatic wr(input [4:0] a, input [7:0] d);
    begin addr=a; data=d; mw=1; tick(); mw=0; end
  endtask

  // Race $4017 with each event. The baseline counts enables, so
  // schedule from its binary phase rather than the DUT encoding.
  task automatic race_event(input integer phase, input bit five_step);
    begin
      reset=1; tick(); reset=0;
      if (five_step) wr(5'h17,8'h80);
      repeat(phase - gold.Cycles) tick();
      ce=0; tick(); ce=1;
      wr(5'h17, five_step ? 8'h00 : 8'h80);
      repeat(5) tick();
    end
  endtask
  // Cover both channels simultaneously, with different periods, shifts
  // and directions. Every channel sees all 2048 x 8 x 2 combinations.
  task automatic sweep_matrix;
    integer k;
    reg [10:0] a,b;
    reg [3:0] mode;
    begin
      ce=1; mr=0; mw=0;
      for (k=0;k<32768;k=k+1) begin
        a=k[10:0]; b=~a; mode=k[14:11];
        reset=1; tick(); reset=0;
        wr(5'h15,3); wr(0,8'hdf); wr(4,8'hdb); tick();
        wr(1,{4'h8,mode}); wr(5,{4'h8,mode ^ {k[0],3'b111}});
        wr(2,a[7:0]); wr(6,b[7:0]);
        wr(3,{5'd1,a[10:8]}); wr(7,{5'd1,b[10:8]});
        wr(5'h17,8'h80);
        if (!gold.ClkL) $fatal(1,"half-frame not armed");
        // Pause, then race both channels' sweep with a CPU write.
        ce=0; tick(); tick(); ce=1;
        wr({2'b00,k[2:0]},k[10:3]);
        tick();
      end
    end
  endtask
  integer i,j;
  reg [31:0] rnd=32'h2a031120;
  initial begin
    repeat(3) tick();
    reset=0;
    wr(5'h15,15);
    wr(0,8'hdf); wr(2,64); wr(3,8);
    wr(4,8'h9b); wr(6,80); wr(7,8);
    wr(8,8'h7f); wr(10,50); wr(11,8);
    wr(12,8'h1d); wr(14,4); wr(15,8);
    // Free-running four-step and five-step modes including wrap and IRQ.
    repeat(60000) tick();
    if (!irq) $fatal(1,"missing frame IRQ");
    addr=5'h15; mr=1; tick(); mr=0;
    if (irq) $fatal(1,"frame IRQ did not clear");
    wr(5'h17,8'h80);
    repeat(75000) tick();
    if (irq) $fatal(1,"unexpected five-step IRQ");

    // Force half-frame clocks on both parities to drain every length value.
    for(i=0;i<32;i=i+1) begin
      wr(3,{i[4:0],3'b000}); wr(7,{i[4:0],3'b000});
      wr(11,{i[4:0],3'b000}); wr(15,{i[4:0],3'b000});
      if (status[3:0]!=15) $fatal(1,"length load %0d",i);
      repeat(520) wr(5'h17,8'h80);
      repeat(3) tick();
      if (status[3:0]!=0) $fatal(1,"length expiry %0d",i);
    end

    for (i=-1; i<=1; i=i+1) begin
      race_event(7457+i,0);
      race_event(14913+i,0);
      race_event(22371+i,0);
      race_event(29829+i,0);
      race_event(37281+i,1);
    end
    // Vary CE, writes and reads. Include reset during activity and long
    // intervals without $4017 writes so the frame sequencer advances.
    for(j=0;j<400000;j=j+1) begin
      rnd=rnd^(rnd<<13); rnd=rnd^(rnd>>17); rnd=rnd^(rnd<<5);
      reset=(j==173001);
      ce=(rnd[1:0]!=0);
      addr=rnd[6:2]; data=rnd[15:8];
      mw=(rnd[19:16]==0) && (addr!=23 || j<100000);
      mr=!mw && rnd[20];
      tick();
    end
    if (quarter<16 || half<8 || irq_edges<2) $fatal(1,"insufficient coverage");
    sweep_matrix();
    $display("PASS: APU baseline sweep=32768/channel ticks=%0d quarter=%0d half=%0d IRQ rises=%0d lengths=32",
             ticks,quarter,half,irq_edges);
    $finish;
  end
endmodule
