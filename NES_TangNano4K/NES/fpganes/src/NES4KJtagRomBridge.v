`timescale 1ns/1ps
`default_nettype none
module NES4KJtagRomBridge #(
 parameter ENABLE_DIAGNOSTICS = 1,
 parameter ENABLE_ACCESS_PROBE = 0,
 parameter [31:0] RESET_FLAGS = 0
)(
 input wire clk, input wire reset,
`ifdef NES_4K_CPU_CART
 input wire sys_meta_we, sys_valid, input wire [31:0] sys_flags,
`endif
 input wire wb_cyc, input wire wb_we, input wire [31:0] wb_addr, input wire [31:0] wb_wdata,
 output reg [31:0] wb_rdata, output wire wb_ack, output reg wb_error,
 output wire prg_req, output wire [21:0] prg_addr, output wire [31:0] prg_wdata, output wire prg_we,
 input wire prg_ack_async, input wire [31:0] prg_rdata_async,
 output wire chr_we, output wire chr_re, output wire [12:0] chr_addr, output wire [31:0] chr_wdata,
 input wire [31:0] chr_rdata,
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
                  CHR_START=4, CHR_WAIT=5, META=7, WB_DONE=8,
                  ACCESS_PROBE=9, RUNTIME_META=10, WB_REJECT=11;
 reg [3:0] state;
 reg prg_ack_meta, prg_ack_sync;
 assign prg_req = state == PRG_WAIT_ACK;
 assign wb_ack = (state == PRG_WAIT_ACK && prg_ack_sync) || state == WB_DONE;
 // The USER1 master holds the address, direction and data until ACK.
 // Route the stable payload directly to PRG, CHR and metadata.
 // Page only the PRG window. The capability signature lets the host reject
 // an old bitstream before staging any banked game. META writes restore page 0.
 localparam [31:0] META_PAGE = 32'h0001_2020;
 reg [1:0] prg_page;
 wire sel_page = wb_addr == META_PAGE;
 assign prg_addr = {4'd0, prg_page, wb_addr[15:2], 2'b00};
 assign prg_wdata = wb_wdata;
 assign prg_we = wb_we;
 assign chr_addr = {wb_addr[12:2], 2'b00};
 assign chr_wdata = prg_wdata;
 assign chr_we = state == CHR_START && wb_we;
 // Keep the loader's CHR read port selected through the master's ACK edge.
 assign chr_re = !wb_we && (state == CHR_START || state == CHR_WAIT ||
                 (state == WB_DONE && wb_cyc && wb_addr >= CHR_BASE && wb_addr < CHR_END));

 // The master samples this one-hot mux with ACK. The USER1 loader retains
 // the word until Capture-DR; the bridge needs no second 32-bit register.
 wire sel_prg = wb_addr[31:16] == 16'd0;
 wire sel_chr = wb_addr >= CHR_BASE && wb_addr < CHR_END;
 wire sel_flags = wb_addr == META_FLAGS;
 wire sel_valid = wb_addr == META_VALID && rom_valid;
 wire sel_probe = (ENABLE_DIAGNOSTICS || ENABLE_ACCESS_PROBE) && wb_addr == META_ACCESS_PROBE;
 wire sel_ticks = (ENABLE_DIAGNOSTICS || ENABLE_ACCESS_PROBE) && wb_addr == META_ACCESS_PROBE_TICKS;
 wire [31:0] runtime_data;
 generate if (ENABLE_DIAGNOSTICS) begin : gen_runtime_read
   assign runtime_data =
     ({32{wb_addr == META_RUNTIME_CPU}} & {diag_cpu_pc, diag_cpu_addr}) |
     ({32{wb_addr == META_RUNTIME_PPU}} & {diag_scanline, diag_cycle, diag_ppumask,
                                          diag_render_enable, diag_runtime_flags[3:0]}) |
     ({32{wb_addr == META_RUNTIME_STATS}} & {1'b0, diag_cpu_commit, diag_sprite_pixel_count}) |
     ({32{wb_addr == META_RUNTIME_FLAGS}} & {26'b0, diag_runtime_flags});
 end else begin : gen_no_runtime_read
   assign runtime_data = 32'd0;
 end endgenerate
 always @* wb_rdata = ({32{sel_prg}} & prg_rdata_async) |
                     ({32{sel_chr}} & chr_rdata) |
                     ({32{sel_flags}} & mapper_flags) |
                     ({32{sel_page}} & {24'h4d4150,6'd0,prg_page}) |
                     ({32{sel_valid}} & ROM_MAGIC) |
                     ({32{sel_probe}} & {8'h00, probe_missed_opportunities, probe_first_ready_count, probe_sample_count}) |
                     ({32{sel_ticks}} & {probe_ack_max_ticks, probe_ack_min_ticks, probe_ack_sum_ticks}) |
                     runtime_data;

 always @(posedge clk) begin
   prg_ack_meta <= prg_ack_async;
   prg_ack_sync <= prg_ack_meta;
   if (reset) begin
     state <= IDLE;
     wb_error <= 0;
     prg_page <= 0; mapper_flags <= RESET_FLAGS; rom_valid <= 0; prg_ack_meta <= 0; prg_ack_sync <= 0;
   end else begin
     case (state)
       IDLE: begin
         wb_error <= 0;
         if (wb_cyc) begin
           if (wb_addr[1:0] != 0 || wb_addr[31:18] != 0) begin
             wb_error <= 1; state <= WB_REJECT;
           end else if (wb_addr < 32'h0001_0000) begin
             state <= PRG_START;
           end else if (wb_addr >= CHR_BASE && wb_addr < CHR_END) begin
             state <= CHR_START;
           end else if (wb_addr == META_FLAGS || wb_addr == META_VALID ||
                        (sel_page && (!wb_we || wb_wdata[31:2] == 0))) begin
             state <= META;
           end else if ((ENABLE_DIAGNOSTICS || ENABLE_ACCESS_PROBE) && wb_addr == META_ACCESS_PROBE) begin
             state <= ACCESS_PROBE;
           end else if ((ENABLE_DIAGNOSTICS || ENABLE_ACCESS_PROBE) && wb_addr == META_ACCESS_PROBE_TICKS) begin
             state <= ACCESS_PROBE;
           end else if (ENABLE_DIAGNOSTICS && (wb_addr == META_RUNTIME_CPU ||
                        wb_addr == META_RUNTIME_PPU ||
                        wb_addr == META_RUNTIME_STATS ||
                        wb_addr == META_RUNTIME_FLAGS)) begin
             state <= RUNTIME_META;
           end else begin
             wb_error <= 1; state <= WB_REJECT;
           end
         end
       end
       PRG_START: begin
         state <= PRG_WAIT_ACK;
       end
       PRG_WAIT_ACK: begin
         // Keep the HyperRAM response owned until the master samples ACK.
         if (wb_ack && !wb_cyc) begin
           state <= PRG_WAIT_LOW;
         end
       end
       PRG_WAIT_LOW: begin
         if (!prg_ack_sync) state <= IDLE;
       end
       // CHR RAM samples the word on the falling PPU edge.
       CHR_START: state <= CHR_WAIT;
       CHR_WAIT: begin
         state <= WB_DONE;
       end
       META: begin
         if (wb_we) prg_page <= sel_page ? wb_wdata[1:0] : 2'd0;
         if (wb_addr == META_FLAGS) begin
           if (wb_we) mapper_flags <= prg_wdata;
         end else begin
           if (wb_we && !sel_page) rom_valid <= (prg_wdata == ROM_MAGIC);
         end
         state <= WB_DONE;
       end
       ACCESS_PROBE: begin
         if (wb_we) begin
           wb_error <= 1;
         end
         state <= WB_DONE;
       end
       RUNTIME_META: begin
         if (wb_we) begin
           wb_error <= 1;
         end
         state <= WB_DONE;
       end
       WB_DONE: begin
         if (!wb_cyc) begin wb_error <= 0; state <= IDLE; end
       end
       WB_REJECT: begin
         if (!wb_cyc) begin wb_error <= 0; state <= IDLE; end
       end
       default: begin wb_error <= 1; state <= WB_REJECT; end
     endcase
`ifdef NES_4K_CPU_CART
     // A CPU cartridge handoff can coincide with a read of the old metadata.
     // Keep the bus state machine independent so its ACK is never lost.
     if (sys_meta_we) begin
       prg_page <= 0; mapper_flags <= sys_flags;
       rom_valid <= sys_valid;
     end
`endif
   end
 end
endmodule
`default_nettype wire
