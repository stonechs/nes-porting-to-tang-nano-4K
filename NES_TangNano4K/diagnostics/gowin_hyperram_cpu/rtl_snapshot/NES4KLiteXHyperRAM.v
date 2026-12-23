// Resource trial only. Gowin IP, 16-byte bursts, 32-bit host interface.
module NES4KLiteXHyperRAM #(parameter INIT_HALF_CYCLES=7500) (
 input wire ref_clk, clk_dram, sys_clk, raw_reset, pll_lock,
 input wire req, input wire [21:0] req_addr, input wire [7:0] req_data,
 input wire req_we, output reg ack, output reg [7:0] rdata,
 output reg [31:0] rword, output reg [3:0] rmask,
 output wire init_done, user_clk,
 output wire [0:0] ck, ck_n, inout wire [0:0] rwds, inout wire [7:0] dq,
 output wire [0:0] reset_n, cs_n, input wire req_wide, input wire [31:0] req_wdata
);
 wire [31:0] rd_data;
 wire rd_valid;
 reg [31:0] wr_data;
 reg [3:0] data_mask;
 reg [21:0] addr;
 reg cmd, cmd_en;
 HyperRAM_Memory_Interface_Top hyperram_i(
  .clk(ref_clk), .memory_clk(clk_dram), .pll_lock(pll_lock), .rst_n(~raw_reset),
  .O_hpram_ck(ck), .O_hpram_ck_n(ck_n), .IO_hpram_rwds(rwds),
  .IO_hpram_dq(dq), .O_hpram_reset_n(reset_n), .O_hpram_cs_n(cs_n),
  .wr_data(wr_data), .rd_data(rd_data), .rd_data_valid(rd_valid),
  .addr(addr), .cmd(cmd), .cmd_en(cmd_en), .clk_out(user_clk),
  .data_mask(data_mask), .init_calib(init_done));
 (* async_reg = "true" *) reg req_meta, req_sync;
 reg [2:0] state;
 reg [7:0] active_data;
 reg [31:0] active_word;
 reg active_wide;
 reg [1:0] beat;
 reg [3:0] lane;
 reg [5:0] command_gap;
 localparam IDLE=0, READ=1, WRITE=2;
 function [3:0] mask_for;
  input [1:0] b;
  input [3:0] l;
  input wide;
  begin
   if (b != l[3:2]) mask_for=4'hf;
   else if (wide) mask_for=4'h0;
   else mask_for=~(4'b0001 << l[1:0]);
  end
 endfunction
 always @(posedge user_clk) begin
  req_meta<=req; req_sync<=req_meta;
  if(raw_reset || !init_done) begin
   state<=IDLE; req_meta<=0; req_sync<=0; ack<=0; beat<=0;
   command_gap<=0; cmd_en<=0; cmd<=0; data_mask<=4'hf;
   wr_data<=0; addr<=0; rdata<=0; rword<=0; rmask<=0;
   active_data<=0; active_word<=0; active_wide<=0; lane<=0;
  end else begin
   cmd_en<=0;
   if(command_gap!=0) command_gap<=command_gap-1'b1;
   if(!req_sync) ack<=0;
   case(state)
    IDLE: if(req_sync && !ack && command_gap==0) begin
     active_data<=req_data; active_word<=req_wdata; active_wide<=req_wide;
     lane<=req_addr[3:0]; addr<={1'b0,req_addr[21:4],3'b0};
     cmd<=req_we; cmd_en<=1; beat<=0; command_gap<=15;
     wr_data<=req_wide ? req_wdata : {4{req_data}};
     data_mask<=req_we ? mask_for(0,req_addr[3:0],req_wide) : 4'hf;
     state<=req_we ? WRITE : READ;
    end
    READ: if(rd_valid) begin
     if(beat==lane[3:2]) begin
      rdata<=rd_data[lane[1:0]*8 +: 8]; rword<=rd_data; rmask<=4'hf; ack<=1;
     end
     beat<=beat+1'b1;
     if(beat==3) state<=IDLE;
    end
    WRITE: begin
     wr_data<=active_wide ? active_word : {4{active_data}};
     data_mask<=mask_for(beat+1'b1,lane,active_wide);
     if(beat==3) begin state<=IDLE; ack<=1; end
     else beat<=beat+1'b1;
    end
    default: state<=IDLE;
   endcase
  end
 end
endmodule
