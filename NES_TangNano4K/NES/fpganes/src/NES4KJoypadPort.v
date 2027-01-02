// Board keys drive virtual pad bits 3 and 5 in the menu only. Register
// all eight bits together so a concurrent USER1 update stays atomic.
module NES4KVirtualPad(
  input wire clk, reset, menu_key_n, down_key_n,
  input wire menu_active, loading, manager, host_hold,
  input wire [7:0] jtag_buttons,
  output reg [7:0] virtual_pad_state,
  output wire menu_request
);
  reg [1:0] key_meta, key_down, armed;
  wire blocked = manager || host_hold || (loading && !menu_active);
  wire [1:0] pressed = key_down & armed;
  assign menu_request = !loading && !blocked && pressed[0];

  always @(posedge clk) begin
    if (reset) begin
      key_meta <= 0;
      key_down <= 0;
      armed <= 0;
      virtual_pad_state <= 0;
    end else begin
      // Synchronize the pins only. No debounce timer or frame filter.
      key_meta <= ~{down_key_n, menu_key_n};
      key_down <= key_meta;
      // A press held through a game/menu transition cannot trigger both.
      if (blocked || menu_request) armed <= 0;
      else armed <= armed | ~key_down;
      virtual_pad_state <= jtag_buttons |
          ((menu_active && !blocked) ? {2'b0, pressed[1], 1'b0, pressed[0], 3'b0} : 8'b0);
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
