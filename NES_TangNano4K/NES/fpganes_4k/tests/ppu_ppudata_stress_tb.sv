`timescale 1ns/1ps

module ppu_ppudata_stress_tb;
  logic user_clk = 0;
  always #6.666667 user_clk = ~user_clk; // 75 MHz LiteX PHY clock
  logic reset = 1;
  logic ppu_divider_reset = 1;
  integer ppu_start_offset = 0;
  logic sys_divider = 0;
  always @(posedge user_clk) begin
    if (reset) sys_divider <= 0;
    else sys_divider <= ~sys_divider;
  end
  wire sys_clk = sys_divider; // PHY / 2 = 37.5 MHz local BSRAM clock
  wire ppu_clk, reset_nes, run_nes;
  NESClockGen ppu_clock_gen(
    .user_clk(user_clk), .divider_reset(ppu_divider_reset),
    .reset_request(reset), .ppu_clk(ppu_clk),
    .reset_nes(reset_nes), .run_nes(run_nes), .ram_clk(), .oam_slot()
  );
  initial begin
    void'($value$plusargs("PPU_START_OFFSET=%d", ppu_start_offset));
    repeat (4) @(posedge user_clk);
    reset = 0;
    repeat (ppu_start_offset) @(posedge user_clk);
    ppu_divider_reset = 0;
    wait (!reset_nes);
  end

  logic [7:0] din = 0;
  logic [2:0] ain = 0;
  logic read = 0;
  logic cpu_write_state = 0;
  logic [1:0] cpu_cycle_counter = 0;
  wire write = cpu_write_state && (cpu_cycle_counter == 0);
  always @(posedge ppu_clk) begin
    if (reset_nes) cpu_cycle_counter <= 0;
    else cpu_cycle_counter <= (cpu_cycle_counter == 2) ? 0 : cpu_cycle_counter + 1'b1;
  end
  wire [5:0] color;
  wire [7:0] dout;
  wire nmi, vram_r, vram_w;
  wire [13:0] vram_a;
  wire [7:0] vram_dout;
  wire [8:0] scanline, cycle;
  wire [19:0] mapper_ppu_flags;
  wire [15:0] sprite_pixel_count, oam_write_count;
  wire [1:0] render_enable, sprite_eval_state;
  wire selected_sprite_seen, sprite0_hit, sprite0_pixel_active;
  wire sprite0_bg_overlap, sprite_overflow_flag;
  wire [7:0] sprite_oam_ptr;
  wire sprite_in_target_window;
  wire [3:0] sprite_probe_row;

  PPU dut(
    .clk(ppu_clk), .ce(run_nes), .reset(reset_nes), .color(color),
    .din(din), .dout(dout), .ain(ain), .read(read), .write(write),
    .nmi(nmi), .vram_r(vram_r), .vram_w(vram_w), .vram_a(vram_a),
    .vram_din(8'h00), .vram_dout(vram_dout),
    .scanline(scanline), .cycle(cycle), .mapper_ppu_flags(mapper_ppu_flags),
    .sprite_pixel_count(sprite_pixel_count), .render_enable(render_enable),
    .oam_write_count(oam_write_count), .selected_sprite_seen(selected_sprite_seen),
    .sprite0_hit(sprite0_hit), .sprite0_pixel_active(sprite0_pixel_active),
    .sprite0_bg_overlap(sprite0_bg_overlap),
    .sprite_overflow_flag(sprite_overflow_flag),
    .sprite_eval_state(sprite_eval_state), .sprite_oam_ptr(sprite_oam_ptr),
    .sprite_in_target_window(sprite_in_target_window),
    .sprite_probe_row(sprite_probe_row), .frame_start(1'b0), .frame_line_start(),
    .secondary_addr(), .secondary_we(), .secondary_din(), .secondary_dout(8'd0),
    .ram_clk(1'b0), .oam_slot(1'b0)
  );

  // Model the nametable's falling-PPU-edge BSRAM port. The next PPU
  // rising edge consumes the read output after a half-cycle of setup time.
  logic [7:0] nametable_ram [0:2047];
  logic [13:0] expected_addr [0:4095];
  logic [7:0] expected_data [0:4095];
  integer expected_count = 0;
  integer ppu_capture_count = 0;
  integer bsr_write_edge_count = 0;
  integer capture_errors = 0;
  logic write_phase_active = 0;
  logic [13:0] current_expected_addr = 0;
  logic [7:0] current_expected_data = 0;

  // The PPU accepts exactly one CPU $2007 transaction on its clock edge.
  always @(posedge ppu_clk) begin
    if (!reset_nes && vram_w) begin
      if (ppu_capture_count >= expected_count) begin
        $display("UNEXPECTED PPU write: addr=%04h data=%02h t=%0t",
                 vram_a, vram_dout, $time);
        capture_errors = capture_errors + 1;
      end else begin
        if (vram_a !== expected_addr[ppu_capture_count] ||
            vram_dout !== expected_data[ppu_capture_count]) begin
          $display("PPU write mismatch[%0d]: got %04h/%02h expected %04h/%02h t=%0t",
                   ppu_capture_count, vram_a, vram_dout,
                   expected_addr[ppu_capture_count], expected_data[ppu_capture_count], $time);
          capture_errors = capture_errors + 1;
        end
      end
      ppu_capture_count = ppu_capture_count + 1;
    end
  end

  always @(negedge ppu_clk) begin
    if (!reset_nes && vram_w) begin
      bsr_write_edge_count = bsr_write_edge_count + 1;
      if (!write_phase_active || vram_a !== current_expected_addr ||
          vram_dout !== current_expected_data) begin
        $display("BSRAM write-window mismatch: active=%b got %04h/%02h expected %04h/%02h t=%0t",
                 write_phase_active, vram_a, vram_dout,
                 current_expected_addr, current_expected_data, $time);
        capture_errors = capture_errors + 1;
      end
      if (vram_a[13:12] == 2'b10 || vram_a[13:12] == 2'b11) begin
        // Mapper 0 vertical mirroring selects physical nametable address A10.
        nametable_ram[vram_a[10:0]] <= vram_dout;
      end else begin
        $display("Unexpected non-nametable BSRAM write: addr=%04h data=%02h t=%0t",
                 vram_a, vram_dout, $time);
        capture_errors = capture_errors + 1;
      end
    end
  end

  task automatic cpu_write_reg(input logic [2:0] reg_addr, input logic [7:0] value);
    begin
      @(negedge ppu_clk);
      wait (cpu_cycle_counter == 2);
      @(negedge ppu_clk);
      ain = reg_addr;
      din = value;
      cpu_write_state = 1;
      @(posedge ppu_clk); // CPU phase 2 rolls into phase 0; write gate opens.
      @(posedge ppu_clk); // PPU accepts one phase-0 register transaction.
      #1 cpu_write_state = 0;
    end
  endtask

  task automatic set_ppudata_address(input logic [13:0] address);
    begin
      cpu_write_reg(3'd6, {2'b00, address[13:8]});
      cpu_write_reg(3'd6, address[7:0]);
    end
  endtask

  task automatic ppu_data_write(input logic [13:0] address,
                                input logic [7:0] value);
    begin
      expected_addr[expected_count] = address;
      expected_data[expected_count] = value;
      current_expected_addr = address;
      current_expected_data = value;
      expected_count = expected_count + 1;
      write_phase_active = 1;
      cpu_write_reg(3'd7, value);
      write_phase_active = 0;
    end
  endtask

  task automatic check(input logic condition, input string message);
    if (!condition) $fatal(1, "%s", message);
  endtask

  // Check the full internal 15-bit v register, including bit 14, which
  // cannot be observed directly on the 14-bit external VRAM bus.
  logic dot_clk = 0, linear_done = 0;
  logic [2:0] reg_sel;
  logic [7:0] reg_data;
  wire [14:0] linear_v;
  LoopyGen linear(.clk(dot_clk), .ce(1'b1), .is_rendering(1'b0),
    .ain(reg_sel), .din(reg_data), .read(1'b0), .write(1'b1),
    .is_pre_render(1'b0), .cycle(9'd0), .loopy(linear_v),
    .fine_x_scroll(), .frame_start(1'b0));
  task automatic step_reg(input logic [2:0] addr, input logic [7:0] val);
    reg_sel = addr; reg_data = val;
    #1; dot_clk = 1; #1; dot_clk = 0;
  endtask
  initial begin
    step_reg(0,0);
    for (int i=0; i<32768; i++) begin
      step_reg(7,0);
      if (linear_v !== 15'(i+1)) $fatal(1,"PPUDATA +1 at %h",i);
    end
    step_reg(0,4);
    for (int x=0; x<32; x++) begin
      step_reg(6,0);
      step_reg(6,x[7:0]);
      for (int row=0; row<1024; row++) begin
        step_reg(7,0);
        if (linear_v !== 15'(x+32*(row+1))) $fatal(1,"PPUDATA +32 at %h,%h",x,row);
      end
    end
    linear_done = 1;
  end

  integer i;
  integer before_count;
  logic [7:0] data_value;
  logic [13:0] write_address;
  initial begin
    wait (!reset_nes);

    // Stream one complete 32x30 nametable plus 64 attribute bytes through
    // PPUDATA, checking every write address and data byte at the RAM clock.
    set_ppudata_address(14'h2000);
    for (i = 0; i < 1024; i = i + 1) begin
      data_value = (i[7:0] ^ {2'b00, i[7:2]} ^ 8'hA5);
      write_address = 14'h2000 + i[13:0];
      ppu_data_write(write_address, data_value);
    end
    check(ppu_capture_count == 1024, "first 1 KiB nametable stream write count mismatch");
    for (i = 0; i < 1024; i = i + 1) begin
      data_value = (i[7:0] ^ {2'b00, i[7:2]} ^ 8'hA5);
      if (nametable_ram[i] !== data_value)
        $fatal(1, "first nametable RAM mismatch at physical %03h: got %02h expected %02h",
               i, nametable_ram[i], data_value);
    end

    // Exercise the second physical table, then verify mapper-0 vertical
    // mirroring by writing through $2800, which aliases $2000.
    set_ppudata_address(14'h2400);
    for (i = 0; i < 1024; i = i + 1) begin
      data_value = (i[7:0] + 8'h39);
      write_address = 14'h2400 + i[13:0];
      ppu_data_write(write_address, data_value);
    end
    check(ppu_capture_count == 2048, "second 1 KiB nametable stream write count mismatch");
    for (i = 0; i < 1024; i = i + 1)
      check(nametable_ram[1024+i] === (i[7:0] + 8'h39),
            "second nametable/attribute RAM contents mismatch");

    set_ppudata_address(14'h2800);
    ppu_data_write(14'h2800, 8'h5A);
    check(nametable_ram[0] === 8'h5A,
          "vertical nametable mirror $2800 must alias physical $2000");

    // PPUCTRL bit 2 selects +32. This walks a column and crosses the
    // nametable boundary; verify the address presented on every PPUDATA write.
    cpu_write_reg(3'd0, 8'h04);
    set_ppudata_address(14'h23F0);
    before_count = expected_count;
    for (i = 0; i < 20; i = i + 1) begin
      data_value = (8'hC0 ^ i[7:0]);
      write_address = 14'h23F0 + (i[8:0] << 5);
      ppu_data_write(write_address, data_value);
    end
    check(ppu_capture_count == before_count + 20,
          "$2007 increment-32 write count mismatch");

    // Readdress through $2006 after an odd number of writes, then verify
    // sequential increment and the $2FFF->$3000 boundary.
    cpu_write_reg(3'd0, 8'h00);
    set_ppudata_address(14'h2FFE);
    ppu_data_write(14'h2FFE, 8'hD1);
    ppu_data_write(14'h2FFF, 8'hD2);
    ppu_data_write(14'h3000, 8'hD3);

    repeat (4) @(negedge ppu_clk);
    check(linear_done, "PPUDATA exhaustive address walk did not finish");
    check(capture_errors == 0, "$2006/$2007 VRAM write capture had mismatches");
    check(ppu_capture_count == expected_count,
          "captured PPUDATA writes do not match expected transaction count");
    check(bsr_write_edge_count == ppu_capture_count,
          "nametable RAM must write exactly once per PPUDATA transaction");
    $display("PASS: PPU start offset=%0d user clocks, %0d PPUDATA transactions, %0d BSRAM write edges; 1 KiB streams, mirroring, +32, and boundary cases",
             ppu_start_offset, ppu_capture_count, bsr_write_edge_count);
    $finish;
  end

  initial begin
    #3000000;
    $fatal(1, "PPUDATA stress test timed out");
  end
endmodule
