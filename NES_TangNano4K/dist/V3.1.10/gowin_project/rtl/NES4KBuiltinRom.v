// A compact iNES Mapper 0 demo image stored as logic constants in the bitstream.
// PRG and CHR bytes are fed through the existing Gameload and memory paths.
module NES4KBuiltinRomFeed(
 input clk, input reset, input stall_prg, input [21:0] program_addr,
 output reg [14:0] rom_index,
 output wire [7:0] data, output wire [7:0] program_data,
 output wire stb, output wire done
);
 localparam [14:0] PRG_START = 15'd16;
 localparam [14:0] PRG_END   = 15'd16400;
 localparam [14:0] CHR_END   = 15'd24592;
 reg chr_phase_ready;

 // Mapper 0 with one 16 KiB PRG bank mirrors its program address every 16 KiB.

 assign done = (rom_index == CHR_END);
 assign stb = !reset && !done &&
               (!(rom_index >= PRG_START && rom_index < PRG_END) || !stall_prg) &&
               (rom_index < PRG_END || chr_phase_ready);

 always @(posedge clk) begin
   if (reset) begin
     rom_index <= 0;
     chr_phase_ready <= 0;
   end else begin
     // Gameload changes from PRG to CHR after seeing one cycle without data.
     // This one-cycle pause lets it select the on-chip CHR write address.
     if (rom_index == PRG_END)
       chr_phase_ready <= 1;
     if (stb)
       rom_index <= rom_index + 1'b1;
   end
 end

 function [7:0] rom_byte;
   input [14:0] index;
   begin
     rom_byte = 8'h00;
     case (index)
     // iNES: one 16 KiB PRG bank, one 8 KiB CHR bank, Mapper 0, vertical mirroring.
     15'd0: rom_byte = 8'h4e;
     15'd1: rom_byte = 8'h45;
     15'd2: rom_byte = 8'h53;
     15'd3: rom_byte = 8'h1a;
     15'd4: rom_byte = 8'h01;
     15'd5: rom_byte = 8'h01;
     15'd6: rom_byte = 8'h01;

     // 6502 setup: disable rendering, wait for vblank, set palette,
     // fill the nametable with tile 1, enable background, and loop.
     15'd16: rom_byte = 8'h78; // SEI
     15'd17: rom_byte = 8'hd8; // CLD
     15'd18: rom_byte = 8'ha2; 15'd19: rom_byte = 8'h40; // LDX #$40
     15'd20: rom_byte = 8'h8e; 15'd21: rom_byte = 8'h17; 15'd22: rom_byte = 8'h40; // STX $4017
     15'd23: rom_byte = 8'ha2; 15'd24: rom_byte = 8'hff; // LDX #$ff
     15'd25: rom_byte = 8'h9a; // TXS
     15'd26: rom_byte = 8'he8; // INX -> 0
     15'd27: rom_byte = 8'h8e; 15'd28: rom_byte = 8'h00; 15'd29: rom_byte = 8'h20; // STX $2000
     15'd30: rom_byte = 8'h8e; 15'd31: rom_byte = 8'h01; 15'd32: rom_byte = 8'h20; // STX $2001
     15'd33: rom_byte = 8'h2c; 15'd34: rom_byte = 8'h02; 15'd35: rom_byte = 8'h20; // BIT $2002
     15'd36: rom_byte = 8'h10; 15'd37: rom_byte = 8'hfb; // BPL wait_vblank
     15'd38: rom_byte = 8'ha9; 15'd39: rom_byte = 8'h3f; // LDA #$3f
     15'd40: rom_byte = 8'h8d; 15'd41: rom_byte = 8'h06; 15'd42: rom_byte = 8'h20; // STA $2006
     15'd43: rom_byte = 8'ha9; 15'd44: rom_byte = 8'h00;
     15'd45: rom_byte = 8'h8d; 15'd46: rom_byte = 8'h06; 15'd47: rom_byte = 8'h20;
     15'd48: rom_byte = 8'ha9; 15'd49: rom_byte = 8'h0f;
     15'd50: rom_byte = 8'h8d; 15'd51: rom_byte = 8'h07; 15'd52: rom_byte = 8'h20;
     15'd53: rom_byte = 8'ha9; 15'd54: rom_byte = 8'h21;
     15'd55: rom_byte = 8'h8d; 15'd56: rom_byte = 8'h07; 15'd57: rom_byte = 8'h20;
     15'd58: rom_byte = 8'ha9; 15'd59: rom_byte = 8'h16;
     15'd60: rom_byte = 8'h8d; 15'd61: rom_byte = 8'h07; 15'd62: rom_byte = 8'h20;
     15'd63: rom_byte = 8'ha9; 15'd64: rom_byte = 8'h20;
     15'd65: rom_byte = 8'h8d; 15'd66: rom_byte = 8'h06; 15'd67: rom_byte = 8'h20;
     15'd68: rom_byte = 8'ha9; 15'd69: rom_byte = 8'h00;
     15'd70: rom_byte = 8'h8d; 15'd71: rom_byte = 8'h06; 15'd72: rom_byte = 8'h20;
     15'd73: rom_byte = 8'ha2; 15'd74: rom_byte = 8'h00; // LDX #0
     15'd75: rom_byte = 8'ha0; 15'd76: rom_byte = 8'h00; // LDY #0
     15'd77: rom_byte = 8'ha9; 15'd78: rom_byte = 8'h01; // fill: LDA #1
     15'd79: rom_byte = 8'h8d; 15'd80: rom_byte = 8'h07; 15'd81: rom_byte = 8'h20; // STA $2007
     15'd82: rom_byte = 8'he8; // INX
     15'd83: rom_byte = 8'hd0; 15'd84: rom_byte = 8'hf8; // BNE fill
     15'd85: rom_byte = 8'hc8; // INY
     15'd86: rom_byte = 8'hc0; 15'd87: rom_byte = 8'h04; // CPY #4
     15'd88: rom_byte = 8'hd0; 15'd89: rom_byte = 8'hf3; // BNE fill
     15'd90: rom_byte = 8'ha9; 15'd91: rom_byte = 8'h08;
     15'd92: rom_byte = 8'h8d; 15'd93: rom_byte = 8'h01; 15'd94: rom_byte = 8'h20; // STA $2001
     15'd95: rom_byte = 8'h4c; 15'd96: rom_byte = 8'h4f; 15'd97: rom_byte = 8'h80; // forever: JMP $804f

     // NMI, reset and IRQ vectors point to $8000 (16 KiB NROM mirrored).
     15'd16394: rom_byte = 8'h00; 15'd16395: rom_byte = 8'h80;
     15'd16396: rom_byte = 8'h00; 15'd16397: rom_byte = 8'h80;
     15'd16398: rom_byte = 8'h00; 15'd16399: rom_byte = 8'h80;

     // CHR tile 1: left half uses palette entry 1; right half entry 2.
     15'd16416: rom_byte = 8'hf0; 15'd16417: rom_byte = 8'h0f;
     15'd16418: rom_byte = 8'hf0; 15'd16419: rom_byte = 8'h0f;
     15'd16420: rom_byte = 8'hf0; 15'd16421: rom_byte = 8'h0f;
     15'd16422: rom_byte = 8'hf0; 15'd16423: rom_byte = 8'h0f;
     15'd16424: rom_byte = 8'hf0; 15'd16425: rom_byte = 8'h0f;
     15'd16426: rom_byte = 8'hf0; 15'd16427: rom_byte = 8'h0f;
     15'd16428: rom_byte = 8'hf0; 15'd16429: rom_byte = 8'h0f;
     15'd16430: rom_byte = 8'hf0; 15'd16431: rom_byte = 8'h0f;
     default: rom_byte = 8'h00;
     endcase
   end
 endfunction

 assign data = rom_byte(rom_index);
 assign program_data = rom_byte(PRG_START + {1'b0, program_addr[13:0]});
endmodule
