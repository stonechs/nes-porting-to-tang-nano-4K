// Single-word x8 HyperRAM port for the 4K NROM system. The PLL runs at
// 150 MHz. OSER4 generates one 75 MHz CK and two data bytes per user tick.
module NES4KCompactHyperRAM #(parameter INIT_TICKS=16384) (
 input wire clk_dram, input wire raw_reset, input wire pll_lock,
 input wire req, input wire [21:0] req_addr, input wire req_we,
 input wire [31:0] req_wdata, input wire [3:0] req_sel,
 output reg ack, output reg [31:0] rword, output wire [3:0] rmask,
 output wire init_done, output wire user_clk,
 output wire [0:0] ck, ck_n, inout wire [0:0] rwds, inout wire [7:0] dq,
 output wire [0:0] reset_n, cs_n
);
 wire rst = raw_reset || !pll_lock;
 CLKDIV #(.DIV_MODE("2")) div2(.CLKOUT(user_clk), .HCLKIN(clk_dram),
                                .RESETN(!rst), .CALIB(1'b0));
 // Hold RESET# low and then wait again for recovery (218 us each).
 wire recovered;
 generate if (INIT_TICKS == 16384) begin : startup
   // A 32767-state XNOR sequence from zero. Release RESET# after
   // 16384 ticks and accept requests one tick after returning to zero.
   reg [14:0] phase_count;
   reg released, ready;
   always @(posedge user_clk or posedge rst) begin
     if (rst) begin phase_count<=0; released<=0; ready<=0; end
     else if (!ready) begin
       phase_count <= {phase_count[13:0],~(phase_count[14]^phase_count[13])};
       if (phase_count == 15'h7F80) released<=1;
       if (released && phase_count == 0) ready<=1;
     end
   end
   assign reset_n[0] = released;
   assign recovered = ready;
 end else begin : short_startup
   reg [15:0] warmup = 0;
   always @(posedge user_clk or posedge rst)
     if (rst) warmup <= 0;
     else if (!recovered) warmup <= warmup + 1'b1;
   assign reset_n[0] = warmup >= INIT_TICKS;
   assign recovered = warmup >= 2*INIT_TICKS;
 end endgenerate
 reg configured, verify_cr, cr_ok;
 assign init_done = recovered && configured;
 assign rmask = 4'hf;

 // The host holds the address, direction and word through ACK.
 (* async_reg = "true" *) reg req_meta, req_sync;
 reg [4:0] tick;
 reg writing;
 // Program CR0 before allowing any PRG access. A register write is
 // unmasked and follows the last CA byte immediately. No flash is used.
 // CR0[7:4]=0000 selects latency 5, bit 3 forces double latency.
 localparam [15:0] CR0 = 16'h8F0F;
 localparam [4:0] FIRST_WRITE = 13; // CA starts at 1, then 2 + 2*5 CK
 wire setup_cr = !configured && !verify_cr;
 wire start = recovered && tick==0 && (!configured || (req_sync && !ack));
 // Drive CS one tick beyond the last CK. All limits are constant.
 wire burst = tick != 0 && (setup_cr ? tick <= 4 : writing ? tick <= 14 : tick <= 18);
 wire run = start || (tick != 0 && (setup_cr ? tick <= 5 : writing ? tick <= 15 : tick <= 19));
 wire sending = tick >= 1 && tick <= (setup_cr ? 4 : 3);
 wire write_data = !setup_cr && writing && (tick == FIRST_WRITE || tick == FIRST_WRITE+1);
 wire [47:0] ca = setup_cr ? 48'h6000_0100_0000 :
                  verify_cr ? 48'hE000_0100_0000 :
                  {~writing,2'b01,11'b0,req_addr[21:4],13'b0,req_addr[3:2],1'b0};
 wire [15:0] pair = tick == 1 ? ca[47:32] :
                    tick == 2 ? ca[31:16] :
                    tick == 3 ? ca[15:0] :
                    setup_cr ? CR0 :
                    tick[0] ? req_wdata[31:16] : req_wdata[15:0];
 wire [1:0] mask = tick[0] ? ~req_sel[3:2] : ~req_sel[1:0];

 // CK transitions are centered between data transitions. CS# goes low
 // one full CK before CA and remains low through the last falling edge.
 wire [8:0] a = {mask[1],pair[15:8]};
 wire [8:0] b = {mask[0],pair[7:0]};
 wire [8:0] oe = {write_data,{8{sending || write_data}}};
 wire [8:0] pad_i, pad_o, pad_z;
 wire [8:0] q0,q1,q2,q3;
 OSER4 ck_out(.PCLK(user_clk),.FCLK(clk_dram),.RESET(rst),
   .D0(1'b0),.D1(burst),.D2(burst),.D3(1'b0),.TX0(1'b0),.TX1(1'b0),.Q0(ck[0]),.Q1());
 OSER4 ckn_out(.PCLK(user_clk),.FCLK(clk_dram),.RESET(rst),
   .D0(1'b1),.D1(!burst),.D2(!burst),.D3(1'b1),.TX0(1'b0),.TX1(1'b0),.Q0(ck_n[0]),.Q1());
 OSER4 cs_out(.PCLK(user_clk),.FCLK(clk_dram),.RESET(rst),
   .D0(!run),.D1(!run),.D2(!run),.D3(!run),.TX0(1'b0),.TX1(1'b0),.Q0(cs_n[0]),.Q1());
 genvar i;
 generate for (i=0;i<9;i=i+1) begin: lane
   OSER4 tx(.PCLK(user_clk),.FCLK(clk_dram),.RESET(rst),
     .D0(a[i]),.D1(a[i]),.D2(b[i]),.D3(b[i]),.TX0(!oe[i]),.TX1(!oe[i]),
     .Q0(pad_o[i]),.Q1(pad_z[i]));
   if (i==8) begin: strobe
     IOBUF buf_io(.I(pad_o[i]),.OEN(pad_z[i]),.O(pad_i[i]),.IO(rwds[0]));
   end else begin: data
     IOBUF buf_io(.I(pad_o[i]),.OEN(pad_z[i]),.O(pad_i[i]),.IO(dq[i]));
   end
   IDES4 rx(.PCLK(user_clk),.FCLK(clk_dram),.RESET(rst),.CALIB(1'b0),
     .D(pad_i[i]),.Q0(q0[i]),.Q1(q1[i]),.Q2(q2[i]),.Q3(q3[i]));
 end endgenerate

 // Four samples per CK. Track the first RWDS rising edge after CA.
 // Pick the next sample for each byte, including a crossing between groups.
 reg [8:0] p0,p1,p2,p3;
 reg tail;
 wire [3:0] rises = {p3[8],p2[8],p1[8],p0[8]} & ~{p2[8],p1[8],p0[8],tail};
 wire [1:0] pos = rises[0] ? 0 : rises[1] ? 1 : rises[2] ? 2 : 3;
 reg half;
 reg [1:0] phase;
 wire [1:0] pick = half ? phase : pos;
 wire [47:0] samples = {q2[7:0],q1[7:0],q0[7:0],p3[7:0],p2[7:0],p1[7:0]};
 wire [15:0] rx_pair = {samples[8*pick +: 8],samples[16+8*pick +: 8]};
 always @(posedge user_clk) begin
   {tail,p3,p2,p1,p0} <= {p3[8],q3,q2,q1,q0};
   if (rst || !recovered) begin
     configured<=0; verify_cr<=0; cr_ok<=0;
     tick<=0; req_meta<=0; req_sync<=0; ack<=0; writing<=0; half<=0;
   end else if (setup_cr) begin
     // Drain TX and observe CS-high recovery before reading CR0 back.
     if (tick==12) begin verify_cr<=1; tick<=0; cr_ok<=0; end
     else tick<=tick+1'b1;
   end else if (verify_cr) begin
     // Check latency and fixed mode before accepting any memory write.
     // Retry configuration if the device did not answer or disagreed.
     if (tick>=13 && tick<=23 && |rises && !half) begin
       cr_ok<=rx_pair[7:3]==CR0[7:3];
       half<=1;
     end
     if (tick==29) begin
       configured<=cr_ok; verify_cr<=0; tick<=0; half<=0;
     end else tick<=tick+1'b1;
   end else begin
     req_meta<=req; req_sync<=req_meta;
     if (tick==0) begin
       if (!req_sync) ack<=0;
       if (start) begin
         writing<=req_we; tick<=1; half<=0;
       end
     end else begin
       if (tick==29) tick<=0;
       else tick<=tick+1'b1;
       if (writing && tick==19) ack<=1;
       if (!writing && tick>=13 && tick<=23 && !ack) begin
         if (half) begin
           // A single spurious strobe must never acknowledge a full word.
           if (|rises) begin rword[15:0]<=rx_pair; ack<=1; end
           else tick<=24;
           half<=0;
         end else if (|rises && tick<23) begin
           phase<=pos; rword[31:16]<=rx_pair; half<=1;
         end
       end
     end
   end
 end
endmodule
