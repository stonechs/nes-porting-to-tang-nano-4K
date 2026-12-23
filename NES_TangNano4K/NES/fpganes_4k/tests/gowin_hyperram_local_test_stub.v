// Local PPU/CHR tests do not issue HyperRAM transactions.
module NES4KGowinHyperRAM (
 input ref_clk, clk_dram, raw_reset, pll_lock, req,
 input [21:0] req_addr, input req_we, input [31:0] req_wdata, input [3:0] req_sel,
 output ack, output [31:0] rword, output [3:0] rmask,
 output init_done, user_clk, output [0:0] ck, ck_n,
 inout [0:0] rwds, inout [7:0] dq, output [0:0] reset_n, cs_n
);
 assign ack=0, rword=0, rmask=0, init_done=pll_lock && !raw_reset,
        user_clk=clk_dram, ck=0, ck_n=1, reset_n=pll_lock && !raw_reset, cs_n=1;
 assign rwds=1'bz, dq=8'bz;
endmodule
