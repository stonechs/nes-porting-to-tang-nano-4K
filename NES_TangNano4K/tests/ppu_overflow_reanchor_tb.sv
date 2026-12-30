`timescale 1ns/1ps
module ppu_overflow_reanchor_tb;
reg clk=0,rst=1,start=0,rd=0,wr=0; always #5 clk=~clk;
reg [2:0] a=0; reg [7:0] d=0; wire [7:0] q; wire [8:0] y,x; integer i,exits=0;
PPU p(.clk(clk),.ce(1'b1),.reset(rst),.frame_start(start),.ain(a),.din(d),.read(rd),.write(wr),.vram_din(8'd0),.dout(q),.scanline(y),.cycle(x));
always @(posedge clk) if (p.exiting_vblank) exits=exits+1;
task tick; begin @(posedge clk); #1; end endtask
task put(input [2:0] adr,input [7:0] val); begin a=adr;d=val;wr=1;tick();wr=0;end endtask
initial begin
 repeat(3) tick();rst=0; put(3,0);for(i=0;i<256;i=i+1) put(4,i<36?0:255);
 put(1,8'h18); start=1; tick();start=0;a=2;
 for(i=1;i<89286;i=i+1) begin
  if(i==1000) begin $display("PPU before blank y=%d x=%d overflow=%b",y,x,q[5]);put(1,0);a=2;end
  else tick();
 end
 $display("PPU before anchor y=%d x=%d status[7:5]=%b exits=%d",y,x,q[7:5],exits);
 start=1;tick();start=0;rd=1;
 $display("PPU after anchor y=%d x=%d status[7:5]=%b exits=%d",y,x,q[7:5],exits);
 if(q[5]!==0) $fatal(1,"overflow failed to clear on anchor");
 tick();rd=0;repeat(89286)tick();
 if(q[5]!==0) $fatal(1,"overflow unexpectedly set while rendering disabled");
 $display("PPU next frame without anchor y=%d x=%d overflow=%b exits=%d",y,x,q[5],exits);
 repeat(64)tick();$display("PPU native exit y=%d x=%d overflow=%b exits=%d",y,x,q[5],exits);
 if(q[5]!==0) $fatal(1,"native exit");
 $finish;
end
endmodule
