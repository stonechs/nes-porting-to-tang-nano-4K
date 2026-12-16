`timescale 1ns/1ps
module nes4k_virtual_controller_tb;
  reg clk = 0;
  reg reset = 1;
  reg jtag_tck = 0;
  reg jtag_tdi = 0;
  reg jtag_capture_shift = 0;
  reg jtag_update = 0;
  reg jtag_user1 = 0;
  reg jtag_user2 = 0;
  wire [7:0] pad_state;
  wire [31:0] wb_addr, wb_data;
  wire [3:0] wb_sel;
  wire wb_we, wb_cyc, serv_hold;
  wire [7:0] status;
  reg joypad_strobe = 0;
  reg [1:0] joypad_clock = 0;
  reg [7:0] board_buttons = 0;
  wire [7:0] joypad_bits, joypad_bits2;
  wire [1:0] last_joypad_clock;
  wire [7:0] live_buttons = board_buttons | pad_state;

  always #5 clk = ~clk;

  jtag_user1_word_loader_sync_ip #(
    .MEM_BYTES(32'h00012020),
    .WORD_ADDR_WIDTH(16),
    .USER2_SCAN_WIDTH(8)
  ) jtag_loader (
    .i_sys_clk(clk), .i_rst(reset),
    .i_jtag_tck(jtag_tck), .i_jtag_tdi(jtag_tdi),
    .i_jtag_capture_shift(jtag_capture_shift),
    .i_jtag_update(jtag_update),
    .i_jtag_user1(jtag_user1), .i_jtag_user2(jtag_user2),
    .o_jtag_tdo(), .o_wb_adr(wb_addr), .o_wb_dat(wb_data),
    .o_wb_sel(wb_sel), .o_wb_we(wb_we), .o_wb_cyc(wb_cyc),
    .i_wb_rdt(32'h0), .i_wb_ack(1'b0), .i_wb_error(1'b0),
    .o_serv_hold(serv_hold), .o_pad_state(pad_state), .o_status(status)
  );

  NES4KJoypadPort joypad (
    .clk(clk), .reset(reset), .joypad_strobe(joypad_strobe),
    .joypad_clock(joypad_clock), .controller1_buttons(live_buttons),
    .joypad_bits(joypad_bits), .joypad_bits2(joypad_bits2),
    .last_joypad_clock(last_joypad_clock)
  );

  task automatic pulse_tck;
    begin
      #20 jtag_tck = 1'b1;
      #40 jtag_tck = 1'b0;
      #40;
    end
  endtask

  task automatic send_pad_command(input [7:0] state);
    reg [32:0] token;
    integer bit_index;
    begin
      token = {1'b1, 8'h07, 16'h0000, state};
      jtag_user1 = 1'b1;
      jtag_user2 = 1'b0;
      jtag_capture_shift = 1'b1;
      jtag_update = 1'b0;
      repeat (4) @(posedge clk);
      pulse_tck(); // Capture-DR and enter Shift-DR.

      for (bit_index = 0; bit_index < 33; bit_index = bit_index + 1) begin
        jtag_tdi = token[bit_index];
        #20 jtag_tck = 1'b1;
        #40;
        if (bit_index == 32)
          jtag_capture_shift = 1'b0;
        jtag_tck = 1'b0;
        #40;
      end

      // End Shift-DR and commit the completed token on Update-DR.
      jtag_update = 1'b1;
      pulse_tck();
      jtag_update = 1'b0;
      repeat (10) @(posedge clk);
      #1;
      if (pad_state !== state)
        $fatal(1, "JTAG pad state mismatch: expected %02X, got %02X",
               state, pad_state);
      if (wb_cyc !== 1'b0)
        $fatal(1, "pad-state command unexpectedly issued a ROM bus cycle");
      jtag_capture_shift = 1'b0;
      repeat (4) @(posedge clk);
    end
  endtask

  task automatic latch_buttons(input [7:0] board, input [7:0] expected);
    begin
      board_buttons = board;
      @(negedge clk);
      joypad_strobe = 1'b1;
      @(negedge clk);
      #1;
      if (joypad_bits !== expected)
        $fatal(1, "joypad snapshot mismatch: expected %02X, got %02X",
               expected, joypad_bits);
      joypad_strobe = 1'b0;
      @(posedge clk);
      #1;
    end
  endtask

  task automatic read_and_shift_bit(input integer bit_index,
                                    input [7:0] expected_snapshot);
    begin
      @(negedge clk);
      joypad_clock[0] = 1'b1;
      #1;
      if (joypad_bits[0] !== expected_snapshot[bit_index])
        $fatal(1, "serial bit %0d mismatch: expected %b, got %b",
               bit_index, expected_snapshot[bit_index], joypad_bits[0]);
      @(negedge clk);
      joypad_clock[0] = 1'b0;
      @(posedge clk);
      #1;
    end
  endtask

  integer index;
  initial begin
    repeat (4) @(posedge clk);
    @(negedge clk);
    reset = 0;
    repeat (3) @(posedge clk);
    #1;
    if (pad_state !== 8'h00)
      $fatal(1, "pad register did not reset to all released");

    send_pad_command(8'h90); // Up + Right
    latch_buttons(8'h01, 8'h91); // Add board BTN A.
    send_pad_command(8'h6C); // Change the live keys during a latched read.
    if (joypad_bits !== 8'h91)
      $fatal(1, "live JTAG update changed the active joypad snapshot");
    for (index = 0; index < 8; index = index + 1)
      read_and_shift_bit(index, 8'h91);
    if (joypad_bits !== 8'h00)
      $fatal(1, "serial port did not shift zero after the eighth button");

    latch_buttons(8'h00, 8'h6C);
    for (index = 0; index < 8; index = index + 1)
      read_and_shift_bit(index, 8'h6C);

    if (joypad_bits2 !== 8'h00)
      $fatal(1, "Player 2 should remain released");
    $display("PASS: USER1 button opcode, independent pad register, latch and NES serial order");
    $finish;
  end
endmodule
