`timescale 1ns/1ps
module compact_hyperram_tb;
  GSR GSR(.GSRI(1'b1));
  reg clk=0, rst=1, req=0, wr=0;
  always #3.333 clk=!clk;
  tri [0:0] rwds;
  tri [7:0] dq;
  wire [0:0] cs,ck,ckn,rn;
  wire [31:0] rd;
  wire [3:0] mask;
  wire u,ok,ack,ppu;
  reg [21:0] addr=0;
  reg [3:0] sel;
  reg [31:0] data;
  NES4KCompactHyperRAM #(.INIT_TICKS(32)) dut(clk,rst,!rst,req,addr,wr,data,sel,ack,rd,mask,ok,u,ck,ckn,rwds,dq,rn,cs);
  NESClockGen clocks(.user_clk(u),.divider_reset(rst),.reset_request(rst),.ppu_clk(ppu));
  HyperBusFixture ram(ck,ckn,cs,rn,dq,rwds);
  integer max_read=0, min_read=1000, checks=0;
  task automatic access(input [15:0] location, input we, input [31:0] value, input [3:0] lanes);
    integer elapsed;
    begin
      @(posedge ppu); #0.1;
      addr=location; wr=we; data=value; sel=lanes; req=1;
      elapsed=0;
      while(ack!==1 && elapsed<60) begin @(posedge u); #0.1; elapsed=elapsed+1; end
      if(ack!==1 || elapsed>=28 || mask!==15)
        $fatal(1,"deadline %0d wr=%b addr=%h",elapsed,we,addr);
      if(!we) begin
        if(rd!==value) $fatal(1,"read %h got %h expected %h delay=%d",addr,rd,value,ram.delay_ps);
        if(elapsed>max_read) max_read=elapsed;
        if(elapsed<min_read) min_read=elapsed;
        checks=checks+1;
      end
      repeat(2) @(posedge ppu);
      if (!ack || (!we && rd!==value)) $fatal(1,"ACK or data dropped");
      #0.1; req=0;
      @(negedge ppu);
      if(ack!==0) $fatal(1,"ACK did not clear");
    end
  endtask
  integer i,j;
  reg [31:0] expected,value;
  reg [15:0] location;
  initial begin
    ram.bad_config=1;
    #105;rst=0;
    wait(ram.cfg==2);
    if (ok) $fatal(1,"accepted bad CR0");
    ram.bad_config=0;
    wait(ok);
    for(i=0;i<96;i=i+1) begin
      location=(i==0) ? 16'hfffc : (i*16'h35c4);
      expected=$urandom;
      access(location,1,expected,15);
      if ({ram.mem[location],ram.mem[location+1],ram.mem[location+2],ram.mem[location+3]}!==expected)
        $fatal(1,"DDR order or address mismatch");
      value=~expected;
      access(location,1,value,i[3:0]);
      for(j=0;j<4;j=j+1) if(i[j]) expected[j*8+:8]=value[j*8+:8];
      ram.delay_ps=1300+(i%12)*500;
      ram.skew_ps=(i%2) ? 100 : -100;
      access(location+i[1:0],0,expected,15);
    end
    // Without two consecutive RWDS pulses the host must see no ACK.
    @(negedge u); ram.drop_data=1; wr=0; req=1;
    repeat(45) begin @(posedge u); if(ack) $fatal(1,"missing strobe"); end
    ram.drop_second=1; ram.drop_data=0;
    repeat(70) begin @(posedge u); if(ack) $fatal(1,"short strobe"); end
    ram.drop_second=0;
    wait(ack); if(rd!==expected) $fatal(1,"retry");
    req=0; wait(!ack);
    @(negedge u); req=1; repeat(9) @(posedge u);
    rst=1; req=0; #120; rst=0; wait(ok);
    access(location,0,expected,15);
    $display("PASS %0d reads, %0d writes, %0d CR0 writes, ACK %0d..%0d user ticks", checks,ram.writes,ram.cfg,min_read,max_read);
    $finish;
  end
  initial begin #600000; $fatal(1,"timeout tick=%d cfg=%d",dut.tick,ram.cfg); end
endmodule
