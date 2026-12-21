 // LiteX HyperRAM bridge. clk_dram is the continuous 75 MHz PHY clock.
module hyperram_safe_bridge #(parameter INIT_HALF_CYCLES=7500) (
 input wire clk_dram, input wire sys_clk, input wire raw_reset, input wire pll_lock,
 input wire req, input wire [21:0] req_addr, input wire [7:0] req_data, input wire req_we,
 output reg ack, output reg [7:0] rdata, output reg [31:0] rword, output reg [3:0] rmask,
 output wire init_done, output wire user_clk,
 output wire [0:0] ck, output wire [0:0] ck_n, inout wire [0:0] rwds,
 inout wire [7:0] dq, output wire [0:0] reset_n, output wire [0:0] cs_n,
 input wire req_wide, input wire [31:0] req_wdata
);
 wire rst = raw_reset || !pll_lock;
 assign user_clk = sys_clk;

 // Hold the memory in reset for 200 us after PLL lock, then allow
 // another 200 us for recovery. sys_clk runs at 37.5 MHz.
 reg [14:0] init_count;
 always @(posedge sys_clk or posedge rst) begin
   if (rst) init_count <= 0;
   else if (init_count < 2*INIT_HALF_CYCLES) init_count <= init_count + 1'b1;
 end
 wire hr_reset_req = init_count < INIT_HALF_CYCLES;
 assign init_done = init_count == 2*INIT_HALF_CYCLES;

 wire hr_clk, hr_rst_n, hr_cs_n, dq_oe, rwds_oe, rwds_o;
 wire [7:0] dq_o;
 assign ck[0] = hr_clk;
 assign ck_n[0] = ~hr_clk;
 assign reset_n[0] = hr_rst_n;
 assign cs_n[0] = hr_cs_n;
 assign dq = dq_oe ? dq_o : 8'bz;
 assign rwds[0] = rwds_oe ? rwds_o : 1'bz;

 (* async_reg = "true" *) reg req_meta, req_sync;
 reg [21:0] addr_q;
 reg [7:0] data_q;
 reg we_q, wide_q;
 reg [31:0] wdata_q;
 localparam IDLE=0, BUS=1, WAIT_DROP=2, WAIT_CLEAR=3;
 reg [1:0] state;
 wire bus_ack;
 wire [31:0] bus_rdata;
 wire bus_active = state == BUS;
 wire [31:0] bus_wdata = wide_q ? wdata_q : {4{data_q}};
 wire [3:0] bus_sel = (we_q && !wide_q) ? (4'b0001 << addr_q[1:0]) : 4'hf;

 litex_hyperram_safe_core core (
   .hr_clk(hr_clk), .hr_rst_n(hr_rst_n), .hr_cs_n(hr_cs_n),
   .hr_dq_o(dq_o), .hr_dq_i(dq), .hr_dq_oe(dq_oe),
   .hr_rwds_o(rwds_o), .hr_rwds_i(rwds[0]), .hr_rwds_oe(rwds_oe),
   .hr_reset_req(hr_reset_req),
   .bus_adr({10'b0, addr_q[21:2]}), .bus_dat_w(bus_wdata), .bus_dat_r(bus_rdata),
   .bus_sel(bus_sel), .bus_cyc(bus_active), .bus_stb(bus_active),
   .bus_ack(bus_ack), .bus_we(we_q), .bus_cti(3'b000), .bus_bte(2'b00),
   .sys_clk(sys_clk), .sys_rst(rst), .sys2x_clk(clk_dram), .sys2x_rst(rst)
 );

 // The requester holds its payload stable until ACK and drops REQ
 // before starting another transfer. Capture only after synchronized REQ.
 always @(posedge sys_clk or posedge rst) begin
   if (rst) begin
     req_meta<=0; req_sync<=0; state<=IDLE; ack<=0;
     addr_q<=0; data_q<=0; we_q<=0; wide_q<=0; wdata_q<=0; rdata<=0; rword<=0; rmask<=0;
   end else begin
     req_meta<=req; req_sync<=req_meta;
     case (state)
       IDLE: if (init_done && req_sync) begin
         addr_q<=req_addr; data_q<=req_data; we_q<=req_we;
         if (req_wide) wide_q<=1; else wide_q<=0;
         wdata_q<=req_wdata; state<=BUS;
       end
       BUS: if (bus_ack) begin
         rdata<=bus_rdata[addr_q[1:0]*8 +: 8];
         rword<=bus_rdata; rmask<=we_q ? 4'b0000 : 4'b1111;
         ack<=1; state<=WAIT_DROP;
       end
       WAIT_DROP: if (!req_sync) begin ack<=0; state<=WAIT_CLEAR; end
       WAIT_CLEAR: if (!bus_ack) state<=IDLE;
     endcase
   end
 end
endmodule
