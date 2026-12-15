`timescale 1ns/1ps

module nestest_cpu_tb;
  localparam integer TRACE_COUNT = 5003;

  logic clk = 0;
  always #5 clk = ~clk;

  logic reset = 1;
  wire [7:0] cpu_dout;
  wire [15:0] cpu_addr;
  wire cpu_mr, cpu_mw;
  wire [15:0] cpu_pc;
  logic [7:0] memory [0:65535];
  logic [55:0] golden [0:TRACE_COUNT-1];
  wire [7:0] cpu_din = memory[cpu_addr];

  integer trace_index = 0;
  integer opcode_coverage [0:255];
  integer instruction_fetches = 0;
  logic passed = 0;
  logic [15:0] previous_pc = 0;

  CPU #(.USE_LOGIC_MICROCODE(1)) dut(
    .clk(clk), .ce(1'b1), .reset(reset), .DIN(cpu_din),
    .irq(1'b0), .nmi(1'b0), .dout(cpu_dout), .aout(cpu_addr),
    .mr(cpu_mr), .mw(cpu_mw), .debug_pc(cpu_pc)
  );

  initial begin
    for (integer i = 0; i < 65536; i++) memory[i] = 8'h00;
    for (integer i = 0; i < 256; i++) opcode_coverage[i] = 0;
    $readmemh("nestest_memory.hex", memory);
    $readmemh("nestest_trace.hex", golden);
  end

  // The golden log records architectural registers immediately before each
  // instruction. State==0 plus PC on the read bus marks the next opcode fetch.
  always @(negedge clk) begin
    if (!reset && !passed && dut.State == 0 && cpu_mr &&
        (trace_index != 0 || cpu_pc >= 16'h8000) && cpu_addr == cpu_pc) begin
      instruction_fetches = instruction_fetches + 1;
      if (trace_index < TRACE_COUNT) begin
        if (cpu_pc !== golden[trace_index][55:40] ||
            dut.A !== golden[trace_index][39:32] ||
            dut.X !== golden[trace_index][31:24] ||
            dut.Y !== golden[trace_index][23:16] ||
            dut.P !== golden[trace_index][15:8] ||
            dut.SP !== golden[trace_index][7:0]) begin
          $fatal(1,
            "nestest mismatch #%0d: PC=%04x A/X/Y/P/SP=%02x/%02x/%02x/%02x/%02x expected PC=%04x %02x/%02x/%02x/%02x/%02x opcode=%02x state=%0d RAM[0001]=%02x",
            trace_index, cpu_pc, dut.A, dut.X, dut.Y, dut.P, dut.SP,
            golden[trace_index][55:40], golden[trace_index][39:32],
            golden[trace_index][31:24], golden[trace_index][23:16],
            golden[trace_index][15:8], golden[trace_index][7:0],
            memory[cpu_pc], dut.State, memory[16'h0001]);
        end
        opcode_coverage[memory[cpu_pc]] = opcode_coverage[memory[cpu_pc]] + 1;
        previous_pc = cpu_pc;
        trace_index = trace_index + 1;
      end else begin
        if (cpu_pc !== 16'hC6BD)
          $fatal(1, "expected official-opcode trace to end at $C6BD, got PC=%04x", cpu_pc);
        if (memory[16'h0002] !== 8'h00 || memory[16'h0003] !== 8'h00)
          $fatal(1, "nestest self-check failed: $02=%02x $03=%02x at PC=%04x",
                 memory[16'h0002], memory[16'h0003], cpu_pc);
        passed = 1;
      end
    end
  end

  always @(posedge clk) begin
    if (!reset && cpu_mw) begin
      memory[cpu_addr] <= cpu_dout;
    end
  end

  initial begin
    repeat (8) @(posedge clk);
    @(negedge clk) reset = 0;
    wait (passed);
    repeat (3) @(posedge clk);
    $display("PASS: nestest official-opcode trace entries=%0d fetches=%0d final_pc=%04x self_check=$02:%02x/$03:%02x",
             trace_index, instruction_fetches, previous_pc,
             memory[16'h0002], memory[16'h0003]);
    $display("Opcode bytes exercised=%0d / 151 official encodings",
             count_opcodes());
    $finish;
  end

  function automatic integer count_opcodes;
    integer count;
    begin
      count = 0;
      for (integer i = 0; i < 256; i++)
        if (opcode_coverage[i] != 0) count = count + 1;
      count_opcodes = count;
    end
  endfunction

  initial begin
    #100000000;
    $fatal(1, "nestest timed out: trace=%0d/%0d PC=%04x", trace_index, TRACE_COUNT, cpu_pc);
  end
endmodule
