// Physical button events, sampled in the PPU clock domain.
module NES4KPhysicalButtons #(parameter integer TICK_CYCLES = 53571)(
  input wire clk, input wire reset, input wire [1:0] button_sync,
  input wire joypad_strobe, output reg [7:0] button_event_bits = 8'h00
);
  localparam [15:0] BUTTON_TICK_LAST = TICK_CYCLES - 1;
  reg [15:0] button_tick_divider = 0;
  wire button_tick = (button_tick_divider == BUTTON_TICK_LAST);
  wire [1:0] button_pressed_sync = ~button_sync;
  reg [1:0] button_pressed = 2'b00;
  reg [1:0] button_long_sent = 2'b00;
  reg [6:0] button_hold_ticks0 = 7'd0;
  reg [6:0] button_hold_ticks1 = 7'd0;
  reg joypad_strobe_previous = 1'b0;

  // Follow the synchronized button level immediately; do not filter contact
  // bounce. Short actions are emitted on release, while long actions are
  // emitted after about 1 second and suppress the short action. Events remain
  // latched until the NES strobes the controller and begins shifting its snapshot.
  always @(posedge clk) begin
    if (reset) begin
      button_tick_divider <= 0;
      button_pressed <= 2'b00;
      button_long_sent <= 2'b00;
      button_hold_ticks0 <= 0;
      button_hold_ticks1 <= 0;
      button_event_bits <= 0;
      joypad_strobe_previous <= 0;
    end else begin
      joypad_strobe_previous <= joypad_strobe;
      if (button_tick) button_tick_divider <= 0;
      else button_tick_divider <= button_tick_divider + 1'b1;

      if (joypad_strobe_previous && !joypad_strobe)
        button_event_bits <= 8'h00;

      if (button_pressed_sync[0] != button_pressed[0]) begin
        button_pressed[0] <= button_pressed_sync[0];
        if (button_pressed_sync[0]) begin
          button_hold_ticks0 <= 0;
          button_long_sent[0] <= 0;
        end else begin
          button_hold_ticks0 <= 0;
          if (!button_long_sent[0]) button_event_bits[0] <= 1'b1; // BTN[0] short = A.
          button_long_sent[0] <= 0;
        end
      end

      if (button_pressed_sync[1] != button_pressed[1]) begin
        button_pressed[1] <= button_pressed_sync[1];
        if (button_pressed_sync[1]) begin
          button_hold_ticks1 <= 0;
          button_long_sent[1] <= 0;
        end else begin
          button_hold_ticks1 <= 0;
          if (!button_long_sent[1]) button_event_bits[1] <= 1'b1; // BTN[1] short = B.
          button_long_sent[1] <= 0;
        end
      end

      if (button_tick) begin
        if (button_pressed[0] && button_pressed_sync[0] && !button_long_sent[0]) begin
          if (button_hold_ticks0 == 7'd99) begin
            button_hold_ticks0 <= 7'd100;
            button_long_sent[0] <= 1'b1;
            button_event_bits[2] <= 1'b1; // BTN[0] long = Select.
          end else begin
            button_hold_ticks0 <= button_hold_ticks0 + 1'b1;
          end
        end
        if (button_pressed[1] && button_pressed_sync[1] && !button_long_sent[1]) begin
          if (button_hold_ticks1 == 7'd99) begin
            button_hold_ticks1 <= 7'd100;
            button_long_sent[1] <= 1'b1;
            button_event_bits[3] <= 1'b1; // BTN[1] long = Start.
          end else begin
            button_hold_ticks1 <= button_hold_ticks1 + 1'b1;
          end
        end
      end
    end
  end

endmodule
