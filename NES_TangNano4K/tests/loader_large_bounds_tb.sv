`timescale 1ns/1ps
module loader_large_bounds_tb;
  reg clk=0, reset=1, valid=0;
  always #5 clk=!clk;
  reg [32:0] token=0;
  wire [31:0] addr;
  wire cyc, err;
  // Exercise the restored address bit with a larger memory window.
  jtag_user1_word_loader_ram #(.MEM_BYTES(32'h40000),.WORD_ADDR_WIDTH(16)) dut(
    .i_clk(clk),.i_rst(reset),.i_read_capture(1'b0),.i_token(token),
    .i_token_valid(valid),.i_write_mode(1'b1),.i_read_mode(1'b0),
    .i_wb_rdt(32'b0),.i_wb_ack(cyc),.i_wb_error(1'b0),
    .o_wb_adr(addr),.o_wb_cyc(cyc),.o_address_error_set(err));
  task set_addr(input [23:0] a,input bad);
    begin
      @(negedge clk); token={1'b1,8'h01,a}; valid=1;
      @(negedge clk); valid=0;
      if (err!==bad || (!bad && addr!==a)) $fatal(1,"set address %h",a);
    end
  endtask
  task send_word(input [31:0] a,input bad);
    begin
      @(negedge clk); token=33'h1234; valid=1; #1;
      if (cyc===bad || (!bad && addr!==a)) $fatal(1,"word address %h",a);
      @(negedge clk); valid=0;
      if (err!==bad) $fatal(1,"word error %h",a);
      @(negedge clk);
    end
  endtask
  initial begin
    repeat (3) @(negedge clk); reset=0;
    set_addr(24'h01fffc,0); send_word(32'h1fffc,0); send_word(32'h20000,0);
    set_addr(24'h03fffc,0); send_word(32'h3fffc,0); send_word(0,1);
    set_addr(24'h040000,1); set_addr(24'h020001,1);
    $display("PASS USER1 16-bit word address and 256 KiB window");
    $finish;
  end
endmodule
