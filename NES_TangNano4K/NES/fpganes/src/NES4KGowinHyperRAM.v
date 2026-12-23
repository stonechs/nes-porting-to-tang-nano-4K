// Gowin HyperRAM IP adapter. Host transactions carry one aligned 32-bit word.
// The generated IP uses a fixed 16-byte burst. Mask the other three beats.
module NES4KGowinHyperRAM (
 input wire ref_clk, input wire clk_dram, input wire raw_reset, input wire pll_lock,
 input wire req, input wire [21:0] req_addr, input wire req_we,
 input wire [31:0] req_wdata, input wire [3:0] req_sel,
 output reg ack, output reg [31:0] rword, output wire [3:0] rmask,
 output wire init_done, output wire user_clk,
 output wire [0:0] ck, ck_n, inout wire [0:0] rwds, inout wire [7:0] dq,
 output wire [0:0] reset_n, cs_n
);
 wire [31:0] rd_data;
 wire rd_valid;
 // Each read returns a complete aligned word. ACK qualifies its validity.
 assign rmask=4'hf;
 wire [31:0] wr_data = req_wdata;
 reg [3:0] data_mask;
 wire [21:0] addr = {1'b0,req_addr[21:4],3'b000};
 reg cmd, cmd_en;

 HyperRAM_Memory_Interface_Top hyperram_i (
  .clk(ref_clk), .memory_clk(clk_dram), .pll_lock(pll_lock), .rst_n(~raw_reset),
  .O_hpram_ck(ck), .O_hpram_ck_n(ck_n), .IO_hpram_rwds(rwds),
  .IO_hpram_dq(dq), .O_hpram_reset_n(reset_n), .O_hpram_cs_n(cs_n),
  .wr_data(wr_data), .rd_data(rd_data), .rd_data_valid(rd_valid),
  .addr(addr), .cmd(cmd), .cmd_en(cmd_en), .clk_out(user_clk),
  .data_mask(data_mask), .init_calib(init_done)
 );

 localparam IDLE=2'd0, READ=2'd1, WRITE=2'd2, WAIT_DROP=2'd3;
 reg [1:0] state, beat, word_lane;
 reg [3:0] write_sel;
 reg [4:0] command_gap;
 reg ack_ready;
 (* async_reg = "true" *) reg req_meta, req_sync;

 // REQ and its payload remain stable until ACK, then REQ must drop.
 // The IP address is in 16-bit units. Each command starts on a 16-byte boundary.
 function [3:0] mask_for;
  input [1:0] burst_beat, selected_word;
  input [3:0] sel;
  begin
   mask_for = burst_beat == selected_word ? ~sel : 4'hf;
  end
 endfunction

 // Publish ACK one user-clock edge after the response register is written.
 // This gives the related NES clock a stable response before it can consume it.
 always @(posedge user_clk) begin
  if (raw_reset || !pll_lock || !init_done) ack <= 1'b0;
  else ack <= ack_ready;
 end

 always @(posedge user_clk) begin
  if (raw_reset || !pll_lock || !init_done) begin
   req_meta<=0; req_sync<=0; state<=IDLE; ack_ready<=0;
   beat<=0; word_lane<=0; write_sel<=0; command_gap<=0;
   data_mask<=4'hf; cmd<=0; cmd_en<=0;

  end else begin
   req_meta<=req; req_sync<=req_meta;
   cmd_en<=0;
   if (command_gap!=0) command_gap<=command_gap-1'b1;
   case (state)
    IDLE: if (req_sync && command_gap==0) begin
     word_lane<=req_addr[3:2]; write_sel<=req_sel;
     data_mask<=req_we ? mask_for(2'd0,req_addr[3:2],req_sel) : 4'hf;
     cmd<=req_we; cmd_en<=1; beat<=0; command_gap<=15;
     if (req_we) state<=WRITE; else state<=READ;
    end
    READ: if (rd_valid) begin
     if (beat==word_lane) begin rword<=rd_data; ack_ready<=1; end
     if (beat==3) begin beat<=0; state<=WAIT_DROP; end
     else beat<=beat+1'b1;
    end
    WRITE: begin
     data_mask<=mask_for(beat+2'd1,word_lane,write_sel);
     if (beat==3) begin
      data_mask<=4'hf; ack_ready<=1; beat<=0; state<=WAIT_DROP;
     end else beat<=beat+1'b1;
    end
    // Keep ACK asserted until the complete burst ends and REQ is low.
    WAIT_DROP: if (!req_sync) begin ack_ready<=0; state<=IDLE; end
   endcase
  end
 end
endmodule
