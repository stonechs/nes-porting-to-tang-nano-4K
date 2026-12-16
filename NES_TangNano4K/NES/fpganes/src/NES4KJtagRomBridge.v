`timescale 1ns/1ps
`default_nettype none
module NES4KJtagRomBridge #(
 parameter ENABLE_DIAGNOSTICS = 1
)(
 input wire clk, input wire reset,
 input wire wb_cyc, input wire wb_we, input wire [31:0] wb_addr, input wire [31:0] wb_wdata,
 output reg [31:0] wb_rdata, output reg wb_ack, output reg wb_error,
 output reg prg_req, output reg [21:0] prg_addr, output reg [7:0] prg_wdata, output reg prg_we,
 input wire prg_ack_async, input wire [7:0] prg_rdata_async,
 output reg chr_we, output reg chr_re, output reg [12:0] chr_addr, output reg [7:0] chr_wdata,
 input wire [7:0] chr_rdata,
 output reg [31:0] mapper_flags, output reg rom_valid,
 input wire [7:0] probe_sample_count,
 input wire [7:0] probe_first_ready_count,
 input wire [7:0] probe_missed_opportunities,
 input wire [7:0] probe_ack_min_ticks,
 input wire [7:0] probe_ack_max_ticks,
 input wire [15:0] probe_ack_sum_ticks,
 input wire [15:0] diag_cpu_pc, input wire [15:0] diag_cpu_addr,
 input wire [8:0] diag_scanline, input wire [8:0] diag_cycle,
 input wire [7:0] diag_ppumask, input wire [1:0] diag_render_enable,
 input wire [14:0] diag_cpu_commit, input wire [15:0] diag_sprite_pixel_count,
 input wire [5:0] diag_runtime_flags
);
 localparam [31:0] CHR_BASE = 32'h0001_0000;
 localparam [31:0] CHR_END  = 32'h0001_2000;
 localparam [31:0] META_FLAGS = 32'h0001_2000;
 localparam [31:0] META_VALID = 32'h0001_2004;
 localparam [31:0] META_ACCESS_PROBE = 32'h0001_2008;
 localparam [31:0] META_ACCESS_PROBE_TICKS = 32'h0001_200c;
 localparam [31:0] META_RUNTIME_CPU = 32'h0001_2010;
 localparam [31:0] META_RUNTIME_PPU = 32'h0001_2014;
 localparam [31:0] META_RUNTIME_STATS = 32'h0001_2018;
 localparam [31:0] META_RUNTIME_FLAGS = 32'h0001_201c;
 // USER1 writes 32-bit words little-endian; "NESL" is 0x4C53454E.
 localparam [31:0] ROM_MAGIC = 32'h4c53_454e;
 localparam [3:0] IDLE=0, PRG_START=1, PRG_WAIT_ACK=2, PRG_WAIT_LOW=3,
                  CHR_START=4, CHR_WAIT=5, CHR_CAPTURE=6, META=7, WB_DONE=8,
                  ACCESS_PROBE=9, RUNTIME_META=10;
 reg [3:0] state;
 reg [31:0] address_q, write_data_q;
 reg write_q;
 reg [1:0] byte_index;
 reg prg_ack_meta, prg_ack_sync;

 always @(posedge clk) begin
   prg_ack_meta <= prg_ack_async;
   prg_ack_sync <= prg_ack_meta;
   if (reset) begin
     state <= IDLE; address_q <= 0; write_data_q <= 0; write_q <= 0;
     byte_index <= 0; prg_req <= 0; prg_addr <= 0; prg_wdata <= 0; prg_we <= 0;
     chr_we <= 0; chr_re <= 0; chr_addr <= 0; chr_wdata <= 0;
     wb_rdata <= 0; wb_ack <= 0; wb_error <= 0;
     mapper_flags <= 0; rom_valid <= 0; prg_ack_meta <= 0; prg_ack_sync <= 0;
   end else begin
     chr_we <= 0; chr_re <= 0;
     case (state)
       IDLE: begin
         wb_ack <= 0; wb_error <= 0; prg_req <= 0;
         if (wb_cyc) begin
           address_q <= wb_addr; write_data_q <= wb_wdata; write_q <= wb_we;
           byte_index <= 0;
           if (wb_addr[1:0] != 0 || wb_addr[31:18] != 0) begin
             wb_error <= 1; state <= WB_DONE;
           end else if (wb_addr < 32'h0001_0000) begin
             state <= PRG_START;
           end else if (wb_addr >= CHR_BASE && wb_addr < CHR_END) begin
             state <= CHR_START;
           end else if (wb_addr == META_FLAGS || wb_addr == META_VALID) begin
             state <= META;
           end else if (ENABLE_DIAGNOSTICS && wb_addr == META_ACCESS_PROBE) begin
             state <= ACCESS_PROBE;
           end else if (ENABLE_DIAGNOSTICS && wb_addr == META_ACCESS_PROBE_TICKS) begin
             state <= ACCESS_PROBE;
           end else if (ENABLE_DIAGNOSTICS && (wb_addr == META_RUNTIME_CPU ||
                        wb_addr == META_RUNTIME_PPU ||
                        wb_addr == META_RUNTIME_STATS ||
                        wb_addr == META_RUNTIME_FLAGS)) begin
             state <= RUNTIME_META;
           end else begin
             wb_error <= 1; state <= WB_DONE;
           end
         end
       end
       PRG_START: begin
         prg_addr <= address_q[21:0] + byte_index;
         prg_wdata <= write_data_q[byte_index*8 +: 8];
         prg_we <= write_q;
         prg_req <= 1;
         state <= PRG_WAIT_ACK;
       end
       PRG_WAIT_ACK: begin
         if (prg_ack_sync) begin
           if (!write_q) wb_rdata[byte_index*8 +: 8] <= prg_rdata_async;
           prg_req <= 0;
           state <= PRG_WAIT_LOW;
         end
       end
       PRG_WAIT_LOW: begin
         if (!prg_ack_sync) begin
           if (byte_index == 3) begin wb_ack <= 1; state <= WB_DONE; end
           else begin byte_index <= byte_index + 1'b1; state <= PRG_START; end
         end
       end
       CHR_START: begin
         // chr_addr is byte-addressed. WB addresses are word-aligned, so
         // convert each 32-bit transaction into four consecutive CHR bytes.
         chr_addr <= (address_q - CHR_BASE) + byte_index;
         chr_wdata <= write_data_q[byte_index*8 +: 8];
         chr_we <= write_q;
         chr_re <= !write_q;
         state <= CHR_WAIT;
       end
       CHR_WAIT: begin
         state <= write_q ? (byte_index == 3 ? WB_DONE : CHR_START) : CHR_CAPTURE;
         if (write_q) begin
           if (byte_index == 3) wb_ack <= 1;
           else byte_index <= byte_index + 1'b1;
         end
       end
       CHR_CAPTURE: begin
         wb_rdata[byte_index*8 +: 8] <= chr_rdata;
         if (byte_index == 3) begin wb_ack <= 1; state <= WB_DONE; end
         else begin byte_index <= byte_index + 1'b1; state <= CHR_START; end
       end
       META: begin
         if (address_q == META_FLAGS) begin
           if (write_q) mapper_flags <= write_data_q;
           else wb_rdata <= mapper_flags;
         end else begin
           if (write_q) rom_valid <= (write_data_q == ROM_MAGIC);
           else wb_rdata <= rom_valid ? ROM_MAGIC : 32'd0;
         end
         wb_ack <= 1; state <= WB_DONE;
       end
       ACCESS_PROBE: begin
         if (write_q) begin
           wb_error <= 1;
         end else begin
           if (address_q == META_ACCESS_PROBE)
             wb_rdata <= {8'h00, probe_missed_opportunities,
                          probe_first_ready_count, probe_sample_count};
           else
             wb_rdata <= {probe_ack_max_ticks, probe_ack_min_ticks,
                          probe_ack_sum_ticks};
         end
         wb_ack <= 1; state <= WB_DONE;
       end
       RUNTIME_META: begin
         if (write_q) begin
           wb_error <= 1;
         end else if (address_q == META_RUNTIME_CPU) begin
           wb_rdata <= {diag_cpu_pc, diag_cpu_addr};
         end else if (address_q == META_RUNTIME_PPU) begin
           wb_rdata <= {diag_scanline, diag_cycle, diag_ppumask,
                        diag_render_enable, diag_runtime_flags[3:0]};
         end else if (address_q == META_RUNTIME_STATS) begin
           wb_rdata <= {1'b0, diag_cpu_commit, diag_sprite_pixel_count};
         end else begin
           wb_rdata <= {26'b0, diag_runtime_flags};
         end
         wb_ack <= 1; state <= WB_DONE;
       end
       WB_DONE: begin
         if (!wb_cyc) begin wb_ack <= 0; wb_error <= 0; state <= IDLE; end
       end
       default: begin wb_error <= 1; state <= WB_DONE; end
     endcase
   end
 end
endmodule
`default_nettype wire
