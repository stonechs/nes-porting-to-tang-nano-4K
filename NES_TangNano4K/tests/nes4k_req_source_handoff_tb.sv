`timescale 1ns/1ps

module nes4k_req_source_handoff_tb;
  logic ref_clk=0, memory_clk=0;
  always #18.518519 ref_clk=~ref_clk;
  always #3.144654 memory_clk=~memory_clk;

  logic reset=1, raw_reset=1, pll_lock=1;
  logic nes_req=0, load_req=0, jtag_req=0;
  logic [21:0] nes_addr=0, load_addr=0, jtag_addr=0;
  logic [7:0] nes_data=0, load_data=0, jtag_data=0;
  logic nes_we=0, load_we=0, jtag_we=0;
  wire cart_req = nes_req || load_req || jtag_req;
  wire cart_ack;
  // Keep this priority identical to NES_TN4K's shared HyperRAM request mux.
  wire [21:0] cart_addr = jtag_req ? jtag_addr : load_req ? load_addr : nes_addr;
  wire [7:0] cart_data = jtag_req ? jtag_data : load_req ? load_data : nes_data;
  wire cart_we = jtag_req ? jtag_we : load_req ? 1'b1 : nes_we;

  wire [7:0] req_rdata, dout_cpu, dout_ppu, chr_rdata;
  wire [31:0] req_word;
  wire [3:0] req_word_mask;
  wire calibrated, user_clk;
  wire [0:0] hck,hck_n,hrst_n,hcs_n;
  tri [0:0] hrwds;
  tri [7:0] hdq;
  integer accepted=0;
  integer timeout_cycles;
  logic [21:0] expected_addr=0;
  logic [7:0] expected_data=0;
  logic expected_we=0, expected_valid=0;

  NES4KMemoryController memory(
    .clk(user_clk), .ref_clk(ref_clk), .cycle(9'b0),
    .read_cpu(1'b0), .read_ppu(1'b0), .write_ppu(1'b0),
    .addr_ppu(24'b0), .din_ppu(8'b0), .dout_cpu(dout_cpu), .dout_ppu(dout_ppu),
    .cart_cpu_addr(24'b0), .cart_cpu_din(8'b0), .cart_cpu_we(1'b0),
    .cart_cpu_req(cart_req), .ppu_clk(user_clk), .loader_prg_wide(1'b0), .loader_prg_wdata(32'b0), .reset(reset), .raw_reset(raw_reset),
    .clk_dram(memory_clk), .pll_lock(pll_lock),
    .cart_cpu_req_addr(cart_addr), .cart_cpu_req_data(cart_data),
    .cart_cpu_req_we(cart_we), .cart_cpu_ack(cart_ack),
    .cart_cpu_req_rdata(req_rdata),
    .loader_chr_we(1'b0), .loader_chr_re(1'b0), .loader_chr_addr(13'b0),
    .loader_chr_wdata(8'b0), .loader_chr_rdata(chr_rdata),
    .ps_calib(calibrated), .clk_mctr(user_clk),
    .O_hpram_ck(hck), .O_hpram_ck_n(hck_n), .IO_hpram_rwds(hrwds),
    .IO_hpram_dq(hdq), .O_hpram_reset_n(hrst_n), .O_hpram_cs_n(hcs_n),
    .dbg_nes_read_enable(1'b0), .dbg_nes_read_addr(), .dbg_nes_read_word(),
    .dbg_nes_read_lane(), .dbg_nes_read_seen(), .dbg_ppu_frame_start(1'b0),
    .dbg_oam_dma_start(1'b0), .dbg_oam_dma_page(8'b0),
    .dbg_cpu_oam_y_trace(), .dbg_cpu_oam_dma_y_trace(),
    .cart_cpu_req_word(req_word), .cart_cpu_req_word_mask(req_word_mask)
  );

  always @(posedge user_clk) begin
    if (!reset && memory.gowin_bridge.cmd_en) begin
      accepted = accepted + 1;
      if (!expected_valid)
        $fatal(1,"controller accepted an unowned or duplicate request");
      if (memory.gowin_bridge.addr !== {1'b0,expected_addr[21:4],3'b0} ||
          memory.gowin_bridge.cmd !== expected_we || memory.gowin_bridge.wr_data[7:0] !== expected_data ||
          memory.gowin_bridge.word_lane !== expected_addr[3:2])
        $fatal(1,"wrong owner bundle latched: addr=%06x cmd=%b data=%02x lane=%x expected=%06x/%b/%02x/%x",
               memory.gowin_bridge.addr,memory.gowin_bridge.cmd,memory.gowin_bridge.wr_data[7:0],memory.gowin_bridge.word_lane,
               expected_addr,expected_we,expected_data,expected_addr[3:2]);
      expected_valid = 0;
    end
    if (({1'b0,nes_req} + {1'b0,load_req} + {1'b0,jtag_req}) > 2'd1)
      $fatal(1,"shared request sources overlapped; mux ownership is ambiguous");
  end

  task automatic set_owner(input integer owner, input logic value);
    begin
      case (owner)
        0: nes_req=value;
        1: load_req=value;
        2: jtag_req=value;
        default: $fatal(1,"invalid request owner %0d",owner);
      endcase
    end
  endtask

  task automatic set_owner_fields(input integer owner,
                                  input logic [21:0] address,
                                  input logic [7:0] data,
                                  input logic write_enable);
    begin
      case (owner)
        0: begin nes_addr=address; nes_data=data; nes_we=write_enable; end
        1: begin load_addr=address; load_data=data; load_we=write_enable; end
        2: begin jtag_addr=address; jtag_data=data; jtag_we=write_enable; end
        default: $fatal(1,"invalid request owner %0d",owner);
      endcase
    end
  endtask

  task automatic transact(input integer owner,
                          input logic [21:0] address,
                          input logic [7:0] data,
                          input logic write_enable);
    integer cmd_before;
    logic [7:0] expected_read;
    begin
      if (cart_req || cart_ack || expected_valid)
        $fatal(1,"transaction started before prior REQ/ACK retired");
      expected_addr=address;
      expected_data=data;
      expected_we=write_enable;
      expected_valid=1;
      cmd_before=accepted;
      expected_read=memory.gowin_bridge.hyperram_i.mem[address[12:0]];
      @(negedge user_clk);
      set_owner_fields(owner,address,data,write_enable);
      set_owner(owner,1);
      timeout_cycles=0;
      while (!cart_ack && timeout_cycles<1200) begin
        @(posedge user_clk);
        timeout_cycles=timeout_cycles+1;
      end
      if (!cart_ack) $fatal(1,"owner %0d timed out waiting for ACK",owner);
      if (accepted != cmd_before+1)
        $fatal(1,"owner %0d expected one command, accepted delta=%0d",owner,accepted-cmd_before);
      if (memory.gowin_bridge.addr !== {1'b0,address[21:4],3'b0} ||
          memory.gowin_bridge.cmd !== write_enable || memory.gowin_bridge.wr_data[7:0] !== data ||
          memory.gowin_bridge.word_lane !== address[3:2])
        $fatal(1,"owner %0d command fields mismatch",owner);
      if (!write_enable && req_rdata !== expected_read)
        $fatal(1,"owner %0d read %02x expected %02x at %06x",owner,req_rdata,expected_read,address);

      @(negedge user_clk) set_owner(owner,0);
      timeout_cycles=0;
      while (cart_ack && timeout_cycles<20) begin
        @(posedge user_clk);
        timeout_cycles=timeout_cycles+1;
      end
      if (cart_ack) $fatal(1,"ACK did not retire after owner %0d dropped REQ",owner);
      repeat(2) @(posedge user_clk);
    end
  endtask

  initial begin
    #1;
    for (int i=0;i<8192;i++) memory.gowin_bridge.hyperram_i.mem[i]=8'(i*13+7);
    repeat(8) @(posedge user_clk);
    @(negedge user_clk) begin reset=0; raw_reset=0; end
    wait(calibrated);
    repeat(3) @(posedge user_clk);

    // Verify NES -> loader -> JTAG owner handoff with a mandatory shared-ACK
    // low interval between owners and request fields stable through acceptance.
    transact(0,22'h001235,8'hA5,1'b1);
    transact(1,22'h00124A,8'h5A,1'b1);
    transact(2,22'h0012B7,8'h00,1'b0);

    // Start another read, then cancel it with reset while the controller is
    // servicing the burst. Reset must clear the old ACK/REQ and permit a clean
    // new owner transaction after recovery.
    @(negedge user_clk);
    set_owner_fields(0,22'h0013C2,8'h00,1'b0);
    expected_addr=22'h0013C2; expected_data=8'h00; expected_we=0; expected_valid=1;
    set_owner(0,1);
    wait(memory.gowin_bridge.state==3'd1 && !cart_ack);
    @(negedge user_clk) begin
      set_owner(0,0);
      reset=1;
      raw_reset=1;
      expected_valid=0;
    end
    repeat(6) @(posedge user_clk);
    if (cart_req || cart_ack || memory.gowin_bridge.state!=0)
      $fatal(1,"reset left stale request/ACK state");
    @(negedge user_clk) begin reset=0; raw_reset=0; end
    wait(calibrated);
    repeat(3) @(posedge user_clk);
    if (cart_ack) $fatal(1,"stale ACK survived reset recovery");
    transact(2,22'h0014D9,8'h00,1'b0);

    if (accepted!=4) $fatal(1,"expected 4 accepted commands including post-reset recovery, got %0d",accepted);
    $display("PASS: shared NES/loader/JTAG request handoff; accepted=%0d, reset-aborted request retired, post-reset read passed",accepted);
    $finish;
  end

  initial begin
    #10ms;
    $fatal(1,"timeout in shared request handoff test");
  end
endmodule
