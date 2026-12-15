// Experimental single-port HyperRAM bridge for the Tang Nano 4K NES port.
// Gowin IP settings: x8 HyperRAM, 32-bit user data, 16-byte burst.
module NES4KMemoryController(
 input clk, input ref_clk, input [8:0] cycle,
 input read_cpu, input read_ppu, input write_ppu,
 input [23:0] addr_ppu, input [7:0] din_ppu,
 output wire [7:0] dout_cpu, output wire [7:0] dout_ppu,
 input [23:0] cart_cpu_addr, input [7:0] cart_cpu_din, input cart_cpu_we,
 input cart_cpu_req, input reset, input raw_reset, input clk_dram, input pll_lock,
 input [21:0] cart_cpu_req_addr, input [7:0] cart_cpu_req_data,
 input cart_cpu_req_we, output reg cart_cpu_ack, output wire [7:0] cart_cpu_req_rdata,
 input loader_chr_we, input loader_chr_re, input [12:0] loader_chr_addr, input [7:0] loader_chr_wdata, output wire [7:0] loader_chr_rdata,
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
 output reg [31:0] cart_cpu_req_word,
 output reg [3:0] cart_cpu_req_word_mask,
 // The nametable has no loader port. Sample its address and data on the
 // falling PPU edge, after the PPU has launched the next bus values.
 input ppu_clk
);
 assign dbg_nes_read_addr=0, dbg_nes_read_word=0, dbg_nes_read_lane=0;
 assign dbg_nes_read_seen=0, dbg_cpu_oam_y_trace=0, dbg_cpu_oam_dma_y_trace=0;
 wire [31:0] rd_data; wire rd_data_valid;
 wire [31:0] wr_data; wire [3:0] data_mask;
 wire [21:0] addr; wire cmd, cmd_en, init_calib; wire user_clk;
 reg [31:0] wr_data_r; reg [3:0] data_mask_r; reg [21:0] addr_r;
 reg cmd_r, cmd_en_r;
 assign wr_data=wr_data_r; assign data_mask=data_mask_r; assign addr=addr_r;
 assign cmd=cmd_r; assign cmd_en=cmd_en_r; assign ps_calib=init_calib; assign clk_mctr=user_clk;

 HyperRAM_Memory_Interface_Top hyperram_i(
  .clk(ref_clk),.memory_clk(clk_dram),.pll_lock(pll_lock),.rst_n(~raw_reset),
  .O_hpram_ck(O_hpram_ck),.O_hpram_ck_n(O_hpram_ck_n),
  .IO_hpram_rwds(IO_hpram_rwds),.IO_hpram_dq(IO_hpram_dq),
  .O_hpram_reset_n(O_hpram_reset_n),.O_hpram_cs_n(O_hpram_cs_n),
  .wr_data(wr_data),.rd_data(rd_data),.rd_data_valid(rd_data_valid),
  .addr(addr),.cmd(cmd),.cmd_en(cmd_en),.clk_out(user_clk),
  .data_mask(data_mask),.init_calib(init_calib));

 wire cpu_local=cart_cpu_addr[21:18]==4'hE, ppu_local=addr_ppu[21:18]==4'hC;
 // Mapper 0 maps its complete 8 KiB CHR window at 0x200000.
 wire chr_local=(addr_ppu[21:13]==9'b100000000);
 wire [7:0] cpu_ram_q, ppu_ram_q;
 reg [7:0] dout_cpu_hyper;
 // The JTAG bridge reads the selected HyperRAM lane directly. The ordinary
 // CPU output may be muxed to the CPU-local BSRAM window and is not a safe
 // readback source while the NES core is held in reset during ROM loading.
 assign cart_cpu_req_rdata = dout_cpu_hyper;
 (* ram_style = "block" *) reg [7:0] chr_mem[0:8191];
 reg [7:0] chr_mem_q;
 reg chr_dout_selected;
 assign dout_ppu = chr_dout_selected ? chr_mem_q : ppu_ram_q;
 assign loader_chr_rdata = chr_mem_q;
 wire chr_loader_write = loader_chr_we;
 wire chr_ppu_write = !loader_chr_we && chr_local && write_ppu;
 wire [12:0] chr_read_addr = loader_chr_re ? loader_chr_addr : addr_ppu[12:0];
 wire chr_read_enable = loader_chr_re || (read_ppu && chr_local);
 // A PPU PPUDATA write remains valid for one complete PPU cycle. Delay only
 // the write enable: recognize the request, then commit two clk_system
 // periods later while the existing PPU address/data window is still stable.
 // USER1/JTAG writes stay immediate and retain the shared-port priority.
 reg chr_ppu_write_seen;
 reg chr_ppu_write_pending;
 reg chr_ppu_write_delay;
 wire chr_ppu_write_commit = chr_ppu_write_pending && chr_ppu_write_delay;
 assign dout_cpu = cpu_local ? cpu_ram_q : dout_cpu_hyper;
 Gowin_SP_2KBx8 cpuram(.clk(clk),.reset(1'b0),.oce(1'b1),.ce(cpu_local),.wre(cart_cpu_we),.ad(cart_cpu_addr[10:0]),.din(cart_cpu_din),.dout(cpu_ram_q));
 Gowin_SP_2KBx8 ppuram(.clk(~ppu_clk),.reset(1'b0),.oce(1'b1),.ce(ppu_local),.wre(write_ppu),.ad(addr_ppu[10:0]),.din(din_ppu),.dout(ppu_ram_q));

 // JTAG loading runs while the NES core is held in reset. Loader and PPU
 // therefore share one single-port CHR memory instead of inferring extra
 // BSRAM ports that the 4K device cannot spare. Loader writes retain their
 // original direct path and priority over any PPU write still in flight.
 always @(posedge clk) begin
   if (chr_loader_write)
     chr_mem[loader_chr_addr] <= loader_chr_wdata;
   else if (chr_ppu_write_commit)
     chr_mem[addr_ppu[12:0]] <= din_ppu;
   if (chr_read_enable)
     chr_mem_q <= chr_mem[chr_read_addr];
   if (reset)
     chr_dout_selected <= 1'b0;
   else if (read_ppu) begin
     chr_dout_selected <= chr_local;
   end

   if (reset) begin
     chr_ppu_write_seen <= 1'b0;
     chr_ppu_write_pending <= 1'b0;
     chr_ppu_write_delay <= 1'b0;
   end else if (chr_loader_write) begin
     // A loader transaction owns the single port. Cancel stale PPU work so
     // it cannot overwrite newly loaded CHR bytes after USER1 releases it.
     chr_ppu_write_seen <= chr_ppu_write;
     chr_ppu_write_pending <= 1'b0;
     chr_ppu_write_delay <= 1'b0;
   end else begin
     if (!chr_ppu_write)
       chr_ppu_write_seen <= 1'b0;

     if (chr_ppu_write && !chr_ppu_write_seen && !chr_ppu_write_pending) begin
       chr_ppu_write_seen <= 1'b1;
       chr_ppu_write_pending <= 1'b1;
       chr_ppu_write_delay <= 1'b0;
     end else if (chr_ppu_write_pending) begin
       if (!chr_ppu_write_delay)
         chr_ppu_write_delay <= 1'b1;
       else begin
         chr_ppu_write_pending <= 1'b0;
         chr_ppu_write_delay <= 1'b0;
       end
     end
   end
 end

 reg req_meta, req_sync;
 reg [2:0] state;
 reg [7:0] active_data;
 reg [1:0] beat;
 reg [3:0] lane;
 reg [5:0] command_gap;
 localparam IDLE=0, READ=1, WRITE=2;

 always @(posedge user_clk) begin
   req_meta<=cart_cpu_req;
   req_sync<=req_meta;
   if (reset || !init_calib) begin
     state<=IDLE; req_meta<=0; req_sync<=0; cart_cpu_ack<=0; beat<=0;
     command_gap<=0; cmd_en_r<=0; cmd_r<=0; data_mask_r<=4'hf;
     wr_data_r<=0; addr_r<=0; dout_cpu_hyper<=0;
     cart_cpu_req_word<=0; cart_cpu_req_word_mask<=0;
   end else begin
     cmd_en_r<=0;
     if(command_gap!=0) command_gap<=command_gap-1'b1;
     if (!req_sync) cart_cpu_ack<=0;

     case(state)
       IDLE: if(req_sync && !cart_cpu_ack && command_gap==0) begin
           active_data<=cart_cpu_req_data;
           lane<=cart_cpu_req_addr[3:0];
           // IP address counts 16-bit words; align the byte address to 16B.
           addr_r<={1'b0,cart_cpu_req_addr[21:4],3'b0};
           cmd_r<=cart_cpu_req_we;
           // Beat zero is the first 32-bit word in the burst. Mask it only
           // when the requested byte is in that word; later beats are masked
           // as they are presented in WRITE below.
           data_mask_r<=cart_cpu_req_we && (cart_cpu_req_addr[3:2]==0)?~(4'b0001<<cart_cpu_req_addr[1:0]):4'hf;
           state<=cart_cpu_req_we?WRITE:READ;
           wr_data_r<={4{cart_cpu_req_data}};
           cmd_en_r<=1; beat<=0; command_gap<=6'd15;
       end
       READ: if(rd_data_valid) begin
         if(beat==lane[3:2]) begin
           dout_cpu_hyper<=rd_data[lane[1:0]*8 +: 8];
           cart_cpu_req_word<=rd_data;
           cart_cpu_req_word_mask<=4'b1111;
           cart_cpu_ack<=1;
         end
         beat<=beat+1'b1;
         if(beat==3) state<=IDLE;
       end
       WRITE: begin
         wr_data_r<={4{active_data}};
         // wr_data/data_mask are registered into the IP interface. The mask
         // selected here is consumed alongside the next beat, so compute it
         // one beat ahead (beat 0's mask is initialized with the command).
         data_mask_r <= ((beat + 1'b1)==lane[3:2]) ? ~(4'b0001<<lane[1:0]) : 4'hf;
         if(beat==3) begin state<=IDLE; cart_cpu_ack<=1; end else beat<=beat+1'b1;
       end
       default: state<=IDLE;
     endcase
   end
 end
endmodule
