`timescale 1ns/1ps
// Digital TAP pin model with selectable direct or falling-edge-latched TDO.
// The GW_JTAG primitive's analog delays are not modeled.
module jtag_clock_sweep_tb;
  parameter real SYS_MHZ = 5.357143;
  parameter integer PHASE = 0;
  parameter real TCK_MHZ = 1.0;
  real sys_mhz, tck_mhz, sys_half, tck_half;
  integer phase, cap_delay, latch_mode;
  reg configured=0;
  reg sys_clk=0, tck=0, rst=1, tdi=0, cap=0, upd=0;
  reg tdo_latched=0;
  wire tdo;
  wire [31:0] adr, dat;
  wire [3:0] sel;
  wire we, cyc, hold;
  wire [7:0] pad, status;
  reg ack=0;
  reg [31:0] rdt=0;
  reg [31:0] mem[0:15];
  integer i;
  integer frame=0;
  integer raw_errors=0, corrected_errors=0, write_errors=0;
  integer left_matches=0, right_matches=0;
  reg [32:0] rx;
  reg [31:0] expected, corrected;

  initial begin
    sys_mhz=SYS_MHZ; tck_mhz=TCK_MHZ; phase=PHASE;
    if ($value$plusargs("SYS_MHZ=%f", sys_mhz)) begin end
    if ($value$plusargs("TCK_MHZ=%f", tck_mhz)) begin end
    if ($value$plusargs("PHASE=%d", phase)) begin end
    cap_delay=0; latch_mode=0;
    if ($value$plusargs("CAP_DELAY=%d", cap_delay)) begin end
    if ($value$plusargs("LATCH=%d", latch_mode)) begin end
    sys_half=500.0/sys_mhz; tck_half=500.0/tck_mhz;
    configured=1;
    #(phase * sys_half / 4.0);
    forever #(sys_half) sys_clk=~sys_clk;
  end
  always @(negedge tck) tdo_latched <= tdo;

  jtag_user1_word_loader_sync_ip #(.MEM_BYTES(64)) dut (
    .i_sys_clk(sys_clk), .i_rst(rst), .i_jtag_tck(tck), .i_jtag_tdi(tdi),
    .i_jtag_capture_shift(cap), .i_jtag_update(upd),
    .i_jtag_user1(1'b1), .i_jtag_user2(1'b0), .o_jtag_tdo(tdo),
    .o_wb_adr(adr), .o_wb_dat(dat), .o_wb_sel(sel), .o_wb_we(we),
    .o_wb_cyc(cyc), .i_wb_rdt(rdt), .i_wb_ack(ack), .i_wb_error(1'b0),
    .o_serv_hold(hold), .o_pad_state(pad), .o_status(status));

  always @(posedge sys_clk) begin
    if (rst) ack <= 0;
    else if (cyc && !ack) begin
      ack <= 1;
      if (adr < 64) begin
        if (we) mem[adr[5:2]] <= dat;
        else rdt <= mem[adr[5:2]];
      end
    end else ack <= 0;
  end
  function automatic [32:0] control(input [7:0] op, input [23:0] arg);
    control={1'b1,op,arg};
  endfunction
  task automatic idle_cycle;
    begin
      #(tck_half); tck=1;
      #(tck_half); tck=0;
    end
  endtask
  task automatic scan(input [32:0] tx, output [32:0] result);
    integer b;
    begin
      // The qualifier is asserted at a configurable offset after the previous falling edge.
      tdi=0;
      #(cap_delay); cap=1;
      for (b=0;b<33;b=b+1) begin
        if (b==0) #(tck_half/2-cap_delay);
        else #(tck_half/2);
        tdi=tx[b];
        #(tck_half/2);
        result[b]=(latch_mode != 0) ? tdo_latched : tdo;
        if ($test$plusargs("TRACE") && frame==12 && b<8)
          $display("BIT %0d tdo=%b latched=%b shift=%h phase=%0d", b,tdo,tdo_latched,dut.scan_shift_user1,dut.scan_phase);
        tck=1;
        if (b==32) begin
          #1; cap=0;
          #(tck_half-1);
        end else #(tck_half);
        tck=0;
      end
      idle_cycle();
      upd=1; idle_cycle(); upd=0;
      repeat (32) idle_cycle();
      frame=frame+1;
    end
  endtask
  function automatic [31:0] pattern(input integer n);
    case(n)
      0: pattern=32'h40a9d878;
      1: pattern=32'ha220008d;
      2: pattern=32'h80000001;
      3: pattern=32'h55aa33cc;
      4: pattern=32'hffffffff;
      5: pattern=32'h00000000;
      6: pattern=32'h12345678;
      default: pattern=32'hdeadbeef;
    endcase
  endfunction
  initial begin
    wait(configured);
    for(i=0;i<16;i=i+1) mem[i]=32'hxxxxxxxx;
    #(10*sys_half+3); rst=0;
    repeat(4) idle_cycle();
    scan(control(1,0),rx);
    scan(control(2,0),rx);
    for(i=0;i<8;i=i+1) scan({1'b0,pattern(i)},rx);
    for(i=0;i<8;i=i+1)
      if(mem[i] !== pattern(i)) write_errors=write_errors+1;
    scan(control(1,0),rx);
    scan(control(3,0),rx);
    for(i=0;i<8;i=i+1) begin
      scan(i==7 ? control(6,0) : 33'd0,rx);
      expected=pattern(i);
      corrected=rx[32:1];
      if(rx[31:0] !== expected) raw_errors=raw_errors+1;
      if(corrected !== expected) corrected_errors=corrected_errors+1;
      if(rx[31:0] !== expected && rx[32:1] === expected) left_matches=left_matches+1;
      if(rx[30:0] === expected[31:1] && rx[31:0] !== expected) right_matches=right_matches+1;
      if(i==0) $display("FIRST raw=%08h tail=%b corrected=%08h expected=%08h",
                         rx[31:0],rx[32],corrected,expected);
    end
    $display("RESULT sys=%0.6f tck=%0.3f phase=%0d write=%0d raw=%0d corrected=%0d left=%0d right=%0d capdelay=%0d latch=%0d status=%02h",
      sys_mhz,tck_mhz,phase,write_errors,raw_errors,corrected_errors,left_matches,right_matches,cap_delay,latch_mode,status);
    $finish;
  end
endmodule



