// Experimental single-port HyperRAM bridge for the Tang Nano 4K NES port.
// Both PHYs use an aligned 32-bit request and a held level ACK.
module NES4KMemoryController #(
 parameter NROM_PRG = 0
)(
 input clk, input ref_clk, input [8:0] cycle,
 input read_cpu, input read_ppu, input write_ppu,
 input [23:0] addr_ppu, input [7:0] din_ppu,
 output wire [7:0] dout_cpu, output wire [7:0] dout_ppu,
 input [23:0] cart_cpu_addr, input [7:0] cart_cpu_din, input cart_cpu_we,
 input cart_cpu_req, input reset, input raw_reset, input clk_dram, input pll_lock,
 input [21:0] cart_cpu_req_addr, input [7:0] cart_cpu_req_data,
 input cart_cpu_req_we, output wire cart_cpu_ack, output wire [7:0] cart_cpu_req_rdata,
 input loader_chr_we, input loader_chr_re, input [12:0] loader_chr_addr, input [31:0] loader_chr_wdata, output wire [31:0] loader_chr_rdata,
 output ps_calib, output clk_mctr,
 output [0:0] O_hpram_ck, output [0:0] O_hpram_ck_n,
 inout [0:0] IO_hpram_rwds, inout [7:0] IO_hpram_dq,
 output [0:0] O_hpram_reset_n, output [0:0] O_hpram_cs_n,
 // Retained as zero-valued compatibility ports for archived testbenches.
 input dbg_nes_read_enable, output wire [21:0] dbg_nes_read_addr,
 output wire [31:0] dbg_nes_read_word, output wire [1:0] dbg_nes_read_lane,
 output wire dbg_nes_read_seen,
 input dbg_ppu_frame_start, input dbg_oam_dma_start,
 input [7:0] dbg_oam_dma_page,
 output wire [41:0] dbg_cpu_oam_y_trace,
 output wire [41:0] dbg_cpu_oam_dma_y_trace,
 output wire [31:0] cart_cpu_req_word,
 output wire [3:0] cart_cpu_req_word_mask,
 // The nametable has no loader port. Sample its address and data on the
 // falling PPU edge, after the PPU has launched the next bus values.
 input ppu_clk,
 input loader_prg_wide, input [31:0] loader_prg_wdata
);
 assign dbg_nes_read_addr=0, dbg_nes_read_word=0, dbg_nes_read_lane=0;
 assign dbg_nes_read_seen=0, dbg_cpu_oam_y_trace=0, dbg_cpu_oam_dma_y_trace=0;
 wire init_calib;
 wire [7:0] bridge_rdata;
 wire [31:0] bridge_word;
 wire [3:0] bridge_mask;
 assign ps_calib=init_calib;
 wire gowin_user_clk;
 assign clk_mctr=gowin_user_clk;
 // Only the loader can write NROM PRG. Keep byte writes for generic clients.
 wire bridge_we = cart_cpu_req_we && (!NROM_PRG || loader_prg_wide);
 wire [31:0] bridge_wdata = (NROM_PRG || loader_prg_wide) ? loader_prg_wdata : {4{cart_cpu_req_data}};
 wire [3:0] bridge_sel = (NROM_PRG || loader_prg_wide) ? 4'hf : (4'b0001 << cart_cpu_req_addr[1:0]);
 assign bridge_rdata=bridge_word[cart_cpu_req_addr[1:0]*8 +: 8];
`ifdef NES_4K_COMPACT_PHY
 NES4KCompactHyperRAM compact_bridge (
`else
 NES4KGowinHyperRAM gowin_bridge (
   .ref_clk(ref_clk),
`endif
   .clk_dram(clk_dram), .raw_reset(raw_reset), .pll_lock(pll_lock),
   .req(cart_cpu_req), .req_addr(cart_cpu_req_addr), .req_we(bridge_we),
   .req_sel(bridge_sel), .req_wdata(bridge_wdata),
   .ack(cart_cpu_ack), .rword(bridge_word), .rmask(bridge_mask),
   .init_done(init_calib), .user_clk(gowin_user_clk),
   .ck(O_hpram_ck), .ck_n(O_hpram_ck_n), .rwds(IO_hpram_rwds), .dq(IO_hpram_dq),
   .reset_n(O_hpram_reset_n), .cs_n(O_hpram_cs_n));

 wire cpu_local=cart_cpu_addr[21:18]==4'hE, ppu_local=addr_ppu[21:18]==4'hC;
 // Mapper 0 maps its complete 8 KiB CHR window at 0x200000.
 wire chr_local=(addr_ppu[21:13]==9'b100000000);
 wire [7:0] cpu_ram_q, ppu_ram_q;
 wire [7:0] dout_cpu_hyper = bridge_rdata;
 assign cart_cpu_req_word=bridge_word, cart_cpu_req_word_mask=bridge_mask;
 // The JTAG bridge reads the selected HyperRAM lane directly. The ordinary
 // CPU output may be muxed to the CPU-local BSRAM window and is not a safe
 // readback source while the NES core is held in reset during ROM loading.
 assign cart_cpu_req_rdata = dout_cpu_hyper;
 // CHR is word-addressed for USER1 and byte-addressed for the PPU.
 // Four independent byte enables allow a single aligned loader operation.
 (* ram_style = "block" *) reg [31:0] chr_mem[0:2047];
 reg [31:0] chr_word_q;
 reg [1:0] chr_lane_q;
 reg chr_dout_selected;
 wire [10:0] chr_port_addr = (loader_chr_we || loader_chr_re) ?
                             loader_chr_addr[12:2] : addr_ppu[12:2];
 assign dout_ppu = chr_dout_selected ? chr_word_q[chr_lane_q*8 +: 8] : ppu_ram_q;
 assign loader_chr_rdata = chr_word_q;
 // The loader owns the CHR port while the NES is held in reset.
 assign dout_cpu = cpu_local ? cpu_ram_q : dout_cpu_hyper;
 Gowin_SP_2KBx8 cpuram(.clk(~ppu_clk),.reset(1'b0),.oce(1'b1),.ce(cpu_local),.wre(cart_cpu_we),.ad(cart_cpu_addr[10:0]),.din(cart_cpu_din),.dout(cpu_ram_q));
 Gowin_SP_2KBx8 ppuram(.clk(~ppu_clk),.reset(1'b0),.oce(1'b1),.ce(ppu_local),.wre(write_ppu),.ad(addr_ppu[10:0]),.din(din_ppu),.dout(ppu_ram_q));

 genvar lane;
 generate for (lane=0; lane<4; lane=lane+1) begin : gen_chr_lane
   always @(negedge ppu_clk) begin
     if (loader_chr_we)
       chr_mem[chr_port_addr][lane*8 +: 8] <= loader_chr_wdata[lane*8 +: 8];
     else if (!loader_chr_re && chr_local && write_ppu && addr_ppu[1:0] == lane)
       chr_mem[chr_port_addr][lane*8 +: 8] <= din_ppu;
     if (loader_chr_re || (read_ppu && chr_local))
       chr_word_q[lane*8 +: 8] <= chr_mem[chr_port_addr][lane*8 +: 8];
   end
 end endgenerate
 always @(negedge ppu_clk) begin
   if (read_ppu && chr_local && !loader_chr_we && !loader_chr_re)
     chr_lane_q <= addr_ppu[1:0];
   if (reset)
     chr_dout_selected <= 1'b0;
   else if (read_ppu)
     chr_dout_selected <= chr_local;
 end

endmodule
