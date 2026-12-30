// Local PPU/CHR tests do not issue HyperRAM transactions.
module NES4KLiteXHyperRAM #(parameter INIT_HALF_CYCLES=10000)(
 input clk_dram, sys_clk, raw_reset, pll_lock, req,
 input [21:0] req_addr, input [7:0] req_data, input req_we,
 input req_wide, input [31:0] req_wdata,
 output ack, output [7:0] rdata, output [31:0] rword, output [3:0] rmask,
 output init_done, user_clk, output [0:0] ck, ck_n,
 inout [0:0] rwds, inout [7:0] dq, output [0:0] reset_n, cs_n
);
 assign ack=0, rdata=0, rword=0, rmask=0, init_done=pll_lock && !raw_reset,
        user_clk=sys_clk, ck=0, ck_n=1, reset_n=pll_lock && !raw_reset, cs_n=1;
 assign rwds=1'bz, dq=8'bz;
endmodule
