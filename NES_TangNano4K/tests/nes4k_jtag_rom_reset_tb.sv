`timescale 1ns/1ps
module nes4k_jtag_rom_reset_tb;
  reg user_clk = 0;
  reg breset = 1;
  reg hold_cpu = 1;
  reg [1:0] jtag_reset_pipe = 2'b11;
  wire clk, reset_nes;
  wire reset = jtag_reset_pipe[1];
  reg wb_cyc = 0;
  reg wb_we = 0;
  reg [31:0] wb_addr = 0;
  reg [31:0] wb_wdata = 0;
  wire [31:0] wb_rdata;
  wire wb_ack, wb_error;
  wire prg_req;
  wire [21:0] prg_addr;
  wire [31:0] prg_wdata;
  wire prg_we;
  reg prg_ack_async = 0;
  reg [31:0] prg_rdata_async = 0;
  wire chr_we, chr_re;
  wire [12:0] chr_addr;
  wire [31:0] chr_wdata;
  reg [31:0] chr_rdata = 0;
  wire [31:0] mapper_flags;
  wire rom_valid;

  always #5 user_clk = ~user_clk;

  // Match NES_TN4K with calibration complete, no active boot and display ready.
  // HOLD resets the NES core. Only loss of PLL lock resets the bridge.
  NESClockGen clocks(
    .user_clk(user_clk), .divider_reset(breset),
    .reset_request(breset || hold_cpu || !rom_valid),
    .ppu_clk(clk), .reset_nes(reset_nes), .run_nes(), .ram_clk(), .oam_slot()
  );
  always @(posedge clk or posedge breset)
    if (breset) jtag_reset_pipe <= 2'b11;
    else jtag_reset_pipe <= {jtag_reset_pipe[0], 1'b0};

  localparam [31:0] RESET_FLAGS = 32'h4000_0000;
  NES4KJtagRomBridge #(.RESET_FLAGS(RESET_FLAGS)) dut(
    .sys_meta_we(1'b0), .sys_valid(1'b0), .sys_flags(32'd0),
    .clk(clk), .reset(reset), .wb_cyc(wb_cyc), .wb_we(wb_we),
    .wb_addr(wb_addr), .wb_wdata(wb_wdata), .wb_rdata(wb_rdata),
    .wb_ack(wb_ack), .wb_error(wb_error), .prg_req(prg_req),
    .prg_addr(prg_addr), .prg_wdata(prg_wdata), .prg_we(prg_we),
    .prg_ack_async(prg_ack_async), .prg_rdata_async(prg_rdata_async),
    .chr_we(chr_we), .chr_re(chr_re), .chr_addr(chr_addr),
    .chr_wdata(chr_wdata), .chr_rdata(chr_rdata),
    .mapper_flags(mapper_flags), .rom_valid(rom_valid),
    .probe_sample_count(8'd0), .probe_first_ready_count(8'd0),
    .probe_missed_opportunities(8'd0), .probe_ack_min_ticks(8'd0),
    .probe_ack_max_ticks(8'd0), .probe_ack_sum_ticks(16'd0),
    .diag_cpu_pc(16'd0), .diag_cpu_addr(16'd0), .diag_scanline(9'd0),
    .diag_cycle(9'd0), .diag_ppumask(8'd0), .diag_render_enable(2'd0),
    .diag_cpu_commit(15'd0), .diag_sprite_pixel_count(16'd0), .diag_runtime_flags(6'd0)
  );

  task automatic write_word(input [31:0] address, input [31:0] value);
    begin
      @(negedge clk);
      wb_addr = address;
      wb_wdata = value;
      wb_we = 1;
      wb_cyc = 1;
      do @(posedge clk); while (wb_ack !== 1'b1);
      if (wb_error) $fatal(1, "metadata write failed");
      @(negedge clk);
      wb_cyc = 0;
      wb_we = 0;
      @(posedge clk);
    end
  endtask

  initial begin
    repeat (3) @(negedge user_clk);
    breset = 0;
    repeat (3) @(negedge clk);
    if (rom_valid || mapper_flags != RESET_FLAGS || !reset_nes)
      $fatal(1, "bad cold reset state");

    write_word(32'h0001_2000, 32'h0001_4100);
    write_word(32'h0001_2004, 32'h4c53_454e);
    @(negedge clk);
    hold_cpu = 0;
    repeat (3) @(negedge clk);
    if (reset_nes || !rom_valid) $fatal(1, "NES did not start");

    hold_cpu = 1;
    repeat (3) @(negedge clk);
    if (!reset_nes || reset || !rom_valid || mapper_flags != 32'h0001_4100)
      $fatal(1, "HOLD must reset the core and retain the loaded cartridge");

    // The manager explicitly invalidates the cartridge before replacing PRG.
    write_word(32'h0001_2004, 0);
    @(negedge clk);
    wb_addr = 0;
    wb_wdata = 32'h1234_5678;
    wb_we = 1;
    wb_cyc = 1;
    wait (prg_req === 1'b1);
    if (rom_valid || !reset_nes) $fatal(1, "replacement PRG exposed too early");
    @(negedge clk);
    wb_cyc = 0;
    wb_we = 0;
    prg_ack_async = 1;
    wait (wb_ack);
    @(negedge clk);
    prg_ack_async = 0;
    repeat (4) @(negedge clk);
    write_word(32'h0001_2004, 32'h4c53_454e);
    @(negedge clk);
    if (!rom_valid) $fatal(1, "replacement metadata was not accepted");

    breset = 1;
    repeat (3) @(negedge user_clk);
    breset = 0;
    repeat (3) @(negedge clk);
    if (rom_valid || mapper_flags != RESET_FLAGS || prg_req)
      $fatal(1, "PLL reset did not invalidate the cartridge");
    $display("PASS: HOLD retains metadata, explicit invalidation guards PRG, PLL reset clears validity");
    $finish;
  end

  initial #100000 $fatal(1, "reset test timeout");
endmodule
