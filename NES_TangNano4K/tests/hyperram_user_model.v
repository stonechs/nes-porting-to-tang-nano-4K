`timescale 1ns/1ps
// Behavioral model of the Gowin HyperRAM user-side interface.
// This models the documented 32-bit, 128-byte burst contract; it is not a
// model of the physical DDR signaling or calibration circuitry.
module HyperRAM_Memory_Interface_Top(
 input clk, input memory_clk, input pll_lock, input rst_n,
 output [0:0] O_hpram_ck, output [0:0] O_hpram_ck_n,
 inout [7:0] IO_hpram_dq, inout [0:0] IO_hpram_rwds,
 output [0:0] O_hpram_cs_n, output [0:0] O_hpram_reset_n,
 input [31:0] wr_data, output reg [31:0] rd_data,
 output reg rd_data_valid, input [21:0] addr, input cmd,
 input cmd_en, output init_calib, output reg clk_out,
 input [3:0] data_mask
);
  reg [7:0] mem [0:8191];
  reg read_active, write_active;
  reg [5:0] beat;
  reg [3:0] read_delay;
  reg [21:0] base_addr;
  reg last_cmd_valid;
  integer cycle_count, last_cmd_cycle, i;
  integer write_beats, read_beats;

  assign init_calib = rst_n && pll_lock;
  assign O_hpram_ck = 1'b0;
  assign O_hpram_ck_n = 1'b1;
  assign O_hpram_cs_n = 1'b1;
  assign O_hpram_reset_n = rst_n;

  initial begin
    clk_out=0; cycle_count=0; last_cmd_cycle=0; last_cmd_valid=0;
    read_active=0; write_active=0; beat=0; read_delay=0;
    rd_data=0; rd_data_valid=0; write_beats=0; read_beats=0;
    for (i=0; i<8192; i=i+1) mem[i]=i[7:0]^8'h5a;
  end

  // Per IPUG944, clk_out is memory_clk/2.
  always @(posedge memory_clk) clk_out <= ~clk_out;

  always @(posedge clk_out) begin
    cycle_count <= cycle_count+1;
    rd_data_valid <= 0;
    if (!rst_n || !pll_lock) begin
      read_active <= 0; write_active <= 0; beat <= 0;
      read_delay <= 0; rd_data_valid <= 0; last_cmd_valid <= 0;
    end else if (cmd_en) begin
      if (last_cmd_valid && cycle_count-last_cmd_cycle < 43)
        $fatal(1,"HyperRAM command gap too short: %0d clocks",cycle_count-last_cmd_cycle);
      last_cmd_cycle <= cycle_count;
      last_cmd_valid <= 1;
      base_addr <= addr;
      beat <= 0;
      if (cmd) begin
        write_active <= 1;
        read_active <= 0;
        // The Gowin user interface consumes beat zero with command
        // acceptance. Subsequent data/mask beats follow on later clk_outs.
        // This matches the controller's preloaded beat-zero mask and one-beat
        // look-ahead for later masks.
        for (integer lane=0; lane<4; lane=lane+1)
          if (!data_mask[lane])
            mem[(((addr << 1)+lane) & 8191)] <= wr_data[lane*8 +: 8];
        write_beats <= 1;
        beat <= 1;
      end else begin
        read_active <= 1;
        write_active <= 0;
        read_delay <= 6;
        read_beats <= 0;
      end
    end else if (write_active) begin
      for (integer lane=0; lane<4; lane=lane+1)
        if (!data_mask[lane])
          mem[(((base_addr << 1)+(beat*4)+lane) & 8191)] <= wr_data[lane*8 +: 8];
      write_beats <= write_beats+1;
      if (beat==31) begin write_active<=0; beat<=0; end
      else beat<=beat+1'b1;
    end else if (read_active) begin
      if (read_delay!=0) read_delay<=read_delay-1'b1;
      else begin
        rd_data <= {
          mem[(((base_addr << 1)+(beat*4)+3) & 8191)],
          mem[(((base_addr << 1)+(beat*4)+2) & 8191)],
          mem[(((base_addr << 1)+(beat*4)+1) & 8191)],
          mem[(((base_addr << 1)+(beat*4)+0) & 8191)]
        };
        rd_data_valid <= 1;
        read_beats <= read_beats+1;
        if (beat==31) begin read_active<=0; beat<=0; end
        else beat<=beat+1'b1;
      end
    end
  end
endmodule

module Gowin_SP_2KBx8(
 input clk, input reset, input oce, input ce, input wre,
 input [10:0] ad, input [7:0] din, output reg [7:0] dout
);
  reg [7:0] mem [0:2047];
  always @(posedge clk) if (ce) begin
    if (wre) mem[ad]<=din;
    dout<=mem[ad];
  end
endmodule
