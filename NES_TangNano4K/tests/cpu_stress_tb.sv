`timescale 1ns/1ps

module cpu_stress_tb;
  logic clk = 0;
  always #5 clk = ~clk;

  logic reset = 1;
  logic bus_ready = 0;
  wire [7:0] cpu_dout;
  wire [15:0] cpu_addr;
  wire cpu_mr, cpu_mw;
  wire [15:0] cpu_pc;
  logic [7:0] memory [0:65535];
  logic [7:0] expected_ram [0:2047];
  wire [7:0] cpu_din = memory[cpu_addr];

  integer asm_pc = 16'h8000;
  integer label_addr [0:7];
  integer patch_addr [0:31];
  integer patch_label [0:31];
  integer patch_kind [0:31];
  integer patch_count = 0;

  integer accepted_cycles = 0;
  integer inserted_wait_cycles = 0;
  integer external_cycles = 0;
  integer external_wait_cycles = 0;
  integer local_pattern_writes = 0;
  integer local_verify_reads = 0;
  integer scratch_writes = 0;
  integer max_wait = 0;
  integer phase = 0;
  integer wait_left = 0;
  integer next_wait = 0;
  integer i;
  integer rel;
  logic pending = 0;
  logic [15:0] hold_addr = 0;
  logic [7:0] hold_data = 0;
  logic hold_mr = 0, hold_mw = 0;
  logic [15:0] lfsr = 16'hACE1;
  logic pass_seen = 0;
  logic fail_seen = 0;

  localparam integer L_WRITE = 0;
  localparam integer L_VERIFY = 1;
  localparam integer L_FAIL = 2;
  localparam integer L_HALT = 3;
  localparam integer L_STACK_OK = 4;

  function automatic [7:0] seed_for_page(input integer page);
    case (page)
      3'd0: seed_for_page = 8'hA5;
      3'd1: seed_for_page = 8'h3C;
      3'd2: seed_for_page = 8'h5A;
      3'd3: seed_for_page = 8'hC3;
      3'd4: seed_for_page = 8'h96;
      3'd5: seed_for_page = 8'h69;
      3'd6: seed_for_page = 8'hF0;
      default: seed_for_page = 8'h0F;
    endcase
  endfunction

  function automatic [3:0] wait_for_bus(input [15:0] a, input [15:0] random_state);
    logic [15:0] mix;
    begin
      mix = a ^ random_state ^ {a[7:0], a[15:8]};
      if (a >= 16'h8000 || (a >= 16'h6000 && a <= 16'h7FFF))
        wait_for_bus = {1'b0, mix[3:1]}; // 0..7 wait cycles for external memory
      else
        wait_for_bus = {2'b0, mix[1:0]}; // 0..3 wait cycles for local RAM/IO
    end
  endfunction

  task automatic emit(input [7:0] value);
    begin
      memory[asm_pc[15:0]] = value;
      asm_pc = asm_pc + 1;
    end
  endtask

  task automatic mark_label(input integer id);
    begin label_addr[id] = asm_pc; end
  endtask

  task automatic branch_to(input [7:0] opcode, input integer id);
    begin
      emit(opcode);
      patch_addr[patch_count] = asm_pc;
      patch_label[patch_count] = id;
      patch_kind[patch_count] = 0;
      patch_count = patch_count + 1;
      emit(8'h00);
    end
  endtask

  task automatic abs_label(input [7:0] opcode, input integer id);
    begin
      emit(opcode);
      patch_addr[patch_count] = asm_pc;
      patch_label[patch_count] = id;
      patch_kind[patch_count] = 1;
      patch_count = patch_count + 1;
      emit(8'h00);
      emit(8'h00);
    end
  endtask

  task automatic emit_absx(input [7:0] opcode, input [15:0] address);
    begin emit(opcode); emit(address[7:0]); emit(address[15:8]); end
  endtask

  CPU #(.USE_LOGIC_MICROCODE(1)) dut(
    .clk(clk), .ce(bus_ready), .reset(reset), .DIN(cpu_din),
    .irq(1'b0), .nmi(1'b0), .dout(cpu_dout), .aout(cpu_addr),
    .mr(cpu_mr), .mw(cpu_mw), .debug_pc(cpu_pc)
  );

  // CPU bus model with deterministic pseudo-random wait states. It also checks
  // that address, direction, and write data remain stable until a transfer is
  // accepted, matching the CPU stall contract used by the HyperRAM bridge.
  always @(posedge clk) begin
    if (reset) begin
      bus_ready <= 0;
      pending <= 0;
      wait_left <= 0;
      phase <= 0;
      pass_seen <= 0;
      fail_seen <= 0;
      accepted_cycles <= 0;
      inserted_wait_cycles <= 0;
      external_cycles <= 0;
      external_wait_cycles <= 0;
      local_pattern_writes <= 0;
      local_verify_reads <= 0;
      scratch_writes <= 0;
      max_wait <= 0;
    end else if (!bus_ready) begin
      if (!pending) begin
        pending <= 1;
        hold_addr <= cpu_addr;
        hold_data <= cpu_dout;
        hold_mr <= cpu_mr;
        hold_mw <= cpu_mw;
        next_wait = wait_for_bus(cpu_addr, lfsr);
        wait_left <= next_wait;
        if (next_wait > max_wait) max_wait <= next_wait;
        if (cpu_addr >= 16'h8000 || (cpu_addr >= 16'h6000 && cpu_addr <= 16'h7FFF)) begin
          external_cycles <= external_cycles + 1;
          external_wait_cycles <= external_wait_cycles + next_wait;
        end
        if (next_wait == 0)
          bus_ready <= 1;
      end else begin
        if (cpu_addr !== hold_addr || cpu_dout !== hold_data || cpu_mr !== hold_mr || cpu_mw !== hold_mw)
          $fatal(1, "CPU bus changed while stalled: PC=%04x addr %04x->%04x data %02x->%02x R/W=%b/%b->%b/%b",
                 cpu_pc, hold_addr, cpu_addr, hold_data, cpu_dout, hold_mr, hold_mw, cpu_mr, cpu_mw);
        if (wait_left != 0) begin
          wait_left <= wait_left - 1;
          inserted_wait_cycles <= inserted_wait_cycles + 1;
        end else begin
          bus_ready <= 1;
        end
      end
    end else begin
      accepted_cycles <= accepted_cycles + 1;
      bus_ready <= 0;
      pending <= 0;
      lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};

      if (cpu_mw) begin
        memory[cpu_addr] <= cpu_dout;
        if (cpu_addr == 16'h6001) begin
          if (cpu_dout == 8'h01) phase <= 1;
          else if (cpu_dout == 8'h02) phase <= 2;
          else if (cpu_dout == 8'hA5) pass_seen <= 1;
          else if (cpu_dout == 8'hE1) fail_seen <= 1;
        end
        if (cpu_addr == 16'h6000 && phase == 2)
          scratch_writes <= scratch_writes + 1;
        if (phase == 1 && cpu_addr <= 16'h07FF) begin
          if (cpu_dout !== (cpu_addr[7:0] ^ seed_for_page(cpu_addr[10:8])))
            $fatal(1, "RAM pattern write mismatch: PC=%04x addr=%04x got=%02x expected=%02x",
                   cpu_pc, cpu_addr, cpu_dout,
                   (cpu_addr[7:0] ^ seed_for_page(cpu_addr[10:8])));
          expected_ram[cpu_addr[10:0]] <= cpu_dout;
          local_pattern_writes <= local_pattern_writes + 1;
        end
      end else if (phase == 2 && cpu_addr <= 16'h07FF) begin
        if (cpu_din !== expected_ram[cpu_addr[10:0]])
          $fatal(1, "RAM read mismatch: PC=%04x addr=%04x got=%02x expected=%02x",
                 cpu_pc, cpu_addr, cpu_din, expected_ram[cpu_addr[10:0]]);
        local_verify_reads <= local_verify_reads + 1;
      end
    end
  end

  initial begin
    integer page;
    for (i = 0; i < 65536; i = i + 1) memory[i] = 8'hEA;
    for (i = 0; i < 2048; i = i + 1) expected_ram[i] = 8'h00;
    for (i = 0; i < 8; i = i + 1) label_addr[i] = -1;

    // 6502 reset vector -> $8000
    memory[16'hFFFC] = 8'h00;
    memory[16'hFFFD] = 8'h80;

    // Stack and basic ALU/flag path.
    emit(8'h78);                         // SEI
    emit(8'hD8);                         // CLD
    emit(8'hA2); emit(8'h5A);            // LDX #$5A
    emit(8'h8A);                         // TXA
    emit(8'h48);                         // PHA
    emit(8'hA9); emit(8'h00);            // LDA #$00
    emit(8'h68);                         // PLA
    emit(8'hC9); emit(8'h5A);            // CMP #$5A
    branch_to(8'hF0, L_STACK_OK);        // BEQ stack_ok
    abs_label(8'h4C, L_FAIL);            // JMP fail
    mark_label(L_STACK_OK);
    emit(8'hA9); emit(8'h01);            // LDA #1 (begin write phase)
    emit(8'h8D); emit(8'h01); emit(8'h60);// STA $6001
    emit(8'hA2); emit(8'h00);            // LDX #0

    mark_label(L_WRITE);
    emit(8'h8A);                         // TXA
    emit(8'h49); emit(8'hA5);            // EOR #$A5
    for (page = 0; page < 8; page = page + 1) begin
      emit_absx(8'h9D, {page[7:0], 8'h00}); // STA $page00,X
      if (page != 7) begin
        emit(8'h8A);                     // TXA
        emit(8'h49); emit(seed_for_page(page + 1));
      end
    end
    emit(8'hE8);                         // INX
    branch_to(8'hD0, L_WRITE);           // BNE write_loop

    emit(8'hA9); emit(8'h02);            // LDA #2 (begin verify phase)
    emit(8'h8D); emit(8'h01); emit(8'h60);// STA $6001
    emit(8'hA2); emit(8'h00);            // LDX #0
    mark_label(L_VERIFY);
    for (page = 0; page < 8; page = page + 1) begin
      emit(8'h8A);                       // TXA
      emit(8'h49); emit(seed_for_page(page));
      emit(8'h8D); emit(8'h00); emit(8'h60);// STA $6000 (expected byte)
      emit_absx(8'hBD, {page[7:0], 8'h00}); // LDA $page00,X
      emit(8'hCD); emit(8'h00); emit(8'h60);// CMP $6000
      branch_to(8'hD0, L_FAIL);          // BNE fail
    end
    emit(8'hE8);                         // INX
    branch_to(8'hD0, L_VERIFY);         // BNE verify_loop
    emit(8'hA9); emit(8'hA5);            // LDA #$A5 (PASS)
    emit(8'h8D); emit(8'h01); emit(8'h60);// STA $6001
    abs_label(8'h4C, L_HALT);

    mark_label(L_FAIL);
    emit(8'hA9); emit(8'hE1);            // LDA #$E1 (FAIL)
    emit(8'h8D); emit(8'h01); emit(8'h60);// STA $6001
    mark_label(L_HALT);
    abs_label(8'h4C, L_HALT);            // JMP halt

    for (i = 0; i < patch_count; i = i + 1) begin
      if (patch_kind[i] == 0) begin
        rel = label_addr[patch_label[i]] - (patch_addr[i] + 1);
        if (rel < -128 || rel > 127)
          $fatal(1, "branch out of range: patch=%04x target=%04x delta=%0d",
                 patch_addr[i], label_addr[patch_label[i]], rel);
        memory[patch_addr[i]] = rel[7:0];
      end else begin
        memory[patch_addr[i]] = label_addr[patch_label[i]][7:0];
        memory[patch_addr[i] + 1] = label_addr[patch_label[i]][15:8];
      end
    end

    repeat (8) @(posedge clk);
    @(negedge clk) reset = 0;
    wait (pass_seen || fail_seen);
    repeat (2) @(posedge clk);
    if (fail_seen) $fatal(1, "CPU self-check reported failure; PC=%04x", cpu_pc);
    if (local_pattern_writes != 2048)
      $fatal(1, "expected 2048 CPU RAM pattern writes, got %0d", local_pattern_writes);
    if (local_verify_reads < 2048)
      $fatal(1, "expected at least 2048 CPU RAM verify reads, got %0d", local_verify_reads);
    if (scratch_writes != 2048)
      $fatal(1, "expected 2048 expected-byte writes, got %0d", scratch_writes);
    if (inserted_wait_cycles == 0 || external_wait_cycles == 0)
      $fatal(1, "stress test did not exercise inserted external-memory wait states");

    $display("PASS: 6502 CPU stress; RAM writes=%0d verify_reads=%0d scratch=%0d accepted_cycles=%0d external_cycles=%0d inserted_wait=%0d external_wait=%0d max_wait=%0d result=%02x",
             local_pattern_writes, local_verify_reads, scratch_writes,
             accepted_cycles, external_cycles, inserted_wait_cycles,
             external_wait_cycles, max_wait, memory[16'h6001]);
    $finish;
  end

  initial begin
    #200000000;
    $fatal(1, "CPU stress test timed out; PC=%04x accepted=%0d phase=%0d",
           cpu_pc, accepted_cycles, phase);
  end
endmodule
