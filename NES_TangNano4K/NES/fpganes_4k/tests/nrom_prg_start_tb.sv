`timescale 1ns/1ps
module nrom_prg_start_tb;
  reg reset=1;
`ifdef TEST_SHARED_PPU
  localparam SHARED=1;
  reg user_clk=0;
  always #6.667 user_clk=~user_clk;
  wire clk,ram_clk,oam_slot,shared_ce;
  NESClockGen divider(.user_clk(user_clk),.divider_reset(1'b0),.reset_request(reset),
    .ppu_clk(clk),.ram_clk(ram_clk),.oam_slot(oam_slot),.shared_ce(shared_ce));
`else
  localparam SHARED=0;
  wire ram_clk=0, oam_slot=0;
  reg clk=0;
  always #5 clk=~clk;
`endif
  wire req, we;
  wire [21:0] addr;
  wire [7:0] data;
  wire [1:0] render;
  reg ack=0, active=0;
  reg [31:0] word_q=0;
  reg [7:0] rom[0:32767];
  integer delay_count=0, latency=0, cycles=0, hits=0, requests=0;
  wire [7:0] data_q=word_q[addr[1:0]*8 +: 8];

  NES #(.USE_LOGIC_MICROCODE(1), .USE_HYPERRAM_HANDSHAKE(1),
        .USE_CPU_PRG_WORD_CACHE(1), .ENABLE_DMC(0), .ENABLE_APU(1),
        .ENABLE_UART(!SHARED), .SHARE_OAM_TND(SHARED)) dut (
`ifdef TEST_SHARED_PPU
    .user_clk(user_clk), .shared_ce(shared_ce),
`endif
    .ram_clk(ram_clk), .oam_slot(oam_slot),
    .clk(clk), .reset(reset), .ce(1'b1), .mapper_flags(32'd0),
    .audio_channels(5'b01111), .joypad_data(2'b0),
    .memory_din_cpu(data_q), .memory_din_ppu(8'd0),
    .hyperram_ack(ack), .hyperram_req(req), .hyperram_addr(addr),
    .hyperram_data(data), .hyperram_we(we), .hyperram_word(word_q),
    .hyperram_word_mask(4'hf), .ppu_render_enable(render),
    .rxs(1'b1), .ppu_frame_start(1'b0));

  always @(posedge clk) begin
    if (reset) begin
      ack<=0; active<=0; delay_count<=0; cycles<=0; hits<=0; requests<=0;
    end else begin
      cycles<=cycles+1;
      if (!req) begin ack<=0; active<=0; delay_count<=0; end
      else if (!active) begin
        if (delay_count==latency) begin
          word_q<={rom[{addr[14:2],2'b11}],rom[{addr[14:2],2'b10}],
                   rom[{addr[14:2],2'b01}],rom[{addr[14:2],2'b00}]};
          ack<=1; active<=1; requests<=requests+1;
        end else delay_count<=delay_count+1;
      end
      if (dut.ce && dut.cpu_cycle_counter==0 && dut.cpu_prg_word_cache_hit)
        hits<=hits+1;
      if (req && (we || addr[21:18]==4'he))
        $fatal(1,"Unexpected external write/local RAM request %h",addr);
      if (cycles>20000) $fatal(1,"NROM startup timed out");
    end
  end

  // Emit LDA immediate / STA absolute to a PPU register.
  integer pc=0;
  task automatic put_ppu(input [7:0] portno, input [7:0] value);
    rom[pc]=8'ha9; rom[pc+1]=value; rom[pc+2]=8'h8d;
    rom[pc+3]=portno; rom[pc+4]=8'h20; pc=pc+5;
  endtask
  // LDA absolute / STA zero page. Check the CPU write bus, so a stale
  // read at the CPU's sampling edge cannot pass on a later PPU value.
  task automatic read_ppu(input [7:0] portno, input [7:0] dest);
    rom[pc]=8'had; rom[pc+1]=portno; rom[pc+2]=8'h20;
    rom[pc+3]=8'h85; rom[pc+4]=dest; pc=pc+5;
  endtask
  integer checked=0;
  always @(posedge clk) begin
    if (reset) checked<=0;
    else if (SHARED && dut.cpu_cycle_counter==0 && dut.cpu_mw && dut.addr<2) begin
      if (dut.addr!=checked || dut.cpu_dout !== (checked==0 ? 8'he3 : 8'h2a))
        $fatal(1,"PPU round trip %0d addr=%h got=%h",checked,dut.addr,dut.cpu_dout);
      checked<=checked+1;
    end
  end
  integer i, test_no;
  initial begin
    for (i=0;i<32768;i=i+1) rom[i]=8'hea;
    // Start at $8000, optionally check shared RAM, then enable rendering and loop.
    rom[15'h3ffc]=8'h00; rom[15'h3ffd]=8'h80;
    if (SHARED) begin
      put_ppu(1,0);
      put_ppu(3,2); put_ppu(4,8'hff);
      put_ppu(6,8'h3f); put_ppu(6,1); put_ppu(7,8'h2a);
      put_ppu(3,2); read_ppu(4,0);
      put_ppu(6,8'h3f); put_ppu(6,1); read_ppu(7,1);
    end
    put_ppu(1,8'h1e);
    rom[pc]=8'h4c; rom[pc+1]=pc[7:0]; rom[pc+2]=8'h80;
    for (test_no=0;test_no<3;test_no=test_no+1) begin
      reset=1; latency=(test_no==0) ? 0 : (test_no==1) ? 7 : 30;
      repeat(5) @(negedge clk);
      reset=0;
      // PPU mask retains its value across a soft reset. Wait for a new write.
      wait (!reset && dut.apu_ce && !dut.pause_cpu && !dut.hyperram_wait &&
            dut.cpu_mw && dut.addr==16'h2001 && dut.cpu_dout[4:3]==2'b11);
      @(posedge clk);
      @(negedge clk);
      if (render!=2'b11 || requests==0 || hits==0)
        $fatal(1,"Missing render enable, PRG request or cache hit");
      if (SHARED && checked!=2) $fatal(1,"Missing CPU readback checks");
      $display("PASS NROM startup latency=%0d requests=%0d cache_hits=%0d shared_checks=%0d",latency,requests,hits,checked);
    end
    $finish;
  end
endmodule
