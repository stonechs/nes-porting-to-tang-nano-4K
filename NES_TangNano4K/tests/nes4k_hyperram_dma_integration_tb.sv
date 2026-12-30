`timescale 1ns/1ps

module nes4k_hyperram_dma_integration_tb #(
  parameter bit USE_BOARD_CPU_DMA_ROM = 1'b0,
  parameter bit EXPECT_EARLY_REQ = 1'b1,
  parameter bit ENABLE_DMC = 1'b1,
  parameter bit ENABLE_APU = 1'b1
);
  logic ref_clk=0, memory_clk=0;
  always #18.518519 ref_clk=~ref_clk;
  always #3.333333 memory_clk=~memory_clk; // 150 MHz PHY, 75 MHz user clock

  logic divider_reset=1, reset_request=1, pll_lock=1;
  logic core_reset=1;
  logic [1:0] core_divider=0;
  wire ppu_clk, reset_nes, run_nes;
  wire [15:0] sample;
  wire [5:0] color;
  wire joypad_strobe;
  wire [1:0] joypad_clock;
  wire [21:0] chr_linaddr;
  wire memory_read_cpu, memory_read_ppu, chr_write;
  wire [7:0] chr_from_ppu, chr_data;
  wire [8:0] ppu_cycle, scanline;
  wire [15:0] addr;
  wire [21:0] prg_linaddr;
  wire [7:0] prg_din;
  wire prg_read, prg_write;
  wire [1:0] cpu_cycle_counter, dbgctr;
  wire [31:0] dbgadr, dbg_source, dbg_rom_data, dbg_ram_write, dbg_readback;
  wire [31:0] dbg_core_read;
  wire [7:0] dbg_test_result, dbg_ppumask_last, dbg_oam_dma_page;
  wire [15:0] dbg_ppumask_write_count, dbg_ram0f_trace;
  wire [14:0] dbg_cpu_commit_count;
  wire dbg_ram0f_seen, dbg_case_sprite_pixel_seen, dbg_case_bg_overlap_seen;
  wire dbg_case_sprite0_hit_seen, dbg_case_overflow_seen, dbg_status_read_seen;
  wire dbg_status_bit, dbg_eval_ppu_status, dbg_eval_overflow_at_read;
  wire [1:0] dbg_eval_state;
  wire [7:0] dbg_eval_oam_ptr;
  wire [8:0] dbg_eval_scanline, dbg_eval_cycle;
  wire dbg_oam_dma_start, dbg_cpu_stats_toggle;
  wire dbg_access_probe_cpu_req, dbg_access_probe_cpu_advance;
  wire dbg_access_probe_response_ready;
  wire txs, hyperram_req, hyperram_we;
  wire [21:0] hyperram_addr;
  wire [7:0] hyperram_data;
  wire [15:0] sprite_pixel_count, oam_write_count;
  wire [1:0] render_enable;
  wire selected_sprite_seen;

  logic [7:0] prg_rom [0:16383];
  wire [7:0] memory_din_cpu;
  wire [7:0] controller_cpu_data;
  wire [7:0] controller_cpu_mux;
  wire [31:0] controller_cpu_word;
  wire [3:0] controller_cpu_word_mask;
  wire controller_ack, calibrated, controller_clk;
  wire nes_ack=controller_ack;
  wire [7:0] memory_din_ppu;
  wire [0:0] hck, hck_n, hrst_n, hcs_n;
  tri [0:0] hrwds;
  tri [7:0] hdq;
  wire [23:0] cart_cpu_addr = {2'b00,prg_linaddr};
  integer accepted_commands=0, dma_commands=0, cpu_cache_hits=0;
  integer dma_reads=0, dma_writes=0, oam_reads=0, cpu_oam_reads=0;
  integer waited_cycles=0, ack_even=0, ack_odd=0;
  integer request_capture_count=0, immediate_req_count=0, ack_high_capture_count=0;
  integer controller_accept_count=0, req_rise_count=0, reset_abort_count=0;
  integer trace_fd=-1, trace_transaction_id=0, trace_wait_opportunities=0;
  logic trace_controller_ack_prev=0;
  logic [7:0] board_result_color=0;
  logic [21:0] expected_req_addr=0;
  logic [7:0] expected_req_data=0;
  logic expected_req_we=0, expected_req_valid=0;
  logic saw_dma=0, hyper_req_prev=0;
  wire clk_21=core_divider[1];

  task automatic trace_event(
    input string event_name,
    input integer transaction_id,
    input logic [1:0] phase,
    input logic [15:0] pc,
    input logic [15:0] cpu_address,
    input logic [21:0] prg_address,
    input logic [21:0] request_address,
    input logic [7:0] request_or_response_data,
    input logic request_write,
    input logic request,
    input logic acknowledge,
    input logic busy,
    input logic waiting,
    input logic [7:0] cpu_data,
    input logic cpu_commit,
    input logic dma_pending,
    input logic dma_phase,
    input integer wait_opportunities
  );
    if (trace_fd != -1)
      $fdisplay(trace_fd,
        "%s,%0t,%0d,%0d,%04h,%04h,%06h,%06h,%02h,%0d,%0d,%0d,%0d,%0d,%02h,%0d,%0d,%0d,%0d",
        event_name,$time,transaction_id,phase,pc,cpu_address,prg_address,
        request_address,request_or_response_data,request_write,request,
        acknowledge,busy,waiting,cpu_data,cpu_commit,dma_pending,dma_phase,
        wait_opportunities);
  endtask

  always @(posedge controller_clk) begin
    if (core_reset) core_divider <= 0;
    else core_divider <= core_divider + 1'b1;
  end

  NESClockGen clock_gen(
    .user_clk(controller_clk), .divider_reset(divider_reset),
    .reset_request(reset_request), .ppu_clk(ppu_clk),
    .reset_nes(reset_nes), .run_nes(run_nes)
  );

  // Match the corrected production path: controller data and raw ACK are
  // registered together, so NES consumes the controller byte directly.
  assign memory_din_cpu = controller_cpu_mux;

  NES4KMemoryController #(.NROM_PRG(1)) memory(
    .clk(clk_21), .ref_clk(ref_clk), .cycle(ppu_cycle),
    .read_cpu(memory_read_cpu), .read_ppu(memory_read_ppu), .write_ppu(chr_write),
    .addr_ppu({2'b00,chr_linaddr}), .din_ppu(chr_from_ppu),
    .dout_cpu(controller_cpu_mux), .dout_ppu(memory_din_ppu),
    .cart_cpu_addr(cart_cpu_addr), .cart_cpu_din(prg_din), .cart_cpu_we(prg_write),
    .cart_cpu_req(hyperram_req), .reset(reset_nes), .raw_reset(reset_request),
    .clk_dram(memory_clk), .pll_lock(pll_lock),
    .cart_cpu_req_addr(hyperram_addr), .cart_cpu_req_data(hyperram_data),
    .cart_cpu_req_we(hyperram_we), .cart_cpu_ack(controller_ack),
    .cart_cpu_req_rdata(controller_cpu_data),
    .loader_chr_we(1'b0), .loader_chr_re(1'b0), .loader_chr_addr(13'b0),
    .loader_chr_wdata(8'b0), .loader_chr_rdata(),
    .ps_calib(calibrated), .clk_mctr(controller_clk),
    .O_hpram_ck(hck), .O_hpram_ck_n(hck_n), .IO_hpram_rwds(hrwds),
    .IO_hpram_dq(hdq), .O_hpram_reset_n(hrst_n), .O_hpram_cs_n(hcs_n),
    .cart_cpu_req_word(controller_cpu_word),
    .cart_cpu_req_word_mask(controller_cpu_word_mask), .ppu_clk(ppu_clk), .loader_prg_wide(1'b0), .loader_prg_wdata(32'b0)
  );

  // Count HyperRAM wait cycles and accepted controller commands. The response
  // byte and ACK are already registered together by the controller.
  always @(posedge clk_21) begin
    if (!reset_nes) begin
    if (saw_dma && hyperram_req && !nes_ack && dut.hyperram_wait)
        waited_cycles <= waited_cycles + 1;
    end
  end

  // cmd_en_r is a one-controller-clock pulse, so count it in its source
  // domain instead of the /4 clk_21 statistics domain.
  always @(posedge controller_clk) begin
    if (!reset_nes && memory.gowin_bridge.cmd_en) begin
      accepted_commands <= accepted_commands + 1;
      if (saw_dma && dut.dma_aout_enable && dut.dma_read)
        dma_commands <= dma_commands + 1;
    end
  end

  NES #(.USE_LOGIC_MICROCODE(1), .USE_HYPERRAM_HANDSHAKE(1),
        .USE_CPU_PRG_WORD_CACHE(1), .ENABLE_DMC(ENABLE_DMC), .ENABLE_APU(ENABLE_APU)) dut(
    .clk(ppu_clk), .reset(reset_nes), .ce(run_nes), .ppu_frame_start(1'b0),
    .mapper_flags(32'h00008100), .sample(sample), .color(color),
    .joypad_strobe(joypad_strobe), .joypad_clock(joypad_clock),
    .joypad_data(2'b0), .audio_channels(5'b0),
    .chr_linaddr(chr_linaddr), .memory_read_cpu(memory_read_cpu),
    .memory_din_cpu(memory_din_cpu), .memory_read_ppu(memory_read_ppu),
    .memory_din_ppu(memory_din_ppu), .chr_write(chr_write), .chr_from_ppu(chr_from_ppu),
    .cycle(ppu_cycle), .scanline(scanline), .addr(addr),
    .prg_linaddr(prg_linaddr), .prg_din(prg_din),
    .prg_read(prg_read), .prg_write(prg_write),
    .cpu_cycle_counter(cpu_cycle_counter), .dbgadr(dbgadr), .dbgctr(dbgctr),
    .dbg_source(dbg_source), .dbg_rom_data(dbg_rom_data),
    .dbg_ram_write(dbg_ram_write), .dbg_readback(dbg_readback),
    .txs(txs), .rxs(1'b1), .hyperram_ack(nes_ack),
    .hyperram_req(hyperram_req), .hyperram_addr(hyperram_addr),
    .hyperram_data(hyperram_data), .hyperram_we(hyperram_we),
    .sprite_pixel_count(sprite_pixel_count), .ppu_render_enable(render_enable),
    .ppu_oam_write_count(oam_write_count), .ppu_selected_sprite_seen(selected_sprite_seen),
    .dbg_core_read(dbg_core_read), .ppu_sprite0_hit(),
    .dbg_test_result(dbg_test_result), .dbg_ppumask_last(dbg_ppumask_last),
    .dbg_ppumask_write_count(dbg_ppumask_write_count),
    .dbg_ram0f_trace(dbg_ram0f_trace), .dbg_ram0f_seen(dbg_ram0f_seen),
    .dbg_case_sprite_pixel_seen(dbg_case_sprite_pixel_seen),
    .dbg_case_bg_overlap_seen(dbg_case_bg_overlap_seen),
    .dbg_case_sprite0_hit_seen(dbg_case_sprite0_hit_seen),
    .dbg_case_overflow_seen(dbg_case_overflow_seen),
    .dbg_status_read_seen(dbg_status_read_seen), .dbg_status_bit(dbg_status_bit),
    .dbg_eval_state(dbg_eval_state), .dbg_eval_oam_ptr(dbg_eval_oam_ptr),
    .dbg_eval_scanline(dbg_eval_scanline), .dbg_eval_cycle(dbg_eval_cycle),
    .dbg_eval_ppu_status(dbg_eval_ppu_status),
    .dbg_eval_overflow_at_read(dbg_eval_overflow_at_read),
    .dbg_oam_dma_start(dbg_oam_dma_start), .dbg_oam_dma_page(dbg_oam_dma_page),
    .dbg_cpu_commit_count(dbg_cpu_commit_count),
    .dbg_cpu_stats_toggle(dbg_cpu_stats_toggle),
    .dbg_access_probe_cpu_req(dbg_access_probe_cpu_req),
    .dbg_access_probe_cpu_advance(dbg_access_probe_cpu_advance),
    .dbg_access_probe_response_ready(dbg_access_probe_response_ready),
    .hyperram_word(controller_cpu_word),
    .hyperram_word_mask(controller_cpu_word_mask)
  );
  wire cpu_transfer_commit = dut.apu_ce && !dut.pause_cpu && !dut.hyperram_wait;

  // Reconstruct the old address latch independently. Cover every pending
  // PPU edge, even an odd ACK phase before the DMA can retire its read.
  logic [15:0] captured_dma_addr;
  always @(posedge ppu_clk) if (!reset_nes) begin
    if (run_nes && dut.cpu_cycle_counter==0 && !dut.hyperram_busy &&
        dut.external_cpu_request && dut.dma_aout_enable && dut.dma_read)
      captured_dma_addr <= dut.dma_aout;
    if (dut.dma_hyper_read_pending && (!dut.dma_bus_read || addr!==captured_dma_addr))
      $fatal(1,"pending DMA address changed: %04x expected %04x",addr,captured_dma_addr);
  end

  // Check the V1.0.96 launch boundary on the real NES mailbox-capture edge.
  // Address/data/direction must be captured together; idle ACK launches REQ
  // immediately, while a stale high ACK must hold REQ low until it retires.
  always @(posedge ppu_clk) begin : check_nes_request_capture
    logic ack_at_capture;
    logic [21:0] address_at_capture;
    logic [7:0] data_at_capture;
    logic write_at_capture;
    if (!reset_nes && run_nes && dut.cpu_cycle_counter==0 &&
        !dut.hyperram_busy && dut.external_cpu_request) begin
      ack_at_capture = nes_ack;
      address_at_capture = dut.prg_linaddr;
      data_at_capture = dut.prg_din;
      write_at_capture = dut.prg_write;
      request_capture_count = request_capture_count + 1;
      trace_transaction_id = trace_transaction_id + 1;
      trace_wait_opportunities = 0;
      expected_req_addr = address_at_capture;
      expected_req_data = data_at_capture;
      expected_req_we = write_at_capture;
      expected_req_valid = 1;
      #1;
      trace_event("REQ_CAPTURE",trace_transaction_id,dut.cpu_cycle_counter,
        dut.cpu_debug_pc,dut.cpu_addr,dut.prg_linaddr,hyperram_addr,
        hyperram_data,hyperram_we,hyperram_req,nes_ack,dut.hyperram_busy,
        dut.hyperram_wait,dut.from_data_bus,cpu_transfer_commit,
        dut.dma_hyper_read_pending,dut.odd_or_even,trace_wait_opportunities);
      if (hyperram_addr !== address_at_capture ||
          hyperram_data !== data_at_capture || hyperram_we !== write_at_capture)
        $fatal(1,"mailbox mismatch: got %06x/%02x/%b expected %06x/%02x/%b",
               hyperram_addr,hyperram_data,hyperram_we,
               address_at_capture,data_at_capture,write_at_capture);
      if (ack_at_capture) begin
        ack_high_capture_count = ack_high_capture_count + 1;
        if (hyperram_req !== 1'b0)
          $fatal(1,"stale ACK reused: REQ asserted while ACK was high at capture");
      end else if (EXPECT_EARLY_REQ) begin
        immediate_req_count = immediate_req_count + 1;
        if (hyperram_req !== 1'b1)
          $fatal(1,"idle ACK did not launch REQ on the capture edge");
      end else begin
        if (hyperram_req !== 1'b0)
          $fatal(1,"V1.0.95 control unexpectedly launched REQ on capture edge");
      end
    end
  end

  always @(posedge controller_clk) begin : check_nrom_read_only
    if (!reset_nes && hyperram_req && hyperram_we)
      $fatal(1,"CPU/DMA external PRG port issued a write");
  end

  // The memory controller synchronizes REQ but samples the request bundle
  // directly. Check its registered command state after the accepting edge,
  // rather than merely rechecking the combinational input pins.
  always @(posedge controller_clk) begin : check_controller_request_accept
    if (!reset_nes && memory.gowin_bridge.state==memory.gowin_bridge.IDLE && memory.gowin_bridge.req_sync &&
        !memory.cart_cpu_ack && memory.gowin_bridge.command_gap==0) begin
      if (!expected_req_valid)
        $fatal(1,"controller accepted a request with no NES mailbox capture");
      #1;
      if (memory.gowin_bridge.addr !== {1'b0,expected_req_addr[21:4],3'b0} ||
          expected_req_we !== 1'b0 ||
          memory.gowin_bridge.word_lane !== expected_req_addr[3:2] ||
          memory.gowin_bridge.cmd !== expected_req_we ||
          memory.gowin_bridge.state !== (expected_req_we ? memory.gowin_bridge.WRITE : memory.gowin_bridge.READ))
        $fatal(1,"controller latched wrong request: addr=%06x data=%02x lane=%x we=%b state=%0d expected addr=%06x data=%02x lane=%x we=%b",
               memory.gowin_bridge.addr,memory.gowin_bridge.wr_data[7:0],memory.gowin_bridge.word_lane,memory.gowin_bridge.cmd,memory.gowin_bridge.state,
               {1'b0,expected_req_addr[21:4],3'b0},expected_req_data,
               expected_req_addr[3:0],expected_req_we);
      controller_accept_count = controller_accept_count + 1;
      trace_event("CTRL_ACCEPT",trace_transaction_id,dut.cpu_cycle_counter,
        dut.cpu_debug_pc,dut.cpu_addr,memory.gowin_bridge.addr,hyperram_addr,
        memory.gowin_bridge.wr_data[7:0],memory.gowin_bridge.cmd,hyperram_req,controller_ack,
        dut.hyperram_busy,dut.hyperram_wait,dut.from_data_bus,
        cpu_transfer_commit,dut.dma_hyper_read_pending,dut.odd_or_even,
        trace_wait_opportunities);
      expected_req_valid = 0;
    end
  end

  // Trace the user-clock response edge separately from the PPU-domain consume
  // opportunity. This makes the fractional PPU/user-clock phase observable.
  always @(posedge controller_clk) begin : trace_controller_ack
    #1;
    if (controller_ack && !trace_controller_ack_prev)
      trace_event("ACK_RETURN",trace_transaction_id,dut.cpu_cycle_counter,
        dut.cpu_debug_pc,dut.cpu_addr,memory.gowin_bridge.addr,hyperram_addr,
        memory.dout_cpu_hyper,memory.gowin_bridge.cmd,hyperram_req,controller_ack,
        dut.hyperram_busy,dut.hyperram_wait,dut.from_data_bus,
        cpu_transfer_commit,dut.dma_hyper_read_pending,dut.odd_or_even,
        trace_wait_opportunities);
    trace_controller_ack_prev = controller_ack;
  end

  always @(posedge ppu_clk) begin
    if (dut.apu_ce && dut.hyperram_busy) begin
      if (dut.hyperram_wait) trace_wait_opportunities = trace_wait_opportunities + 1;
      trace_event("CPU_OPPORTUNITY",trace_transaction_id,dut.cpu_cycle_counter,
        dut.cpu_debug_pc,dut.cpu_addr,dut.prg_linaddr,hyperram_addr,
        hyperram_data,hyperram_we,hyperram_req,nes_ack,dut.hyperram_busy,
        dut.hyperram_wait,dut.from_data_bus,cpu_transfer_commit,
        dut.dma_hyper_read_pending,dut.odd_or_even,trace_wait_opportunities);
      if (cpu_transfer_commit && dut.external_cpu_request)
        trace_event("CPU_CONSUME",trace_transaction_id,dut.cpu_cycle_counter,
          dut.cpu_debug_pc,dut.cpu_addr,dut.prg_linaddr,hyperram_addr,
          dut.from_data_bus,dut.prg_write,hyperram_req,nes_ack,
          dut.hyperram_busy,dut.hyperram_wait,dut.from_data_bus,1'b1,
          dut.dma_hyper_read_pending,dut.odd_or_even,trace_wait_opportunities);
      if (dut.dma_ce && dut.dma_hyper_read_pending && !dut.odd_or_even &&
          dut.hyperram_req && nes_ack)
        trace_event("DMA_CONSUME",trace_transaction_id,dut.cpu_cycle_counter,
          dut.cpu_debug_pc,addr,dut.dma_hyper_read_addr,hyperram_addr,
          dut.from_data_bus,dut.prg_write,hyperram_req,nes_ack,
          dut.hyperram_busy,dut.hyperram_wait,dut.from_data_bus,1'b0,1'b1,
          dut.odd_or_even,trace_wait_opportunities);
    end

    if (USE_BOARD_CPU_DMA_ROM && dut.mw_ppu && addr == 16'h2007 &&
        (dut.dbus == 8'h29 || dut.dbus == 8'h16)) begin
      board_result_color = dut.dbus;
      $display("BOARD_TEST_RESULT color=%02x time=%0t PC=%04x",board_result_color,$time,dut.cpu_debug_pc);
    end

    if (dut.apu_ce && dut.dma_hyper_read_pending && dut.hyperram_busy &&
        dut.hyperram_req && nes_ack) begin
      if (dut.odd_or_even) ack_odd = ack_odd + 1;
      else ack_even = ack_even + 1;
    end
    if (hyperram_req && !hyper_req_prev)
      req_rise_count = req_rise_count + 1;
    if (!reset_nes && addr == 16'h4014 && dut.mw_int) begin
      if (!saw_dma) begin
        if (dut.cpu_dout !== 8'h80)
          $fatal(1,"test ROM setup failed: $4014 page=%02x, expected $80",dut.cpu_dout);
        saw_dma = 1;
        $display("DMA trigger: page=%02x at %0t", dut.cpu_dout, $time);
      end
    end
    if (saw_dma && hyperram_req && !hyper_req_prev &&
        dut.dma_aout_enable && dut.dma_read) begin
      if (dut.dma_aout[15:8] !== 8'h80)
        $fatal(1,"DMA source page changed: %04x",dut.dma_aout);
      if (hyperram_addr[21:8] !== 0 || hyperram_addr[7:0] !== (dma_reads*4))
        $fatal(1,"DMA HyperRAM request[%0d]=%06x expected word base %06x",dma_reads,
               hyperram_addr,dma_reads*4);
      dma_reads = dma_reads + 1;
    end
    if (saw_dma && dut.cpu_prg_word_cache_hit) cpu_cache_hits = cpu_cache_hits + 1;
    hyper_req_prev <= hyperram_req;

    if (saw_dma && dut.ppu_cs && dut.mw_ppu && addr == 16'h2004) begin
      if (dma_writes >= 256) $fatal(1,"unexpected extra OAM DMA write");
      if (dut.dbus !== prg_rom[dma_writes])
        $fatal(1,"OAM write[%0d]=%02x expected %02x",dma_writes,
               dut.dbus,prg_rom[dma_writes]);
      dma_writes = dma_writes + 1;
    end
    if (saw_dma && dut.ppu_cs && dut.mr_ppu && addr == 16'h2004) begin
      if (oam_reads >= 256) $fatal(1,"unexpected extra CPU OAM read");
      if (dut.ppu_dout !== (((oam_reads&3)==2)?(prg_rom[oam_reads]&8'hE3):prg_rom[oam_reads]))
        $fatal(1,"CPU $2004 read[%0d]=%02x expected %02x",
               oam_reads,dut.ppu_dout,
               ((oam_reads&3)==2)?(prg_rom[oam_reads]&8'hE3):prg_rom[oam_reads]);
      oam_reads = oam_reads + 1;
    end
    if (saw_dma && dut.apu_ce && !dut.pause_cpu && !dut.hyperram_wait &&
        dut.cpu_mr && dut.cpu_addr == 16'h2004) begin
      if (cpu_oam_reads >= 256) $fatal(1,"unexpected extra CPU $2004 sample");
      if (dut.from_data_bus !== (((cpu_oam_reads&3)==2)?
          (prg_rom[cpu_oam_reads]&8'hE3):prg_rom[cpu_oam_reads]))
        $fatal(1,"CPU DIN[$2004][%0d]=%02x expected %02x",
               cpu_oam_reads,dut.from_data_bus,
               ((cpu_oam_reads&3)==2)?(prg_rom[cpu_oam_reads]&8'hE3):prg_rom[cpu_oam_reads]);
      cpu_oam_reads = cpu_oam_reads + 1;
    end
  end

  initial begin
    trace_fd = $fopen("hyperram_request_trace.csv","w");
    if (trace_fd == 0) $fatal(1,"could not open hyperram_request_trace.csv");
    $fdisplay(trace_fd,"event,time_ps,transaction_id,cpu_phase,pc,cpu_addr,prg_or_dma_addr,req_addr,data_or_readback,we,req,ack,busy,wait,cpu_din,cpu_commit,dma_pending,dma_phase,wait_cpu_opportunities");
    if (USE_BOARD_CPU_DMA_ROM) begin
      $readmemh("board_cpu_dma_prg.hex",prg_rom);
    end else begin
      for (int i=0;i<16384;i++) prg_rom[i]=8'((i*37)+11);
      prg_rom[0]=8'hA9; prg_rom[1]=8'h80;
      prg_rom[2]=8'h8D; prg_rom[3]=8'h14; prg_rom[4]=8'h40;
      prg_rom[5]=8'hA9; prg_rom[6]=8'h00;
      prg_rom[7]=8'h8D; prg_rom[8]=8'h01; prg_rom[9]=8'h20;
      prg_rom[10]=8'hA2; prg_rom[11]=8'h00;
      prg_rom[12]=8'h8E; prg_rom[13]=8'h03; prg_rom[14]=8'h20;
      prg_rom[15]=8'hAD; prg_rom[16]=8'h04; prg_rom[17]=8'h20;
      prg_rom[18]=8'hE8;
      prg_rom[19]=8'h8E; prg_rom[20]=8'h03; prg_rom[21]=8'h20;
      prg_rom[22]=8'hD0; prg_rom[23]=8'hF7;
      prg_rom[24]=8'hA9; prg_rom[25]=8'hA5;
      prg_rom[26]=8'h8D; prg_rom[27]=8'h00; prg_rom[28]=8'h02;
      prg_rom[29]=8'hA9; prg_rom[30]=8'h5A;
      prg_rom[31]=8'h8D; prg_rom[32]=8'h01; prg_rom[33]=8'h02;
      prg_rom[34]=8'hA9; prg_rom[35]=8'hC3;
      prg_rom[36]=8'h8D; prg_rom[37]=8'h02; prg_rom[38]=8'h02;
      prg_rom[39]=8'hA9; prg_rom[40]=8'h3C;
      prg_rom[41]=8'h8D; prg_rom[42]=8'h03; prg_rom[43]=8'h02;
      prg_rom[44]=8'h4C; prg_rom[45]=8'h2C; prg_rom[46]=8'h80;
      prg_rom[14'h1FFC]=8'h00; prg_rom[14'h1FFD]=8'hC0;
      prg_rom[14'h3FFC]=8'h00; prg_rom[14'h3FFD]=8'hC0;
    end

    #1;
    for (int i=0;i<8192;i++) memory.gowin_bridge.hyperram_i.mem[i]=prg_rom[i];
    if (USE_BOARD_CPU_DMA_ROM) begin
      // The behavioral HyperRAM model used by the older integration test
      // aliases addresses above 8 KiB. Mirror the board ROM's 32 KiB reset
      // vector into that alias so the focused ROM boots at $C000.
      memory.gowin_bridge.hyperram_i.mem[13'h1FFC]=prg_rom[14'h3FFC];
      memory.gowin_bridge.hyperram_i.mem[13'h1FFD]=prg_rom[14'h3FFD];
    end
    repeat(8) @(posedge controller_clk);
    @(negedge controller_clk) core_reset=0;
    // Keep the PPU divider held while the board's clk_21 domain continues
    // running through ROM preparation, then release both NES reset controls.
    repeat(13) @(posedge controller_clk);
    @(negedge controller_clk) begin divider_reset=0; reset_request=0; end

    wait(dma_writes==256);
    if (USE_BOARD_CPU_DMA_ROM) begin
      wait(board_result_color==8'h29 || board_result_color==8'h16);
      if (board_result_color != 8'h29)
        $fatal(1,"board CPU/DMA test ROM reported failure color %02x",board_result_color);
      if (cpu_oam_reads != 256)
        $fatal(1,"board CPU/DMA test passed color before all OAM reads: %0d",cpu_oam_reads);
      wait(!expected_req_valid && !dut.hyperram_busy);
      repeat(3) @(posedge ppu_clk);
    end else begin
    while (memory.cpuram.mem[11'h203] !== 8'h3C) @(posedge ppu_clk);
    end
    repeat(12) @(posedge ppu_clk);
    if (dma_reads!=64) $fatal(1,"expected 64 HyperRAM word reads, got %0d",dma_reads);
    // Each 32-bit word miss starts one controller read command. Count command
    // pulses on controller_clk above so the /4 statistics clock cannot miss
    // the narrow cmd_en_r pulse.
    if (dma_commands!=dma_reads)
      $fatal(1,"Burst16 DMA command count unexpected: commands=%0d reads=%0d",dma_commands,dma_reads);
    if (cpu_cache_hits<192) $fatal(1,"CPU word cache hits too few: %0d",cpu_cache_hits);
    if (waited_cycles<256) $fatal(1,"HyperRAM wait path not exercised: %0d",waited_cycles);
    if (oam_reads!=256) $fatal(1,"expected 256 CPU OAM readback cycles, got %0d",oam_reads);
    if (cpu_oam_reads!=256) $fatal(1,"expected 256 CPU-sampled OAM bytes, got %0d",cpu_oam_reads);
    if ((ack_even+ack_odd)!=64)
      $fatal(1,"expected one observed ACK phase for each word miss; even/odd=%0d/%0d",ack_even,ack_odd);
    if (request_capture_count < 64 ||
        (EXPECT_EARLY_REQ && immediate_req_count < 64))
      $fatal(1,"same-edge REQ launches missing: captures=%0d immediate=%0d",
             request_capture_count,immediate_req_count);
    if (controller_accept_count != req_rise_count)
      $fatal(1,"request/accept mismatch: REQ rises=%0d controller accepts=%0d",
             req_rise_count,controller_accept_count);
    if (expected_req_valid)
      $fatal(1,"captured request was never accepted by HyperRAM controller");
    if (reset_abort_count != 1)
      $fatal(1,"expected one reset interruption of an in-flight request, got %0d",reset_abort_count);
    if (dut.dma_aout_enable) $fatal(1,"DMA bus not released");
`ifndef NES_4K_ENABLE_DIAGNOSTICS
    if (dbgadr !== 32'b0 || dbgctr !== 2'b0 || dbg_source !== 32'b0 ||
        dbg_rom_data !== 32'b0 || dbg_ram_write !== 32'b0 ||
        dbg_readback !== 32'b0 || dbg_core_read !== 32'b0 ||
        dbg_test_result !== 8'b0 || dbg_ppumask_last !== 8'b0 ||
        dbg_ppumask_write_count !== 16'b0 || dbg_ram0f_trace !== 16'b0 ||
        dbg_ram0f_seen !== 1'b0 || dbg_oam_dma_start !== 1'b0 ||
        dbg_oam_dma_page !== 8'b0 || dbg_cpu_commit_count !== 15'b0 ||
        dbg_cpu_stats_toggle !== 1'b0 ||
        sprite_pixel_count !== 16'b0 || oam_write_count !== 16'b0 ||
        selected_sprite_seen !== 1'b0)
      $fatal(1,"diagnostic outputs not zero with NES_4K_ENABLE_DIAGNOSTICS disabled");
`endif
    for (int i=0;i<256;i++) begin
      if (dut.ppu.sprite_ram.oam[i] !== (((i&3)==2)?(prg_rom[i]&8'hE3):prg_rom[i]))
        $fatal(1,"OAM[%0d]=%02x expected %02x",i,dut.ppu.sprite_ram.oam[i],
               ((i&3)==2)?(prg_rom[i]&8'hE3):prg_rom[i]);
    end
    if (USE_BOARD_CPU_DMA_ROM)
      $display("PASS: board CPU/DMA ROM reached green result; requests=%0d immediate_REQ=%0d ACK_high_wait=%0d accepted=%0d REQ_rises=%0d word_reads=%0d OAM_writes=%0d PPU_reads=%0d CPU_samples=%0d clk21_wait_ticks=%0d ACK even/odd=%0d/%0d",
               request_capture_count,immediate_req_count,ack_high_capture_count,
               controller_accept_count,req_rise_count,dma_reads,dma_writes,
               oam_reads,cpu_oam_reads,waited_cycles,ack_even,ack_odd);
    else
      $display("PASS: NES HyperRAM OAM DMA + 256 CPU-sampled $2004 bytes; captures=%0d immediate_REQ=%0d ACK_high_wait=%0d accepted=%0d REQ_rises=%0d word_reads=%0d CPU_cache_hits=%0d OAM_writes=%0d PPU_reads=%0d CPU_samples=%0d commands=%0d clk21_wait_ticks=%0d ACK even/odd=%0d/%0d PASS marker=A5 5A C3 3C",
             request_capture_count,immediate_req_count,ack_high_capture_count,
             controller_accept_count,req_rise_count,dma_reads,cpu_cache_hits,
             dma_writes,oam_reads,cpu_oam_reads,accepted_commands,waited_cycles,ack_even,ack_odd);
    if (trace_fd != -1) begin $fclose(trace_fd); trace_fd=-1; end
    $finish;
  end

  // Interrupt a live HyperRAM-backed OAM source read with the normal NES
  // reset path. Then discard the partial transfer and require a clean reboot
  // to complete the entire DMA and OAM readback checks.
  initial begin : reset_inflight_dma_request
    wait(!reset_nes);
    wait(saw_dma && dut.dma_hyper_read_pending && hyperram_req &&
         !nes_ack && memory.gowin_bridge.state==memory.gowin_bridge.READ);
    @(negedge controller_clk) reset_request = 1;
    wait(reset_nes);
    wait(!hyperram_req && !nes_ack);
    if (!reset_nes || hyperram_req || nes_ack)
      $fatal(1,"reset failed to cancel the in-flight HyperRAM DMA request");
    reset_abort_count = reset_abort_count + 1;

    // The transfer is intentionally aborted. Reset testbench accounting while
    // the core remains held, then judge the subsequent complete boot/DMA run.
    saw_dma = 0; hyper_req_prev = 0;
    request_capture_count = 0; immediate_req_count = 0; ack_high_capture_count = 0;
    controller_accept_count = 0; req_rise_count = 0; expected_req_valid = 0;
    dma_reads = 0; dma_writes = 0; oam_reads = 0; cpu_oam_reads = 0;
    accepted_commands = 0; dma_commands = 0; cpu_cache_hits = 0;
    waited_cycles = 0; ack_even = 0; ack_odd = 0;
    repeat(8) @(posedge ppu_clk);
    @(negedge controller_clk) reset_request = 0;
    $display("RESET_ABORT_PASS: in-flight DMA request cancelled; full test restarting");
  end

  initial begin
    #10ms;
    $fatal(1,"timeout: DMA writes=%0d HyperRAM word reads=%0d commands=%0d",
           dma_writes,dma_reads,accepted_commands);
  end
endmodule
