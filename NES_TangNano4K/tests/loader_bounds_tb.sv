`timescale 1ns/1ps
module loader_bounds_tb;
  reg clk=0, reset=1, valid=0;
  always #5 clk=!clk;
  reg [32:0] token=0;
  wire [31:0] addr;
  wire cyc, err;
  jtag_user1_word_loader_ram #(.MEM_BYTES(32'h0100_0000),.WORD_ADDR_WIDTH(22)) dut(
    .i_clk(clk),.i_rst(reset),.i_read_capture(1'b0),.i_token(token),
    .i_token_valid(valid),.i_write_mode(1'b1),.i_read_mode(1'b0),
    .i_wb_rdt(32'b0),.i_wb_ack(cyc),.i_wb_error(1'b0),
    .o_wb_adr(addr),.o_wb_cyc(cyc),.o_address_error_set(err));
  task automatic set_addr(input [23:0] a,input bad);
    begin
      @(negedge clk); token={1'b1,8'h01,a}; valid=1;
      @(negedge clk); valid=0;
      if (err!==bad || (!bad && addr!==a)) $fatal(1,"set address %h",a);
    end
  endtask
  task automatic send_word(input [31:0] a,input bad);
    begin
      @(negedge clk); token=33'h1234; valid=1;
      #1;
      if (cyc===bad || (!bad && addr!==a)) $fatal(1,"word address %h",a);
      @(negedge clk); valid=0;
      if (err!==bad) $fatal(1,"word error %h",a);
      @(negedge clk);
    end
  endtask
  initial begin
    repeat (3) @(negedge clk); reset=0;
    set_addr(0,0);
    // The counter transports all 24 address bits. Device selection and
    // holes are checked by the bridge, not by truncating SET_ADDR.
    for (integer i=0;i<32'h40000;i=i+4) send_word(i,0);
    set_addr(24'h3ffffc,0); send_word(32'h3ffffc,0); send_word(32'h400000,0);
    set_addr(24'h801ffc,0); send_word(32'h801ffc,0); send_word(32'h802000,0);
    set_addr(24'hfffffc,0); send_word(32'hfffffc,0); send_word(0,1);
    set_addr(24'h000001,1); set_addr(24'hffffff,1); send_word(0,1);
    set_addr(24'h800000,0); send_word(32'h800000,0);
    $display("PASS USER1 22-bit word counter, continuous 256 KiB, high addresses and wrap guard");
    $finish;
  end
endmodule
