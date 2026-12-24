// Copyright (c) 2012-2013 Ludvig Strigeus
// This program is GPL Licensed. See COPYING for the full license.
 
module LenCtr_Lookup(input [4:0] X, output [7:0] Yout);
reg [6:0] Y;
always @*
begin
  case(X)
  0: Y = 7'h05;
  1: Y = 7'h7F;
  2: Y = 7'h0A;
  3: Y = 7'h01;
  4: Y = 7'h14;
  5: Y = 7'h02;
  6: Y = 7'h28;
  7: Y = 7'h03;
  8: Y = 7'h50;
  9: Y = 7'h04;
  10: Y = 7'h1E;
  11: Y = 7'h05;
  12: Y = 7'h07;
  13: Y = 7'h06;
  14: Y = 7'h0D;
  15: Y = 7'h07;
  16: Y = 7'h06;
  17: Y = 7'h08;
  18: Y = 7'h0C;
  19: Y = 7'h09;
  20: Y = 7'h18;
  21: Y = 7'h0A;
  22: Y = 7'h30;
  23: Y = 7'h0B;
  24: Y = 7'h60;
  25: Y = 7'h0C;
  26: Y = 7'h24;
  27: Y = 7'h0D;
  28: Y = 7'h08;
  29: Y = 7'h0E;
  30: Y = 7'h10;
  31: Y = 7'h0F;
  endcase
end
assign Yout = {Y, 1'b0};
endmodule

module PulseSweep(input clk, input reset,
                  input [10:0] period1, period2,
                  input [2:0] shift1, shift2,
                  input neg1, neg2,
                  output [11:0] target1, target2);
// Share the shifter and adder. A rising edge starts Pulse 1. The
// falling edge saves its target and selects Pulse 2 for the next
// rising edge. Only registered signals drive the data selector.
reg start_phase, saved_phase;
always @(posedge clk) start_phase <= reset ? 1'b0 : !start_phase;
always @(negedge clk) saved_phase <= start_phase;
wire second = (start_phase == saved_phase);
wire [10:0] sweep_period = second ? period2 : period1;
wire [2:0] sweep_shift = second ? shift2 : shift1;
wire sweep_negate = second ? neg2 : neg1;
wire [10:0] delta = sweep_period >> sweep_shift;
wire [10:0] rhs = delta ^ {11{sweep_negate}};
// Pulse 1 subtracts delta + 1. Pulse 2 subtracts delta.
wire [11:0] result = {1'b0,sweep_period} + {1'b0,rhs} + {11'b0,second && sweep_negate};
reg [11:0] saved_target;
always @(negedge clk) saved_target <= result;
assign target1 = saved_target;
assign target2 = result;
endmodule

module SquareChan(input clk, input ce, input reset,
                  input [1:0] Addr,
                  input [7:0] DIN,
                  input MW,
                  input LenCtr_Clock,
                  input Env_Clock,
                  input Enabled,
                  input [7:0] LenCtr_In,
                  output reg [3:0] Sample,
                  output IsNonZero,
                  output reg [10:0] Period,
                  output reg [2:0] SweepShift,
                  output reg SweepNegate,
                  input [11:0] NewSweepPeriod);
reg [7:0] LenCtr;

// Register 1
reg [1:0] Duty;
reg EnvLoop, EnvDisable, EnvDoReset;
reg [3:0] Volume, Envelope, EnvDivider;
wire LenCtrHalt = EnvLoop; // Aliased bit
assign IsNonZero = (LenCtr != 0);
// Register 2
reg SweepEnable, SweepReset;
reg [2:0] SweepPeriod, SweepDivider;

reg [11:0] TimerCtr;
reg [2:0] SeqPos;
wire ValidFreq = Period[10:3] != 0 && (SweepNegate || !NewSweepPeriod[11]);

always @(posedge clk) if (reset) begin
    LenCtr <= 0;
    Duty <= 0;
    EnvDoReset <= 0;
    EnvLoop <= 0;
    EnvDisable <= 0;
    Volume <= 0;
    Envelope <= 0;
    EnvDivider <= 0;
    SweepEnable <= 0;
    SweepNegate <= 0;
    SweepReset <= 0;
    SweepPeriod <= 0;
    SweepDivider <= 0;
    SweepShift <= 0;    
    Period <= 0;
    TimerCtr <= 0;
    SeqPos <= 0;
  end else if (ce) begin
  // Check if writing to the regs of this channel
  // NOTE: This needs to be done before the clocking below.
  if (MW) begin
    case(Addr)
    0: begin
//      if (sq2) $write("SQ0: Duty=%d, EnvLoop=%d, EnvDisable=%d, Volume=%d\n", DIN[7:6], DIN[5], DIN[4], DIN[3:0]);
      Duty <= DIN[7:6];
      EnvLoop <= DIN[5];
      EnvDisable <= DIN[4];
      Volume <= DIN[3:0];
    end
    1: begin
//      if (sq2) $write("SQ1: SweepEnable=%d, SweepPeriod=%d, SweepNegate=%d, SweepShift=%d, DIN=%X\n", DIN[7], DIN[6:4], DIN[3], DIN[2:0], DIN);
      SweepEnable <= DIN[7];
      SweepPeriod <= DIN[6:4];
      SweepNegate <= DIN[3];
      SweepShift <= DIN[2:0];
      SweepReset <= 1;
    end
    2: begin
//      if (sq2) $write("SQ2: Period=%d. DIN=%X\n", DIN, DIN);
      Period[7:0] <= DIN;
    end
    3: begin
      // Upper bits of the period
//      if (sq2) $write("SQ3: PeriodUpper=%d LenCtr=%x DIN=%X\n", DIN[2:0], LenCtr_In, DIN);
      Period[10:8] <= DIN[2:0];
      LenCtr <= LenCtr_In;
      EnvDoReset <= 1;
      SeqPos <= 0;
    end
    endcase
  end

  
  // Count down the square timer...
  if (TimerCtr == 0) begin
    // Timer was clocked
    TimerCtr <= {Period, 1'b1};
    SeqPos <= SeqPos - 1;
  end else begin
    TimerCtr <= TimerCtr - 1;
  end

  // Clock the length counter?
  if (LenCtr_Clock && LenCtr != 0 && !LenCtrHalt) begin
    LenCtr <= LenCtr - 1;
  end
  
  // Clock the sweep unit?
  if (LenCtr_Clock) begin
    if (SweepDivider == 0) begin
      SweepDivider <= SweepPeriod;
      if (SweepEnable && SweepShift != 0 && ValidFreq)
        Period <= NewSweepPeriod[10:0];
    end else begin
      SweepDivider <= SweepDivider - 1;
    end
    if (SweepReset)
      SweepDivider <= SweepPeriod;
    SweepReset <= 0;
  end
  
  // Clock the envelope generator?
  if (Env_Clock) begin
    if (EnvDoReset) begin
      EnvDivider <= Volume;
      Envelope <= 15;
      EnvDoReset <= 0;
    end else if (EnvDivider == 0) begin
      EnvDivider <= Volume;
      if (Envelope != 0 || EnvLoop)
        Envelope <= Envelope - 1;
    end else begin
      EnvDivider <= EnvDivider - 1;
    end
  end
 
  // Length counter forced to zero if disabled.
  if (!Enabled)
    LenCtr <= 0;
end

reg DutyEnabled;  
always @* begin
  // Determine if the duty is enabled or not
  case (Duty)
  0: DutyEnabled = (SeqPos == 7);
  1: DutyEnabled = (SeqPos >= 6);
  2: DutyEnabled = (SeqPos >= 4);
  3: DutyEnabled = (SeqPos < 6);
  endcase

  // Compute the output
  if (LenCtr == 0 || !ValidFreq || !DutyEnabled)
    Sample = 0;
  else
    Sample = EnvDisable ? Volume : Envelope;
end
endmodule



module TriangleChan(input clk, input ce, input reset,
                    input [1:0] Addr,
                    input [7:0] DIN,
                    input MW,
                    input LenCtr_Clock,
                    input LinCtr_Clock,
                    input Enabled,
                    input [7:0] LenCtr_In,
                    output [3:0] Sample,
                    output IsNonZero);
  //
  reg [10:0] Period, TimerCtr;
  reg [4:0] SeqPos;
  //
  // Linear counter state
  reg [6:0] LinCtrPeriod, LinCtr;
  reg LinCtrl, LinHalt;
  wire LinCtrZero = (LinCtr == 0);
  //
  // Length counter state
  reg [7:0] LenCtr;
  wire LenCtrHalt = LinCtrl; // Aliased bit
  wire LenCtrZero = (LenCtr == 0);
  assign IsNonZero = !LenCtrZero;
  //
  always @(posedge clk) if (reset) begin
    Period <= 0;
    TimerCtr <= 0;
    SeqPos <= 0;
    LinCtrPeriod <= 0;
    LinCtr <= 0;
    LinCtrl <= 0;
    LinHalt <= 0;
    LenCtr <= 0;
  end else if (ce) begin
    // Check if writing to the regs of this channel 
    if (MW) begin
      case (Addr)
      0: begin
        LinCtrl <= DIN[7];
        LinCtrPeriod <= DIN[6:0];
      end
      2: begin
        Period[7:0] <= DIN;
      end
      3: begin
        Period[10:8] <= DIN[2:0];
        LenCtr <= LenCtr_In;
        LinHalt <= 1;
      end
      endcase
    end

    // Count down the period timer...
    if (TimerCtr == 0) begin
      TimerCtr <= Period;
    end else begin
      TimerCtr <= TimerCtr - 1;
    end
    //
    // Clock the length counter?
    if (LenCtr_Clock && !LenCtrZero && !LenCtrHalt) begin
      LenCtr <= LenCtr - 1;
    end
    //
    // Clock the linear counter?
    if (LinCtr_Clock) begin
      if (LinHalt)
        LinCtr <= LinCtrPeriod;
      else if (!LinCtrZero)
        LinCtr <= LinCtr - 1;
      if (!LinCtrl)
        LinHalt <= 0;
    end
    //
    // Length counter forced to zero if disabled.
    if (!Enabled)
      LenCtr <= 0;
      //
    // Clock the sequencer position
    if (TimerCtr == 0 && !LenCtrZero && !LinCtrZero)
      SeqPos <= SeqPos + 1;
  end
  // Generate the output
  assign Sample = SeqPos[3:0] ^ {4{~SeqPos[4]}};
  //
endmodule


module NoiseChan(input clk, input ce, input reset,
                 input [1:0] Addr,
                 input [7:0] DIN,
                 input MW,
                 input LenCtr_Clock,
                 input Env_Clock,
                 input Enabled,
                 input [7:0] LenCtr_In,
                 output [3:0] Sample,
                 output IsNonZero);
  //
  // Envelope volume
  reg EnvLoop, EnvDisable, EnvDoReset;
  reg [3:0] Volume, Envelope, EnvDivider;
  // Length counter
  wire LenCtrHalt = EnvLoop; // Aliased bit
  reg [7:0] LenCtr;
  //
  reg ShortMode;
  reg [14:0] Shift = 1;
  
  assign IsNonZero = (LenCtr != 0);
  //
  // Period stuff
  reg [3:0] Period;
  // This 4095-state timer is separate from the noise waveform LFSR.
  // For N enables, advance from zero by 4095-(N-1) shifts to get the
  // reload value. Reaching zero then takes N-1 shifts plus one trigger.
  reg [11:0] TimerReload, TimerCtr;
  wire [11:0] TimerNext = {TimerCtr[10:0], ~^{TimerCtr[11], TimerCtr[10],
                                             TimerCtr[9], TimerCtr[3]}};
  always @* begin
    case (Period)
     0: TimerReload = 12'h200; // 4
     1: TimerReload = 12'h920; // 8
     2: TimerReload = 12'hC29; // 16
     3: TimerReload = 12'h086; // 32
     4: TimerReload = 12'hE0D; // 64
     5: TimerReload = 12'hCC4; // 96
     6: TimerReload = 12'h7DE; // 128
     7: TimerReload = 12'hA6C; // 160
     8: TimerReload = 12'h880; // 202
     9: TimerReload = 12'hE7C; // 254
    10: TimerReload = 12'h307; // 380
    11: TimerReload = 12'h9A2; // 508
    12: TimerReload = 12'hE5D; // 762
    13: TimerReload = 12'hA3D; // 1016
    14: TimerReload = 12'h529; // 2034
    15: TimerReload = 12'h2CE; // 4068
    endcase
  end
  //
  always @(posedge clk) if (reset) begin
    EnvLoop <= 0;
    EnvDisable <= 0;
    EnvDoReset <= 0;
    Volume <= 0;
    Envelope <= 0;
    EnvDivider <= 0;
    LenCtr <= 0;
    ShortMode <= 0;
    Shift <= 1;
    Period <= 0;
    TimerCtr <= 0;
  end else if (ce) begin
    // Check if writing to the regs of this channel 
    if (MW) begin
      case (Addr)
      0: begin
        EnvLoop <= DIN[5];
        EnvDisable <= DIN[4];
        Volume <= DIN[3:0];
      end
      2: begin
        ShortMode <= DIN[7];
        Period <= DIN[3:0];
      end
      3: begin
        LenCtr <= LenCtr_In;
        EnvDoReset <= 1;
      end
      endcase
    end
    // Count down the period timer...
    if (TimerCtr == 0) begin
      TimerCtr <= TimerReload;
      // Clock the shift register. Use either 
      // bit 1 or 6 as the tap.
      Shift <= { 
        Shift[0] ^ (ShortMode ? Shift[6] : Shift[1]), 
        Shift[14:1]}; 
    end else begin
      TimerCtr <= TimerNext;
    end
    // Clock the length counter?
    if (LenCtr_Clock && LenCtr != 0 && !LenCtrHalt) begin
      LenCtr <= LenCtr - 1;
    end
    // Clock the envelope generator?
    if (Env_Clock) begin
      if (EnvDoReset) begin
        EnvDivider <= Volume;
        Envelope <= 15;
        EnvDoReset <= 0;
      end else if (EnvDivider == 0) begin
        EnvDivider <= Volume;
        if (Envelope != 0)
          Envelope <= Envelope - 1;
        else if (EnvLoop)
          Envelope <= 15;
      end else
        EnvDivider <= EnvDivider - 1;
    end
    if (!Enabled)
      LenCtr <= 0;
  end
  // Produce the output signal
  assign Sample = 
    (LenCtr == 0 || Shift[0]) ?
      0 : 
      (EnvDisable ? Volume : Envelope);
endmodule

module DmcChan(input clk, input ce, input reset,
               input odd_or_even,
               input [2:0] Addr,
               input [7:0] DIN,
               input MW,
               output [6:0] Sample,
               output DmaReq,          // 1 when DMC wants DMA
               input DmaAck,           // 1 when DMC byte is on DmcData. DmcDmaRequested should go low.
               output [15:0] DmaAddr,  // Address DMC wants to read
               input [7:0] DmaData,    // Input data to DMC from memory.
               output Irq,
               output IsDmcActive);
  reg IrqEnable;
  reg IrqActive;
  reg Loop;                 // Looping enabled
  reg [3:0] Freq;           // Current value of frequency register
  reg [6:0] Dac = 0;        // Current value of DAC
  reg [7:0] SampleAddress;  // Base address of sample
  reg [7:0] SampleLen;      // Length of sample
  reg [7:0] ShiftReg;       // Shift register
  reg [8:0] Cycles;         // Down counter, is the period
  reg [14:0] Address;        // 15 bits current address, 0x8000-0xffff
  reg [11:0] BytesLeft;      // 12 bits bytes left counter 0 - 4081.
  reg [2:0] BitsUsed;        // Number of bits left in the SampleBuffer.
  reg [7:0] SampleBuffer;    // Next value to be loaded into shift reg
  reg HasSampleBuffer;       // Sample buffer is nonempty
  reg HasShiftReg;           // Shift reg is non empty
  reg [8:0] NewPeriod[0:15];
  reg DmcEnabled;
  reg [1:0] ActivationDelay;
  assign DmaAddr = {1'b1, Address};
  assign Sample = Dac;
  assign Irq = IrqActive;
  assign IsDmcActive = DmcEnabled;
  
  assign DmaReq = !HasSampleBuffer && DmcEnabled && !ActivationDelay[0];
    
  initial begin
    NewPeriod[0] = 428;
    NewPeriod[1] = 380;
    NewPeriod[2] = 340;
    NewPeriod[3] = 320;
    NewPeriod[4] = 286;
    NewPeriod[5] = 254;
    NewPeriod[6] = 226;
    NewPeriod[7] = 214;
    NewPeriod[8] = 190;
    NewPeriod[9] = 160;
    NewPeriod[10] = 142;
    NewPeriod[11] = 128;
    NewPeriod[12] = 106;
    NewPeriod[13] = 84;
    NewPeriod[14] = 72;
    NewPeriod[15] = 54;
  end
  // Shift register initially loaded with 07
  always @(posedge clk) begin
    if (reset) begin
      IrqEnable <= 0;
      IrqActive <= 0;
      Loop <= 0;
      Freq <= 0;
      Dac <= 0;
      SampleAddress <= 0;
      SampleLen <= 0;
      ShiftReg <= 8'hff;
      Cycles <= 439;
      Address <= 0;
      BytesLeft <= 0;
      BitsUsed <= 0;
      SampleBuffer <= 0;
      HasSampleBuffer <= 0;
      HasShiftReg <= 0;
      DmcEnabled <= 0;
      ActivationDelay <= 0;
    end else if (ce) begin
      if (ActivationDelay == 3 && !odd_or_even) ActivationDelay <= 1;
      if (ActivationDelay == 1) ActivationDelay <= 0;
      
      if (MW) begin
        case (Addr)
        0: begin  // $4010   il-- ffff   IRQ enable, loop, frequency index
            IrqEnable <= DIN[7];
            Loop <= DIN[6];
            Freq <= DIN[3:0];
            if (!DIN[7]) IrqActive <= 0;
          end
        1: begin  // $4011   -ddd dddd   DAC
            // This will get missed if the Dac <= far below runs, that is by design.
            Dac <= DIN[6:0];
          end
        2: begin  // $4012   aaaa aaaa   sample address
            SampleAddress <= DIN[7:0];
          end
        3: begin  // $4013   llll llll   sample length
            SampleLen <= DIN[7:0];
          end
        5: begin // $4015 write	---D NT21  Enable DMC (D)
            IrqActive <= 0;
            DmcEnabled <= DIN[4];
            // If the DMC bit is set, the DMC sample will be restarted only if not already active.
            if (DIN[4] && !DmcEnabled) begin
              Address <= {1'b1, SampleAddress, 6'b000000};
              BytesLeft <= {SampleLen, 4'b0000};
              ActivationDelay <= 3;
            end
          end
        endcase
      end

      Cycles <= Cycles - 1;
      if (Cycles == 1) begin
        Cycles <= NewPeriod[Freq];
        if (HasShiftReg) begin
          if (ShiftReg[0]) begin
            Dac[6:1] <= (Dac[6:1] != 6'b111111) ? Dac[6:1] + 6'b000001 : Dac[6:1];
          end else begin
            Dac[6:1] <= (Dac[6:1] != 6'b000000) ? Dac[6:1] + 6'b111111 : Dac[6:1];
          end
        end
        ShiftReg <= {1'b0, ShiftReg[7:1]};
        BitsUsed <= BitsUsed + 1;
        if (BitsUsed == 7) begin
          HasShiftReg <= HasSampleBuffer;
          ShiftReg <= SampleBuffer;
          HasSampleBuffer <= 0;
        end
      end
      
      // Acknowledge DMA?
      if (DmaAck) begin
        Address <= Address + 1;
        BytesLeft <= BytesLeft - 1;
        HasSampleBuffer <= 1;
        SampleBuffer <= DmaData;
        if (BytesLeft == 0) begin
          Address <= {1'b1, SampleAddress, 6'b000000};
          BytesLeft <= {SampleLen, 4'b0000};
          DmcEnabled <= Loop;
          if (!Loop && IrqEnable)
            IrqActive <= 1;
        end
      end      
    end
  end
endmodule

module ApuLookupTable #(parameter FOUR_CHANNEL = 0, parameter PULSE_ONLY = 0)(input clk, input [7:0] in_a, input [7:0] in_b, output [15:0] out);
  reg [15:0] pulse_q;
  reg [15:0] pulse_d;
  always @* begin
    case (in_a)
      8'd0: pulse_d = 16'd0;
      8'd1: pulse_d = 16'd760;
      8'd2: pulse_d = 16'd1503;
      8'd3: pulse_d = 16'd2228;
      8'd4: pulse_d = 16'd2936;
      8'd5: pulse_d = 16'd3627;
      8'd6: pulse_d = 16'd4303;
      8'd7: pulse_d = 16'd4963;
      8'd8: pulse_d = 16'd5609;
      8'd9: pulse_d = 16'd6240;
      8'd10: pulse_d = 16'd6858;
      8'd11: pulse_d = 16'd7462;
      8'd12: pulse_d = 16'd8053;
      8'd13: pulse_d = 16'd8631;
      8'd14: pulse_d = 16'd9198;
      8'd15: pulse_d = 16'd9752;
      8'd16: pulse_d = 16'd10296;
      8'd17: pulse_d = 16'd10828;
      8'd18: pulse_d = 16'd11349;
      8'd19: pulse_d = 16'd11860;
      8'd20: pulse_d = 16'd12361;
      8'd21: pulse_d = 16'd12852;
      8'd22: pulse_d = 16'd13334;
      8'd23: pulse_d = 16'd13807;
      8'd24: pulse_d = 16'd14270;
      8'd25: pulse_d = 16'd14725;
      8'd26: pulse_d = 16'd15171;
      8'd27: pulse_d = 16'd15609;
      8'd28: pulse_d = 16'd16039;
      8'd29: pulse_d = 16'd16461;
      8'd30: pulse_d = 16'd16876;
      default: pulse_d = 16'd0;
    endcase
  end
  always @(posedge clk) pulse_q <= pulse_d;
  // With DMC disabled the TND index is 3 * triangle + 2 * noise (0..75).
  // Keep the same registered lookup latency and exact 16-bit mixer curve.
  generate if (PULSE_ONLY) begin : pulse_only
    assign out = pulse_q;
  end else if (FOUR_CHANNEL) begin : compact_tnd
    // Five groups of 16 values keep the TND table out of block RAM.
    // Index zero is at the right of ROW0. Only 64..75 reach ROW4.
    localparam [255:0] ROW0 = {
      16'd6229, 16'd5836, 16'd5440, 16'd5041, 16'd4639, 16'd4234, 16'd3826, 16'd3414,
      16'd2999, 16'd2581, 16'd2160, 16'd1735, 16'd1306, 16'd874, 16'd439, 16'd0};
    localparam [255:0] ROW1 = {
      16'd12122, 16'd11774, 16'd11423, 16'd11070, 16'd10714, 16'd10356, 16'd9995, 16'd9631,
      16'd9264, 16'd8895, 16'd8522, 16'd8147, 16'd7769, 16'd7389, 16'd7005, 16'd6618};
    localparam [255:0] ROW2 = {
      16'd17366, 16'd17055, 16'd16742, 16'd16427, 16'd16110, 16'd15791, 16'd15469, 16'd15145,
      16'd14818, 16'd14490, 16'd14159, 16'd13825, 16'd13490, 16'd13152, 16'd12811, 16'd12468};
    localparam [255:0] ROW3 = {
      16'd22062, 16'd21783, 16'd21502, 16'd21219, 16'd20935, 16'd20648, 16'd20360, 16'd20069,
      16'd19777, 16'd19483, 16'd19187, 16'd18888, 16'd18588, 16'd18286, 16'd17981, 16'd17675};
    localparam [255:0] ROW4 = {
      16'd0, 16'd0, 16'd0, 16'd0, 16'd25274, 16'd25016, 16'd24756, 16'd24494,
      16'd24231, 16'd23966, 16'd23699, 16'd23431, 16'd23160, 16'd22889, 16'd22615, 16'd22339};
    reg [15:0] tnd_q, tnd_d;
    always @* begin
      if (in_b[6])
        tnd_d = ROW4[in_b[3:0]*16 +: 16];
      else case (in_b[5:4])
        2'd0: tnd_d = ROW0[in_b[3:0]*16 +: 16];
        2'd1: tnd_d = ROW1[in_b[3:0]*16 +: 16];
        2'd2: tnd_d = ROW2[in_b[3:0]*16 +: 16];
        2'd3: tnd_d = ROW3[in_b[3:0]*16 +: 16];
      endcase
    end
    always @(posedge clk) tnd_q <= tnd_d;
    assign out = pulse_q + tnd_q;
  end else begin : full_tnd
`ifdef VERILATOR
    ApuLookupTableReference reference_lut(clk, in_a, in_b, out);
`elsif NES_APU_BEHAVIORAL
    ApuLookupTableReference reference_lut(clk, in_a, in_b, out);
`else
    wire [31:0] rom_data;
    SP #(.READ_MODE(1'b0), .BIT_WIDTH(16), .BLK_SEL(3'b000), .RESET_MODE("SYNC"),
      .INIT_RAM_00(256'h185516CC154013B1121F108A0EF20D560BB70A15087006C7051A036A01B70000),
      .INIT_RAM_01(256'h2F5A2DFE2C9F2B3E29DA2874270B259F243022BF214A1FD31E591CDD1B5D19DA),
      .INIT_RAM_02(256'h43D6429F4166402B3EEE3DAF3C6D3B2939E2389A374F360134B23360320B30B4),
      .INIT_RAM_03(256'h562E551753FE52E351C750A84F884E654D414C1B4AF349C8489C476E463D450B),
      .INIT_RAM_04(256'h66B465B864BA63BB62BA61B860B45FAE5EA75D9E5C935B875A78596958575743),
      .INIT_RAM_05(256'h75A974C573DF72F7720E712470396F4C6E5D6D6D6C7C6B896A94699F68A767AE),
      .INIT_RAM_06(256'h8345827581A380D07FFC7F277E507D797CA07BC57AEA7A0D792F7850776F768D),
      .INIT_RAM_07(256'h8FB48EF58E358D748CB28BEF8B2B8A6689A088D888108746867C85B084E38415),
      .INIT_RAM_08(256'h9B1B9A6C99BB990A985897A596F1963C958694CF9418935F92A591EA912E9072),
      .INIT_RAM_09(256'hA59AA4F8A456A3B2A30EA269A1C4A11DA0769FCD9F249E7A9DCF9D249C779BC9),
      .INIT_RAM_0A(256'hAF4BAEB6AE1FAD88ACF1AC58ABBFAB25AA8BA9EFA953A8B6A818A77AA6DBA63B),
      .INIT_RAM_0B(256'hB845B7BBB72FB6A4B617B58AB4FCB46DB3DEB34EB2BDB22CB19AB107B074AFE0),
      .INIT_RAM_0C(256'h00000000000000000000BE12BD8EBD09BC84BBFFBB78BAF1BA6AB9E2B959B8D0)
    ) tnd_rom (
      .DO(rom_data), .CLK(clk), .OCE(1'b1), .CE(1'b1), .RESET(1'b0), .WRE(1'b0),
      .BLKSEL(3'b000), .AD({2'b00, in_b, 4'b0000}), .DI(32'd0));
    assign out = pulse_q + rom_data[15:0];
`endif
  end endgenerate
endmodule

module ApuLookupTableReference(input clk, input [7:0] in_a, input [7:0] in_b, output [15:0] out);
  reg [15:0] lookup[0:511];
  reg [15:0] tmp_a, tmp_b;
  initial begin
    lookup[  0] =     0; lookup[  1] =   760; lookup[  2] =  1503; lookup[  3] =  2228;
    lookup[  4] =  2936; lookup[  5] =  3627; lookup[  6] =  4303; lookup[  7] =  4963;
    lookup[  8] =  5609; lookup[  9] =  6240; lookup[ 10] =  6858; lookup[ 11] =  7462;
    lookup[ 12] =  8053; lookup[ 13] =  8631; lookup[ 14] =  9198; lookup[ 15] =  9752;
    lookup[ 16] = 10296; lookup[ 17] = 10828; lookup[ 18] = 11349; lookup[ 19] = 11860;
    lookup[ 20] = 12361; lookup[ 21] = 12852; lookup[ 22] = 13334; lookup[ 23] = 13807;
    lookup[ 24] = 14270; lookup[ 25] = 14725; lookup[ 26] = 15171; lookup[ 27] = 15609;
    lookup[ 28] = 16039; lookup[ 29] = 16461; lookup[ 30] = 16876; lookup[256] =     0;
    lookup[257] =   439; lookup[258] =   874; lookup[259] =  1306; lookup[260] =  1735;
    lookup[261] =  2160; lookup[262] =  2581; lookup[263] =  2999; lookup[264] =  3414;
    lookup[265] =  3826; lookup[266] =  4234; lookup[267] =  4639; lookup[268] =  5041;
    lookup[269] =  5440; lookup[270] =  5836; lookup[271] =  6229; lookup[272] =  6618;
    lookup[273] =  7005; lookup[274] =  7389; lookup[275] =  7769; lookup[276] =  8147;
    lookup[277] =  8522; lookup[278] =  8895; lookup[279] =  9264; lookup[280] =  9631;
    lookup[281] =  9995; lookup[282] = 10356; lookup[283] = 10714; lookup[284] = 11070;
    lookup[285] = 11423; lookup[286] = 11774; lookup[287] = 12122; lookup[288] = 12468;
    lookup[289] = 12811; lookup[290] = 13152; lookup[291] = 13490; lookup[292] = 13825;
    lookup[293] = 14159; lookup[294] = 14490; lookup[295] = 14818; lookup[296] = 15145;
    lookup[297] = 15469; lookup[298] = 15791; lookup[299] = 16110; lookup[300] = 16427;
    lookup[301] = 16742; lookup[302] = 17055; lookup[303] = 17366; lookup[304] = 17675;
    lookup[305] = 17981; lookup[306] = 18286; lookup[307] = 18588; lookup[308] = 18888;
    lookup[309] = 19187; lookup[310] = 19483; lookup[311] = 19777; lookup[312] = 20069;
    lookup[313] = 20360; lookup[314] = 20648; lookup[315] = 20935; lookup[316] = 21219;
    lookup[317] = 21502; lookup[318] = 21783; lookup[319] = 22062; lookup[320] = 22339;
    lookup[321] = 22615; lookup[322] = 22889; lookup[323] = 23160; lookup[324] = 23431;
    lookup[325] = 23699; lookup[326] = 23966; lookup[327] = 24231; lookup[328] = 24494;
    lookup[329] = 24756; lookup[330] = 25016; lookup[331] = 25274; lookup[332] = 25531;
    lookup[333] = 25786; lookup[334] = 26040; lookup[335] = 26292; lookup[336] = 26542;
    lookup[337] = 26791; lookup[338] = 27039; lookup[339] = 27284; lookup[340] = 27529;
    lookup[341] = 27772; lookup[342] = 28013; lookup[343] = 28253; lookup[344] = 28492;
    lookup[345] = 28729; lookup[346] = 28964; lookup[347] = 29198; lookup[348] = 29431;
    lookup[349] = 29663; lookup[350] = 29893; lookup[351] = 30121; lookup[352] = 30349;
    lookup[353] = 30575; lookup[354] = 30800; lookup[355] = 31023; lookup[356] = 31245;
    lookup[357] = 31466; lookup[358] = 31685; lookup[359] = 31904; lookup[360] = 32121;
    lookup[361] = 32336; lookup[362] = 32551; lookup[363] = 32764; lookup[364] = 32976;
    lookup[365] = 33187; lookup[366] = 33397; lookup[367] = 33605; lookup[368] = 33813;
    lookup[369] = 34019; lookup[370] = 34224; lookup[371] = 34428; lookup[372] = 34630;
    lookup[373] = 34832; lookup[374] = 35032; lookup[375] = 35232; lookup[376] = 35430;
    lookup[377] = 35627; lookup[378] = 35823; lookup[379] = 36018; lookup[380] = 36212;
    lookup[381] = 36405; lookup[382] = 36597; lookup[383] = 36788; lookup[384] = 36978;
    lookup[385] = 37166; lookup[386] = 37354; lookup[387] = 37541; lookup[388] = 37727;
    lookup[389] = 37912; lookup[390] = 38095; lookup[391] = 38278; lookup[392] = 38460;
    lookup[393] = 38641; lookup[394] = 38821; lookup[395] = 39000; lookup[396] = 39178;
    lookup[397] = 39355; lookup[398] = 39532; lookup[399] = 39707; lookup[400] = 39881;
    lookup[401] = 40055; lookup[402] = 40228; lookup[403] = 40399; lookup[404] = 40570;
    lookup[405] = 40740; lookup[406] = 40909; lookup[407] = 41078; lookup[408] = 41245;
    lookup[409] = 41412; lookup[410] = 41577; lookup[411] = 41742; lookup[412] = 41906;
    lookup[413] = 42070; lookup[414] = 42232; lookup[415] = 42394; lookup[416] = 42555;
    lookup[417] = 42715; lookup[418] = 42874; lookup[419] = 43032; lookup[420] = 43190;
    lookup[421] = 43347; lookup[422] = 43503; lookup[423] = 43659; lookup[424] = 43813;
    lookup[425] = 43967; lookup[426] = 44120; lookup[427] = 44273; lookup[428] = 44424;
    lookup[429] = 44575; lookup[430] = 44726; lookup[431] = 44875; lookup[432] = 45024;
    lookup[433] = 45172; lookup[434] = 45319; lookup[435] = 45466; lookup[436] = 45612;
    lookup[437] = 45757; lookup[438] = 45902; lookup[439] = 46046; lookup[440] = 46189;
    lookup[441] = 46332; lookup[442] = 46474; lookup[443] = 46615; lookup[444] = 46756;
    lookup[445] = 46895; lookup[446] = 47035; lookup[447] = 47173; lookup[448] = 47312;
    lookup[449] = 47449; lookup[450] = 47586; lookup[451] = 47722; lookup[452] = 47857;
    lookup[453] = 47992; lookup[454] = 48127; lookup[455] = 48260; lookup[456] = 48393;
    lookup[457] = 48526; lookup[458] = 48658;  
  end
  always @(posedge clk) begin
    tmp_a <= lookup[{1'b0, in_a}];
    tmp_b <= lookup[{1'b1, in_b}];
  end
  assign out = tmp_a + tmp_b;
endmodule


module APU #(parameter ENABLE_DMC = 1, parameter EXTERNAL_TND = 0)(input clk, input ce, input reset,
           input [4:0] ADDR,  // APU Address Line
           input [7:0] DIN,   // Data to APU
           output [7:0] DOUT, // Data from APU
           input MW,          // Writes to APU
           input MR,          // Reads from APU
           input [4:0] audio_channels, // Enabled audio channels
           output [15:0] Sample,

           output DmaReq,      // 1 when DMC wants DMA
           input DmaAck,           // 1 when DMC byte is on DmcData. DmcDmaRequested should go low.
           output [15:0] DmaAddr,  // Address DMC wants to read
           input [7:0] DmaData,    // Input data to DMC from memory.

           output odd_or_even,
           output IRQ,        // IRQ asserted
           output [6:0] tnd_index,
           input [15:0] tnd_value
`ifdef NES_4K_AUDIO_SLOTS
           , input ram_clk, input oam_slot, input [31:0] state_hi, output [31:0] state_next,
           output [1:0] state_addr, output state_we, output state_clear
`endif
           );

// Which channels are enabled?
reg [3:0] Enabled;

// Output samples from the 4 channels
wire [3:0] Sq1Sample,Sq2Sample,TriSample,NoiSample;

// Output samples from the DMC channel
wire [6:0] DmcSample;
wire DmcIrq;
wire IsDmcActive;

// Generate internal memory write signals
wire ApuMW0 = MW && ADDR[4:2]==0; // SQ1
wire ApuMW1 = MW && ADDR[4:2]==1; // SQ2
wire ApuMW2 = MW && ADDR[4:2]==2; // TRI
wire ApuMW3 = MW && ADDR[4:2]==3; // NOI
wire ApuMW4 = MW && ADDR[4:2]>=4; // DMC
wire ApuMW5 = MW && ADDR[4:2]==5; // Control registers

wire Sq1NonZero, Sq2NonZero, TriNonZero, NoiNonZero;

// Common input to all channels
wire [7:0] LenCtr_In;
LenCtr_Lookup len(DIN[7:3], LenCtr_In);


// Frame sequencer registers
reg FrameSeqMode;
// FramePhase(n) is the state after n steps from 0. This XNOR shift
// register repeats after 65535 enables, beyond the last event at 37281.
// Zero is the restart state for both frame wrap and $4017 writes.
reg [15:0] FramePhase;
wire [15:0] NextPhase = {FramePhase[14:0], ~^{FramePhase[15], FramePhase[13],
                                             FramePhase[12], FramePhase[10]}};
reg ClkE, ClkL;
reg Wrote4017;
reg [1:0] IrqCtr;
reg InternalClock; // APU Differentiates between Even or Odd clocks
assign odd_or_even = InternalClock;


// Generate each channel
`ifdef NES_4K_AUDIO_SLOTS
generate if (EXTERNAL_TND && !ENABLE_DMC) begin : sequenced
  ApuSlots channels(clk, ram_clk, oam_slot, ce, reset, ADDR, DIN, MW,
      ClkL, ClkE, Enabled, Sq1Sample, Sq2Sample, TriSample, NoiSample,
      {NoiNonZero,TriNonZero,Sq2NonZero,Sq1NonZero},
      state_hi, state_next, state_addr, state_we, state_clear);
end else begin : parallel
`endif
wire [10:0] period1, period2;
wire [2:0] shift1, shift2;
wire neg1, neg2;
wire [11:0] target1, target2;
PulseSweep sweep(clk, reset, period1, period2, shift1, shift2,
                 neg1, neg2, target1, target2);
SquareChan Sq1(clk, ce, reset, ADDR[1:0], DIN, ApuMW0, ClkL, ClkE, Enabled[0], LenCtr_In, Sq1Sample, Sq1NonZero,
               period1, shift1, neg1, target1);
SquareChan Sq2(clk, ce, reset, ADDR[1:0], DIN, ApuMW1, ClkL, ClkE, Enabled[1], LenCtr_In, Sq2Sample, Sq2NonZero,
               period2, shift2, neg2, target2);
TriangleChan Tri(clk, ce, reset, ADDR[1:0], DIN, ApuMW2, ClkL, ClkE, Enabled[2], LenCtr_In, TriSample, TriNonZero);
NoiseChan    Noi(clk, ce, reset, ADDR[1:0], DIN, ApuMW3, ClkL, ClkE, Enabled[3], LenCtr_In, NoiSample, NoiNonZero);
`ifdef NES_4K_AUDIO_SLOTS
end endgenerate
`endif
generate
  if (ENABLE_DMC) begin : dmc_enabled
    DmcChan Dmc(clk, ce, reset, odd_or_even, ADDR[2:0], DIN, ApuMW4,
                DmcSample, DmaReq, DmaAck, DmaAddr, DmaData, DmcIrq, IsDmcActive);
  end else begin : dmc_trimmed
    assign DmcSample = 7'd0;
    assign DmaReq = 1'b0;
    assign DmaAddr = 16'd0;
    assign DmcIrq = 1'b0;
    assign IsDmcActive = 1'b0;
  end
endgenerate

// Reading this register clears the frame interrupt flag (but not the DMC interrupt flag).
// If an interrupt flag was set at the same moment of the read, it will read back as 1 but it will not be cleared.
reg FrameInterrupt, DisableFrameInterrupt;


//mode 0: 4-step  effective rate (approx)
//---------------------------------------
//    - - - f      60 Hz
//    - l - l     120 Hz
//    e e e e     240 Hz


//mode 1: 5-step  effective rate (approx)
//---------------------------------------
//    - - - - -   (interrupt flag never set)
//    l - l - -    96 Hz
//    e e e e -   192 Hz

   
always @(posedge clk) if (reset) begin
  FrameSeqMode <= 0;
  DisableFrameInterrupt <= 0;
  FrameInterrupt <= 0;
  Enabled <= 0;
  InternalClock <= 0;
  Wrote4017 <= 0;
  ClkE <= 0;
  ClkL <= 0;
  FramePhase <= 16'h000F; // Cycle 4, as in the binary sequencer.
  IrqCtr <= 0;
end else if (ce) begin   
  FrameInterrupt <= IrqCtr[1] ? 1 : (ADDR == 5'h15 && MR || ApuMW5 && ADDR[1:0] == 3 && DIN[6]) ? 0 : FrameInterrupt;
  InternalClock <= !InternalClock;
  IrqCtr <= {IrqCtr[0], 1'b0};
  FramePhase <= NextPhase;
  ClkE <= 0;
  ClkL <= 0;
  if (FramePhase == 16'hA345) begin // 7457
    ClkE <= 1;
  end else if (FramePhase == 16'h16CF) begin // 14913
    ClkE <= 1;
    ClkL <= 1;
  end else if (FramePhase == 16'h460C) begin // 22371
    ClkE <= 1;
  end else if (FramePhase == 16'h0A4A) begin // 29829
    if (!FrameSeqMode) begin
      ClkE <= 1;
      ClkL <= 1;
      FramePhase <= 0;
      IrqCtr <= 3;
      FrameInterrupt <= 1;
    end
  end else if (FramePhase == 16'hE9D1) begin // 37281
    ClkE <= 1;
    ClkL <= 1;
    FramePhase <= 0;
  end
  
  // Handle one cycle delayed write to 4017.
  Wrote4017 <= 0;
  if (Wrote4017) begin
    if (FrameSeqMode) begin
      ClkE <= 1;
      ClkL <= 1;
    end
    FramePhase <= 0;
  end
  
  // Handle writes to control registers
  if (ApuMW5) begin
    case (ADDR[1:0])
    1: begin // Register $4015
      Enabled <= DIN[3:0];
//      $write("$4015 = %X\n", DIN);
    end
    3: begin // Register $4017
      FrameSeqMode <= DIN[7]; // 1 = 5 frames cycle, 0 = 4 frames cycle
      DisableFrameInterrupt <= DIN[6];
     
      // If the internal clock is even, things happen
      // right away.
      if (!InternalClock) begin
        if (DIN[7]) begin
          ClkE <= 1;
          ClkL <= 1;
        end
        FramePhase <= 0;
      end
      
      // Otherwise they get delayed one clock
      Wrote4017 <= InternalClock;
    end
    endcase
  end


end

wire [7:0] pulse_sum = (audio_channels[0] ? {4'b0, Sq1Sample} : 8'b0) +
                       (audio_channels[1] ? {4'b0, Sq2Sample} : 8'b0);
wire [7:0] tnd_sum = (audio_channels[2] ? {4'b0, TriSample} + {3'b0, TriSample, 1'b0} : 8'b0) +
                     (audio_channels[3] ? {3'b0, NoiSample, 1'b0} : 8'b0) +
                     (audio_channels[4] ? {1'b0, DmcSample} : 8'b0);
`ifdef NES_4K_AUDIO_SLOTS
// The second dot reads the pulse table, the third reads TND.
assign tnd_index = EXTERNAL_TND && !ce ? {2'b11,pulse_sum[4:0]} : tnd_sum[6:0];
`else
assign tnd_index = tnd_sum[6:0];
`endif
localparam USE_EXTERNAL_TND = EXTERNAL_TND && !ENABLE_DMC;
wire [15:0] lookup_sample;
ApuLookupTable #(.FOUR_CHANNEL(!ENABLE_DMC), .PULSE_ONLY(USE_EXTERNAL_TND))
    lookup(clk, pulse_sum, tnd_sum, lookup_sample);
`ifdef NES_4K_AUDIO_SLOTS
assign Sample = USE_EXTERNAL_TND ? tnd_value : lookup_sample;
`else
assign Sample = USE_EXTERNAL_TND ? lookup_sample + tnd_value : lookup_sample;
`endif

wire frame_irq = FrameInterrupt && !DisableFrameInterrupt;

// Generate bus output
assign DOUT = {DmcIrq, frame_irq, 1'b0, 
               IsDmcActive,
               NoiNonZero,
               TriNonZero,
               Sq2NonZero,
               Sq1NonZero};

assign IRQ = frame_irq || DmcIrq;

endmodule

`ifdef NES_4K_AUDIO_SLOTS
// Four channel records circulate past a single update stage. One CPU
// enable spans six RAM slots. The final two slots are idle for the ring.
// Sample the old state in each slot, so both mixer terms refer to one
// CPU tick even when a write coincides with a frame-sequencer event.
module ApuSlots(input clk, ram_clk, oam_slot, ce, reset,
    input [4:0] addr, input [7:0] din, input mw, clk_l, clk_e,
    input [3:0] enabled,
    output reg [3:0] sq1, sq2, triangle, noise, active,
    input [31:0] state_hi, output [31:0] state_next,
    output [1:0] state_addr, output state_we, output state_clear);
  reg start, half_frame, quarter_frame;
  reg [3:0] enable_q, write_q;
  reg [7:0] data_q;
  wire [7:0] len_q;
  LenCtr_Lookup slot_len(data_q[7:3], len_q);
  reg [1:0] reg_q;
  always @(posedge clk) begin
    start <= ce && !reset;
    if (ce) begin
      half_frame <= clk_l;
      quarter_frame <= clk_e;
      enable_q <= enabled;
      write_q <= mw && !addr[4] ? (4'b1 << addr[3:2]) : 0;
      reg_q <= addr[1:0];
      data_q <= din;
    end
  end

  reg [2:0] pipe;
  wire [3:0] slot = {pipe, start && oam_slot};
  wire step = |slot;
  wire tri_slot = slot[2], noise_slot = slot[3];
  wire pulse = |slot[1:0];
  wire write_chan = |(slot & write_q);
  wire wr0 = write_chan && reg_q == 0;
  wire wr1 = write_chan && reg_q == 1 && pulse;
  wire wr2 = write_chan && reg_q == 2;
  wire wr3 = write_chan && reg_q == 3;

  // A record contains control and sweep fields, envelope, length,
  // period, timer, sequencer and sweep divider.
  localparam W = 8+8+8+1+4+4+11+12+5+3+1;
  // Read at the PPU transition and write back three ticks later.
  // pipe already selects the channel before start is sampled.
  localparam LOW = W-32;
  reg [LOW-1:0] a_lo,b,c,d;
  wire [W-1:0] updated;
  assign state_addr = {pipe[2] | pipe[1], pipe[2] | pipe[0]};
  assign state_next = updated[W-1:LOW];
  assign state_we = step && !reset;
  // The first pass reads zero rows until all stale records are replaced.
  reg initialized;
  always @(posedge ram_clk)
    if (reset) initialized <= 0;
    else if (noise_slot) initialized <= 1;
  assign state_clear = !initialized;
  wire [W-1:0] a = {state_hi, a_lo};
  wire [7:0] ctrl,sweep,length;
  wire restart, reload;
  wire [3:0] env,divider;
  wire [10:0] period;
  wire [11:0] timer;
  wire [4:0] seqpos;
  wire [2:0] sweep_div;
  assign {ctrl,sweep,length,restart,env,divider,period,timer,seqpos,sweep_div,reload} = a;
  wire halt = tri_slot ? ctrl[7] : ctrl[5];
  wire [7:0] length_next = !(|(enable_q & slot)) ? 0 :
      half_frame && length != 0 && !halt ? length - 1'b1 :
      wr3 ? len_q : length;
  wire restart_next = quarter_frame && (tri_slot ? !ctrl[7] : restart) ? 0 : wr3 || restart;
  wire [3:0] div_next = !quarter_frame ? divider :
      restart || divider == 0 ? ctrl[3:0] : divider - 1'b1;
  wire [3:0] env_next = !quarter_frame ? env : restart ? 4'd15 :
      divider == 0 && (env != 0 || ctrl[5]) ? env - 1'b1 : env;

  wire [10:0] delta = period >> sweep[2:0];
  wire [11:0] target = {1'b0,period} + {1'b0,delta ^ {11{sweep[3]}}} +
                       {11'b0,slot[1] && sweep[3]};
  wire valid = |period[10:3] && (sweep[3] || !target[11]);
  wire do_sweep = pulse && half_frame && sweep_div == 0 && sweep[7] && |sweep[2:0] && valid;
  wire [10:0] period_next = do_sweep ? target[10:0] :
                        {wr3 ? data_q[2:0] : period[10:8], wr2 ? data_q : period[7:0]};
  wire [2:0] sweep_next = !half_frame ? sweep_div :
      reload || sweep_div == 0 ? sweep[6:4] : sweep_div - 1'b1;

  // Triangle has no sweep unit. Its record stores the linear counter
  // in the same seven bits used by the two pulse sweep settings.
  wire [6:0] linear = sweep[6:0];
  wire [6:0] linear_next = !quarter_frame ? linear : restart ? ctrl[6:0] :
                           linear != 0 ? linear - 1'b1 : 7'd0;
  wire [7:0] sweep_field = tri_slot ? {1'b0, linear_next} : wr1 ? data_q : sweep;
  reg [14:0] lfsr;
  reg [11:0] noise_reload;
  always @* begin
    case (period[3:0])
      0: noise_reload = 12'd3;
      1: noise_reload = 12'd7;
      2: noise_reload = 12'd15;
      3: noise_reload = 12'd31;
      4: noise_reload = 12'd63;
      5: noise_reload = 12'd95;
      6: noise_reload = 12'd127;
      7: noise_reload = 12'd159;
      8: noise_reload = 12'd201;
      9: noise_reload = 12'd253;
      10: noise_reload = 12'd379;
      11: noise_reload = 12'd507;
      12: noise_reload = 12'd761;
      13: noise_reload = 12'd1015;
      14: noise_reload = 12'd2033;
      15: noise_reload = 12'd4067;
    endcase
  end
  wire tick = timer == 0;
  wire [11:0] timer_next = !tick ? timer - 1'b1 : noise_slot ? noise_reload :
                          tri_slot ? {1'b0,period} : {period,1'b1};
  // The inverted phase of the triangle counts down like both pulses.
  // Its reset value is 31, so complementing it yields the old position.
  wire [4:0] seq_next = tick && (!tri_slot || (length != 0 && linear != 0)) ?
      seqpos - 1'b1 : !tri_slot && wr3 ? 5'd0 : seqpos;
  wire [3:0] level = ctrl[4] ? ctrl[3:0] : env;
  wire [2:0] pos = seqpos[2:0];
  wire duty = ctrl[7:6] == 0 ? pos == 7 : ctrl[7:6] == 1 ? pos >= 6 :
              ctrl[7:6] == 2 ? pos >= 4 : pos < 6;
  wire [3:0] sample = length != 0 && (noise_slot ? !lfsr[0] : valid && duty) ? level : 0;
  assign updated = {wr0 ? data_q : ctrl,sweep_field,length_next,
                    restart_next,env_next,div_next,period_next,timer_next,seq_next,
                    sweep_next,!half_frame && (wr1 || reload)};
  always @(posedge ram_clk) begin
    if (reset) begin
      pipe<=0; a_lo<=0; b<=0; c<={{(LOW-9){1'b0}},5'h1f,4'b0}; d<=0;
      lfsr<=1; active<=0;
      sq1<=0; sq2<=0; triangle<=15; noise<=0;
    end else begin
      pipe <= slot[2:0];
      if (step) begin
        a_lo<=b; b<=c; c<=d; d<=updated[LOW-1:0];
        if (slot[0]) active[0] <= |length_next;
        if (slot[1]) active[1] <= |length_next;
        if (slot[2]) active[2] <= |length_next;
        if (slot[3]) active[3] <= |length_next;
        if (slot[0]) sq1 <= sample;
        if (slot[1]) sq2 <= sample;
        if (tri_slot) begin
          triangle <= seqpos[3:0] ^ {4{~seqpos[4]}};
        end
        if (noise_slot) begin
          noise <= sample;
          if (tick) lfsr <= {lfsr[0] ^ (period[7] ? lfsr[6] : lfsr[1]),lfsr[14:1]};
        end
      end
    end
  end
endmodule
`endif
