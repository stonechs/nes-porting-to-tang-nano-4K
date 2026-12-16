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
