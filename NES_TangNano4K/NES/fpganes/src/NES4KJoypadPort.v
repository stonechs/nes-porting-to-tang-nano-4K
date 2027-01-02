// Each axis remembers its direction. A double-hold reuses it. A third
// press after two short taps toggles it once and drives the new direction.
module NES4KPadAxis(
  input wire clk, clear, frame_tick, down,
  output wire [1:0] direction
);
  localparam [4:0] TAP_FRAMES = 18, HOLD_FRAMES = 9; // 300 / 150 ms at 60 Hz
  reg [4:0] age;
  reg [1:0] taps;
  reg was_down, active, reverse;
  assign direction = (active && down) ? {reverse, ~reverse} : 2'b00;
  always @(posedge clk) begin
    if (clear) begin
      age <= 0;
      was_down <= 0;
      taps <= 0;
      active <= 0;
      reverse <= 0;
    end else begin
      was_down <= down;
      if (down != was_down) begin
        age <= 0;
        active <= down && taps == 2;
        if (down) begin
          if (taps == 2) reverse <= ~reverse;
        end else begin
          // Once the second press became a direction, release ends the
          // gesture. It cannot also count as a tap of a triple click.
          taps <= (!active && age < TAP_FRAMES) ? taps + 1'b1 : 0;
        end
      end else if (frame_tick && age < TAP_FRAMES) begin
        age <= age + 1'b1;
        if (!down && age == TAP_FRAMES-1) taps <= 0;
        if (down && taps == 1 && age == HOLD_FRAMES-1) active <= 1;
      end
    end
  end
endmodule

// USER1 retains the PC state. Register the combined pad atomically.
module NES4KVirtualPad(
  input wire clk, reset, left_key_n, right_key_n, frame_tick,
  input wire menu_active, loading, manager, host_hold,
  input wire [7:0] jtag_buttons,
  output reg [7:0] virtual_pad_state,
  output wire menu_request
);
  reg [1:0] key_meta, key_down, armed, previous;
  wire blocked = manager || host_hold || (loading && !menu_active);
  wire [1:0] pressed = blocked ? 2'b00 : key_down & armed;
  wire [1:0] horizontal, vertical;
  wire clear = reset || blocked || menu_request;
  NES4KPadAxis horizontal_axis(.clk(clk), .clear(clear), .frame_tick(frame_tick),
      .down(pressed[0]), .direction(horizontal));
  NES4KPadAxis vertical_axis(.clk(clk), .clear(clear), .frame_tick(frame_tick),
      .down(pressed[1]), .direction(vertical));

  // Only time an unchanged combination. A chord never generates Start or
  // Select at 3 s. Both keys must overlap continuously for the full 10 s.
  localparam [9:0] LONG_FRAMES = 180, RESET_FRAMES = 600;
  reg [9:0] duration;
  wire both = &pressed;
  wire same = pressed == previous;
  wire special = same && !both && duration == LONG_FRAMES;
  wire [1:0] single = pressed & ~{|vertical, |horizontal};
  wire [1:0] ab = special ? 2'b00 : single;
  wire [7:0] board_buttons = {horizontal, vertical, special && single[0],
                              special && single[1], ab};
  assign menu_request = both && duration == RESET_FRAMES;

  always @(posedge clk) begin
    if (reset) begin
      key_meta <= 0;
      key_down <= 0;
      armed <= 0;
      previous <= 0;
      duration <= 0;
      virtual_pad_state <= 0;
    end else begin
      // Synchronize the pins only. No debounce timer or frame filter.
      key_meta <= ~{right_key_n, left_key_n};
      key_down <= key_meta;
      if (clear) armed <= 0;
      else armed <= armed | ~key_down;
      previous <= pressed;
      if (clear || !same || pressed == 0) duration <= 0;
      else if (frame_tick && (both || !special)) duration <= duration + 1'b1;
      virtual_pad_state <= jtag_buttons | (clear ? 8'b0 : board_buttons);
    end
  end
endmodule

// Serial NES controller port. Button bit 0 is A and is shifted out first.
module NES4KJoypadPort(
  input wire clk,
  input wire reset,
  input wire joypad_strobe,
  input wire [1:0] joypad_clock,
  input wire [7:0] controller1_buttons,
  output reg [7:0] joypad_bits,
  output reg [7:0] joypad_bits2,
  output reg [1:0] last_joypad_clock
);
  always @(posedge clk) begin
    if (reset) begin
      joypad_bits <= 8'h00;
      joypad_bits2 <= 8'h00;
      last_joypad_clock <= 2'b00;
    end else begin
      if (joypad_strobe) begin
        joypad_bits <= controller1_buttons;
        joypad_bits2 <= 8'h00;
      end else if (!joypad_clock[0] && last_joypad_clock[0]) begin
        joypad_bits <= {1'b0, joypad_bits[7:1]};
      end

      if (!joypad_clock[1] && last_joypad_clock[1])
        joypad_bits2 <= {1'b0, joypad_bits2[7:1]};

      last_joypad_clock <= joypad_clock;
    end
  end
endmodule
