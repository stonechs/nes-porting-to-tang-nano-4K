// Generated from LiteX hyperbus.py; defaults except clk_ratio=2:1.
// Copyright (c) 2019-2024 Florent Kermarrec <florent@enjoy-digital.fr>
// Copyright (c) 2024 MoTeC <www.motec.com.au>
// SPDX-License-Identifier: BSD-2-Clause
/* Machine-generated using Migen */
module litex_hyperram_safe_core(
	output hr_clk,
	output hr_rst_n,
	output hr_cs_n,
	output reg [7:0] hr_dq_o,
	input [7:0] hr_dq_i,
	output hr_dq_oe,
	output hr_rwds_o,
	input hr_rwds_i,
	output hr_rwds_oe,
	input [29:0] bus_adr,
	input [31:0] bus_dat_w,
	output reg [31:0] bus_dat_r,
	input [3:0] bus_sel,
	input bus_cyc,
	input bus_stb,
	output reg bus_ack,
	input bus_we,
	input [2:0] bus_cti,
	input [1:0] bus_bte,
	input hr_reset_req,
	input sys_clk,
	input sys_rst,
	input sys2x_clk,
	input sys2x_rst
);

wire hyperramsdrphy_sink_valid;
reg hyperramsdrphy_sink_ready;
wire hyperramsdrphy_sink_first;
wire hyperramsdrphy_sink_last;
wire hyperramsdrphy_sink_payload_cmd;
wire hyperramsdrphy_sink_payload_dat_w;
wire hyperramsdrphy_sink_payload_dat_r;
wire [7:0] hyperramsdrphy_sink_payload_dq;
wire hyperramsdrphy_sink_payload_dq_oe;
wire hyperramsdrphy_sink_payload_rwds;
wire hyperramsdrphy_sink_payload_rwds_oe;
reg hyperramsdrphy_source_valid;
wire hyperramsdrphy_source_ready;
reg hyperramsdrphy_source_first = 1'd0;
reg hyperramsdrphy_source_last;
reg [7:0] hyperramsdrphy_source_payload_dq;
wire hyperramsdrphy_ios_rst_n;
reg hyperramsdrphy_ios_clk;
reg hyperramsdrphy_ios_cs_n;
reg [7:0] hyperramsdrphy_ios_dq_o;
reg hyperramsdrphy_ios_dq_oe;
reg [7:0] hyperramsdrphy_ios_dq_i;
reg hyperramsdrphy_ios_rwds_o;
reg hyperramsdrphy_ios_rwds_oe;
wire hyperramsdrphy_ios_rwds_i;
reg [1:0] hyperramsdrphy_phase = 2'd0;
wire hyperramsdrphy_rise;
wire hyperramsdrphy_fall;
reg hyperram_clk;
reg hyperramsdrphy_rwds_i_d = 1'd0;
wire syncfifo0_sink_valid;
wire syncfifo0_sink_ready;
wire syncfifo0_sink_first;
wire syncfifo0_sink_last;
wire syncfifo0_sink_payload_cmd;
wire syncfifo0_sink_payload_dat_w;
wire syncfifo0_sink_payload_dat_r;
wire [7:0] syncfifo0_sink_payload_dq;
wire syncfifo0_sink_payload_dq_oe;
wire syncfifo0_sink_payload_rwds;
wire syncfifo0_sink_payload_rwds_oe;
wire syncfifo0_source_valid;
wire syncfifo0_source_ready;
wire syncfifo0_source_first;
wire syncfifo0_source_last;
wire syncfifo0_source_payload_cmd;
wire syncfifo0_source_payload_dat_w;
wire syncfifo0_source_payload_dat_r;
wire [7:0] syncfifo0_source_payload_dq;
wire syncfifo0_source_payload_dq_oe;
wire syncfifo0_source_payload_rwds;
wire syncfifo0_source_payload_rwds_oe;
wire syncfifo0_syncfifo0_we;
wire syncfifo0_syncfifo0_writable;
wire syncfifo0_syncfifo0_re;
wire syncfifo0_syncfifo0_readable;
wire [15:0] syncfifo0_syncfifo0_din;
wire [15:0] syncfifo0_syncfifo0_dout;
reg [2:0] syncfifo0_level = 3'd0;
reg syncfifo0_replace = 1'd0;
reg [1:0] syncfifo0_produce = 2'd0;
reg [1:0] syncfifo0_consume = 2'd0;
reg [1:0] syncfifo0_wrport_adr;
wire [15:0] syncfifo0_wrport_dat_r;
wire syncfifo0_wrport_we;
wire [15:0] syncfifo0_wrport_dat_w;
wire syncfifo0_do_read;
wire [1:0] syncfifo0_rdport_adr;
wire [15:0] syncfifo0_rdport_dat_r;
wire syncfifo0_fifo_in_payload_cmd;
wire syncfifo0_fifo_in_payload_dat_w;
wire syncfifo0_fifo_in_payload_dat_r;
wire [7:0] syncfifo0_fifo_in_payload_dq;
wire syncfifo0_fifo_in_payload_dq_oe;
wire syncfifo0_fifo_in_payload_rwds;
wire syncfifo0_fifo_in_payload_rwds_oe;
wire syncfifo0_fifo_in_first;
wire syncfifo0_fifo_in_last;
wire syncfifo0_fifo_out_payload_cmd;
wire syncfifo0_fifo_out_payload_dat_w;
wire syncfifo0_fifo_out_payload_dat_r;
wire [7:0] syncfifo0_fifo_out_payload_dq;
wire syncfifo0_fifo_out_payload_dq_oe;
wire syncfifo0_fifo_out_payload_rwds;
wire syncfifo0_fifo_out_payload_rwds_oe;
wire syncfifo0_fifo_out_first;
wire syncfifo0_fifo_out_last;
wire syncfifo1_sink_valid;
wire syncfifo1_sink_ready;
wire syncfifo1_sink_first;
wire syncfifo1_sink_last;
wire [7:0] syncfifo1_sink_payload_dq;
wire syncfifo1_source_valid;
wire syncfifo1_source_ready;
wire syncfifo1_source_first;
wire syncfifo1_source_last;
wire [7:0] syncfifo1_source_payload_dq;
wire syncfifo1_syncfifo1_we;
wire syncfifo1_syncfifo1_writable;
wire syncfifo1_syncfifo1_re;
wire syncfifo1_syncfifo1_readable;
wire [9:0] syncfifo1_syncfifo1_din;
wire [9:0] syncfifo1_syncfifo1_dout;
reg [2:0] syncfifo1_level = 3'd0;
reg syncfifo1_replace = 1'd0;
reg [1:0] syncfifo1_produce = 2'd0;
reg [1:0] syncfifo1_consume = 2'd0;
reg [1:0] syncfifo1_wrport_adr;
wire [9:0] syncfifo1_wrport_dat_r;
wire syncfifo1_wrport_we;
wire [9:0] syncfifo1_wrport_dat_w;
wire syncfifo1_do_read;
wire [1:0] syncfifo1_rdport_adr;
wire [9:0] syncfifo1_rdport_dat_r;
wire [7:0] syncfifo1_fifo_in_payload_dq;
wire syncfifo1_fifo_in_first;
wire syncfifo1_fifo_in_last;
wire [7:0] syncfifo1_fifo_out_payload_dq;
wire syncfifo1_fifo_out_first;
wire syncfifo1_fifo_out_last;
wire tx_cdc_sink_sink_valid;
wire tx_cdc_sink_sink_ready;
wire tx_cdc_sink_sink_first;
wire tx_cdc_sink_sink_last;
wire tx_cdc_sink_sink_payload_cmd;
wire tx_cdc_sink_sink_payload_dat_w;
wire tx_cdc_sink_sink_payload_dat_r;
wire [7:0] tx_cdc_sink_sink_payload_dq;
wire tx_cdc_sink_sink_payload_dq_oe;
wire tx_cdc_sink_sink_payload_rwds;
wire tx_cdc_sink_sink_payload_rwds_oe;
wire tx_cdc_source_source_valid;
wire tx_cdc_source_source_ready;
wire tx_cdc_source_source_first;
wire tx_cdc_source_source_last;
wire tx_cdc_source_source_payload_cmd;
wire tx_cdc_source_source_payload_dat_w;
wire tx_cdc_source_source_payload_dat_r;
wire [7:0] tx_cdc_source_source_payload_dq;
wire tx_cdc_source_source_payload_dq_oe;
wire tx_cdc_source_source_payload_rwds;
wire tx_cdc_source_source_payload_rwds_oe;
wire tx_cdc_cdc_sink_valid;
wire tx_cdc_cdc_sink_ready;
wire tx_cdc_cdc_sink_first;
wire tx_cdc_cdc_sink_last;
wire tx_cdc_cdc_sink_payload_cmd;
wire tx_cdc_cdc_sink_payload_dat_w;
wire tx_cdc_cdc_sink_payload_dat_r;
wire [7:0] tx_cdc_cdc_sink_payload_dq;
wire tx_cdc_cdc_sink_payload_dq_oe;
wire tx_cdc_cdc_sink_payload_rwds;
wire tx_cdc_cdc_sink_payload_rwds_oe;
wire tx_cdc_cdc_source_valid;
wire tx_cdc_cdc_source_ready;
wire tx_cdc_cdc_source_first;
wire tx_cdc_cdc_source_last;
wire tx_cdc_cdc_source_payload_cmd;
wire tx_cdc_cdc_source_payload_dat_w;
wire tx_cdc_cdc_source_payload_dat_r;
wire [7:0] tx_cdc_cdc_source_payload_dq;
wire tx_cdc_cdc_source_payload_dq_oe;
wire tx_cdc_cdc_source_payload_rwds;
wire tx_cdc_cdc_source_payload_rwds_oe;
wire tx_cdc_cdc_asyncfifo_we;
wire tx_cdc_cdc_asyncfifo_writable;
wire tx_cdc_cdc_asyncfifo_re;
wire tx_cdc_cdc_asyncfifo_readable;
wire [15:0] tx_cdc_cdc_asyncfifo_din;
wire [15:0] tx_cdc_cdc_asyncfifo_dout;
wire tx_cdc_cdc_graycounter0_ce;
(* no_retiming = "true" *) reg [2:0] tx_cdc_cdc_graycounter0_q = 3'd0;
wire [2:0] tx_cdc_cdc_graycounter0_q_next;
reg [2:0] tx_cdc_cdc_graycounter0_q_binary = 3'd0;
reg [2:0] tx_cdc_cdc_graycounter0_q_next_binary;
wire tx_cdc_cdc_graycounter1_ce;
(* no_retiming = "true" *) reg [2:0] tx_cdc_cdc_graycounter1_q = 3'd0;
wire [2:0] tx_cdc_cdc_graycounter1_q_next;
reg [2:0] tx_cdc_cdc_graycounter1_q_binary = 3'd0;
reg [2:0] tx_cdc_cdc_graycounter1_q_next_binary;
wire [2:0] tx_cdc_cdc_produce_rdomain;
wire [2:0] tx_cdc_cdc_consume_wdomain;
wire [1:0] tx_cdc_cdc_wrport_adr;
wire [15:0] tx_cdc_cdc_wrport_dat_r;
wire tx_cdc_cdc_wrport_we;
wire [15:0] tx_cdc_cdc_wrport_dat_w;
wire [1:0] tx_cdc_cdc_rdport_adr;
wire [15:0] tx_cdc_cdc_rdport_dat_r;
wire tx_cdc_cdc_fifo_in_payload_cmd;
wire tx_cdc_cdc_fifo_in_payload_dat_w;
wire tx_cdc_cdc_fifo_in_payload_dat_r;
wire [7:0] tx_cdc_cdc_fifo_in_payload_dq;
wire tx_cdc_cdc_fifo_in_payload_dq_oe;
wire tx_cdc_cdc_fifo_in_payload_rwds;
wire tx_cdc_cdc_fifo_in_payload_rwds_oe;
wire tx_cdc_cdc_fifo_in_first;
wire tx_cdc_cdc_fifo_in_last;
wire tx_cdc_cdc_fifo_out_payload_cmd;
wire tx_cdc_cdc_fifo_out_payload_dat_w;
wire tx_cdc_cdc_fifo_out_payload_dat_r;
wire [7:0] tx_cdc_cdc_fifo_out_payload_dq;
wire tx_cdc_cdc_fifo_out_payload_dq_oe;
wire tx_cdc_cdc_fifo_out_payload_rwds;
wire tx_cdc_cdc_fifo_out_payload_rwds_oe;
wire tx_cdc_cdc_fifo_out_first;
wire tx_cdc_cdc_fifo_out_last;
wire rx_cdc_sink_sink_valid;
wire rx_cdc_sink_sink_ready;
wire rx_cdc_sink_sink_first;
wire rx_cdc_sink_sink_last;
wire [7:0] rx_cdc_sink_sink_payload_dq;
wire rx_cdc_source_source_valid;
wire rx_cdc_source_source_ready;
wire rx_cdc_source_source_first;
wire rx_cdc_source_source_last;
wire [7:0] rx_cdc_source_source_payload_dq;
wire rx_cdc_cdc_sink_valid;
wire rx_cdc_cdc_sink_ready;
wire rx_cdc_cdc_sink_first;
wire rx_cdc_cdc_sink_last;
wire [7:0] rx_cdc_cdc_sink_payload_dq;
wire rx_cdc_cdc_source_valid;
wire rx_cdc_cdc_source_ready;
wire rx_cdc_cdc_source_first;
wire rx_cdc_cdc_source_last;
wire [7:0] rx_cdc_cdc_source_payload_dq;
wire rx_cdc_cdc_asyncfifo_we;
wire rx_cdc_cdc_asyncfifo_writable;
wire rx_cdc_cdc_asyncfifo_re;
wire rx_cdc_cdc_asyncfifo_readable;
wire [9:0] rx_cdc_cdc_asyncfifo_din;
wire [9:0] rx_cdc_cdc_asyncfifo_dout;
wire rx_cdc_cdc_graycounter0_ce;
(* no_retiming = "true" *) reg [2:0] rx_cdc_cdc_graycounter0_q = 3'd0;
wire [2:0] rx_cdc_cdc_graycounter0_q_next;
reg [2:0] rx_cdc_cdc_graycounter0_q_binary = 3'd0;
reg [2:0] rx_cdc_cdc_graycounter0_q_next_binary;
wire rx_cdc_cdc_graycounter1_ce;
(* no_retiming = "true" *) reg [2:0] rx_cdc_cdc_graycounter1_q = 3'd0;
wire [2:0] rx_cdc_cdc_graycounter1_q_next;
reg [2:0] rx_cdc_cdc_graycounter1_q_binary = 3'd0;
reg [2:0] rx_cdc_cdc_graycounter1_q_next_binary;
wire [2:0] rx_cdc_cdc_produce_rdomain;
wire [2:0] rx_cdc_cdc_consume_wdomain;
wire [1:0] rx_cdc_cdc_wrport_adr;
wire [9:0] rx_cdc_cdc_wrport_dat_r;
wire rx_cdc_cdc_wrport_we;
wire [9:0] rx_cdc_cdc_wrport_dat_w;
wire [1:0] rx_cdc_cdc_rdport_adr;
wire [9:0] rx_cdc_cdc_rdport_dat_r;
wire [7:0] rx_cdc_cdc_fifo_in_payload_dq;
wire rx_cdc_cdc_fifo_in_first;
wire rx_cdc_cdc_fifo_in_last;
wire [7:0] rx_cdc_cdc_fifo_out_payload_dq;
wire rx_cdc_cdc_fifo_out_first;
wire rx_cdc_cdc_fifo_out_last;
wire core_req_valid;
reg core_req_ready;
wire core_req_write;
wire [31:0] core_req_addr;
wire [31:0] core_req_wdata;
wire [3:0] core_req_sel;
wire core_req_burst;
reg core_rsp_valid;
wire core_rsp_ready;
reg [31:0] core_rsp_rdata;
reg [2:0] core_reg_adr;
reg [15:0] core_reg_dat_w;
reg [15:0] core_reg_dat_r;
reg core_reg_stb;
reg core_reg_ack;
reg core_reg_we;
reg core_source_valid;
wire core_source_ready;
reg core_source_first;
reg core_source_last;
reg core_source_payload_cmd;
reg core_source_payload_dat_w;
reg core_source_payload_dat_r;
reg [7:0] core_source_payload_dq;
reg core_source_payload_dq_oe;
reg core_source_payload_rwds;
reg core_source_payload_rwds_oe;
wire core_sink_valid;
reg core_sink_ready;
wire core_sink_first;
wire core_sink_last;
wire [7:0] core_sink_payload_dq;
reg core_pending_read = 1'd0;
reg core_pending_write = 1'd0;
wire core_read_accept;
wire core_write_accept;
reg core_rst;
wire [7:0] core_latency;
reg [47:0] core_cmd;
reg [7:0] core_cycles = 8'd0;
reg core_latency_x2 = 1'd0;
reg core_bus_latch;
reg [2:0] core_bus_cti1 = 3'd0;
reg core_bus_we1 = 1'd0;
reg [3:0] core_bus_sel1 = 4'd0;
reg [31:0] core_bus_adr1 = 32'd0;
reg [31:0] core_bus_dat_w1 = 32'd0;
wire core_burst_w;
wire core_burst_r;
reg core_burst_r_first = 1'd0;
wire core_burst_allowed;
reg core_cmd_tx_conv_converter_sink_valid;
wire core_cmd_tx_conv_converter_sink_ready;
reg core_cmd_tx_conv_converter_sink_first = 1'd0;
reg core_cmd_tx_conv_converter_sink_last = 1'd0;
reg [47:0] core_cmd_tx_conv_converter_sink_payload_data;
wire core_cmd_tx_conv_converter_source_valid;
wire core_cmd_tx_conv_converter_source_ready;
wire core_cmd_tx_conv_converter_source_first;
wire core_cmd_tx_conv_converter_source_last;
reg [7:0] core_cmd_tx_conv_converter_source_payload_data;
wire core_cmd_tx_conv_converter_source_payload_valid_token_count;
reg [2:0] core_cmd_tx_conv_converter_mux = 3'd0;
wire core_cmd_tx_conv_converter_first;
wire core_cmd_tx_conv_converter_last;
wire core_cmd_tx_conv_source_source_valid;
reg core_cmd_tx_conv_source_source_ready;
wire core_cmd_tx_conv_source_source_first;
wire core_cmd_tx_conv_source_source_last;
wire [7:0] core_cmd_tx_conv_source_source_payload_data;
reg core_reg_tx_conv_sink_sink_valid;
wire core_reg_tx_conv_sink_sink_ready;
reg core_reg_tx_conv_sink_sink_first = 1'd0;
reg core_reg_tx_conv_sink_sink_last = 1'd0;
reg [15:0] core_reg_tx_conv_sink_sink_payload_dq;
reg [1:0] core_reg_tx_conv_sink_sink_payload_rwds = 2'd0;
wire core_reg_tx_conv_source_source_valid;
reg core_reg_tx_conv_source_source_ready;
wire core_reg_tx_conv_source_source_first;
wire core_reg_tx_conv_source_source_last;
wire [7:0] core_reg_tx_conv_source_source_payload_dq;
wire core_reg_tx_conv_source_source_payload_rwds;
wire core_reg_tx_conv_converter_sink_valid;
wire core_reg_tx_conv_converter_sink_ready;
wire core_reg_tx_conv_converter_sink_first;
wire core_reg_tx_conv_converter_sink_last;
reg [17:0] core_reg_tx_conv_converter_sink_payload_data;
wire core_reg_tx_conv_converter_source_valid;
wire core_reg_tx_conv_converter_source_ready;
wire core_reg_tx_conv_converter_source_first;
wire core_reg_tx_conv_converter_source_last;
reg [8:0] core_reg_tx_conv_converter_source_payload_data;
wire core_reg_tx_conv_converter_source_payload_valid_token_count;
reg core_reg_tx_conv_converter_mux = 1'd0;
wire core_reg_tx_conv_converter_first;
wire core_reg_tx_conv_converter_last;
reg core_reg_rx_conv_sink_sink_valid;
wire core_reg_rx_conv_sink_sink_ready;
reg core_reg_rx_conv_sink_sink_first;
reg core_reg_rx_conv_sink_sink_last;
reg [7:0] core_reg_rx_conv_sink_sink_payload_dq;
wire core_reg_rx_conv_source_source_valid;
wire core_reg_rx_conv_source_source_ready;
wire core_reg_rx_conv_source_source_first;
wire core_reg_rx_conv_source_source_last;
reg [15:0] core_reg_rx_conv_source_source_payload_dq;
wire core_reg_rx_conv_converter_sink_valid;
wire core_reg_rx_conv_converter_sink_ready;
wire core_reg_rx_conv_converter_sink_first;
wire core_reg_rx_conv_converter_sink_last;
wire [7:0] core_reg_rx_conv_converter_sink_payload_data;
wire core_reg_rx_conv_converter_source_valid;
wire core_reg_rx_conv_converter_source_ready;
reg core_reg_rx_conv_converter_source_first = 1'd0;
reg core_reg_rx_conv_converter_source_last = 1'd0;
reg [15:0] core_reg_rx_conv_converter_source_payload_data = 16'd0;
reg [1:0] core_reg_rx_conv_converter_source_payload_valid_token_count = 2'd0;
reg core_reg_rx_conv_converter_demux = 1'd0;
wire core_reg_rx_conv_converter_load_part;
reg core_reg_rx_conv_converter_strobe_all = 1'd0;
reg core_dat_tx_conv_sink_sink_valid;
wire core_dat_tx_conv_sink_sink_ready;
reg core_dat_tx_conv_sink_sink_first = 1'd0;
reg core_dat_tx_conv_sink_sink_last = 1'd0;
reg [31:0] core_dat_tx_conv_sink_sink_payload_dq;
reg [3:0] core_dat_tx_conv_sink_sink_payload_rwds;
wire core_dat_tx_conv_source_source_valid;
reg core_dat_tx_conv_source_source_ready;
wire core_dat_tx_conv_source_source_first;
wire core_dat_tx_conv_source_source_last;
wire [7:0] core_dat_tx_conv_source_source_payload_dq;
wire core_dat_tx_conv_source_source_payload_rwds;
wire core_dat_tx_conv_converter_sink_valid;
wire core_dat_tx_conv_converter_sink_ready;
wire core_dat_tx_conv_converter_sink_first;
wire core_dat_tx_conv_converter_sink_last;
reg [35:0] core_dat_tx_conv_converter_sink_payload_data;
wire core_dat_tx_conv_converter_source_valid;
wire core_dat_tx_conv_converter_source_ready;
wire core_dat_tx_conv_converter_source_first;
wire core_dat_tx_conv_converter_source_last;
reg [8:0] core_dat_tx_conv_converter_source_payload_data;
wire core_dat_tx_conv_converter_source_payload_valid_token_count;
reg [1:0] core_dat_tx_conv_converter_mux = 2'd0;
wire core_dat_tx_conv_converter_first;
wire core_dat_tx_conv_converter_last;
reg core_dat_rx_conv_sink_sink_valid;
wire core_dat_rx_conv_sink_sink_ready;
reg core_dat_rx_conv_sink_sink_first;
reg core_dat_rx_conv_sink_sink_last;
reg [7:0] core_dat_rx_conv_sink_sink_payload_dq;
wire core_dat_rx_conv_source_source_valid;
wire core_dat_rx_conv_source_source_ready;
wire core_dat_rx_conv_source_source_first;
wire core_dat_rx_conv_source_source_last;
reg [31:0] core_dat_rx_conv_source_source_payload_dq;
wire core_dat_rx_conv_converter_sink_valid;
wire core_dat_rx_conv_converter_sink_ready;
wire core_dat_rx_conv_converter_sink_first;
wire core_dat_rx_conv_converter_sink_last;
wire [7:0] core_dat_rx_conv_converter_sink_payload_data;
wire core_dat_rx_conv_converter_source_valid;
wire core_dat_rx_conv_converter_source_ready;
reg core_dat_rx_conv_converter_source_first = 1'd0;
reg core_dat_rx_conv_converter_source_last = 1'd0;
reg [31:0] core_dat_rx_conv_converter_source_payload_data = 32'd0;
reg [2:0] core_dat_rx_conv_converter_source_payload_valid_token_count = 3'd0;
reg [1:0] core_dat_rx_conv_converter_demux = 2'd0;
wire core_dat_rx_conv_converter_load_part;
reg core_dat_rx_conv_converter_strobe_all = 1'd0;
reg [3:0] core_state = 4'd0;
reg [3:0] core_next_state;
reg core_latency_x2___main___next_value0;
reg core_latency_x2___main___next_value_ce0;
reg [7:0] core_cycles___main___next_value1;
reg core_cycles___main___next_value_ce1;
reg core_burst_r_first___main___next_value2;
reg core_burst_r_first___main___next_value_ce2;
reg hyperram_rst = 1'd0;
reg [7:0] hyperram_latency = 8'd7;
reg hyperram_write = 1'd0;
reg hyperram_read = 1'd0;
reg [1:0] hyperram_addr = 2'd0;
reg hyperram_done;
reg [15:0] hyperram_storage = 16'd0;
reg [15:0] hyperram_status = 16'd0;
reg [1:0] clockdomainsrenamer_state = 2'd0;
reg [1:0] clockdomainsrenamer_next_state;
reg [1:0] fsm_state = 2'd0;
reg [1:0] fsm_next_state;
reg [15:0] hyperram_status_convert_next_value;
reg hyperram_status_convert_next_value_ce;
(* no_retiming = "true" *) reg multiregimpl0 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl1 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl20 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl21 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl22 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl30 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl31 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl32 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl40 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl41 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl42 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl5 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl60 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl61 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl62 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl7 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl80 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl81 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl82 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl9 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl100 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl101 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl102 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl11 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl120 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl121 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl122 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl13 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl140 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl141 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl142 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl15 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl160 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl161 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl162 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl17 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl180 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl181 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl182 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl19 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl200 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl201 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl202 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl210 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl211 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl212 = 1'd0;
(* no_retiming = "true" *) reg multiregimpl22_1 = 1'd0;
(* no_retiming = "true" *) reg [2:0] multiregimpl230 = 3'd0;
(* no_retiming = "true" *) reg [2:0] multiregimpl231 = 3'd0;
(* no_retiming = "true" *) reg [2:0] multiregimpl240 = 3'd0;
(* no_retiming = "true" *) reg [2:0] multiregimpl241 = 3'd0;
(* no_retiming = "true" *) reg [2:0] multiregimpl250 = 3'd0;
(* no_retiming = "true" *) reg [2:0] multiregimpl251 = 3'd0;
(* no_retiming = "true" *) reg [2:0] multiregimpl260 = 3'd0;
(* no_retiming = "true" *) reg [2:0] multiregimpl261 = 3'd0;

// synthesis translate_off
reg dummy_s;
initial dummy_s <= 1'd0;
// synthesis translate_on


// synthesis translate_off
reg dummy_d;
// synthesis translate_on
always @(*) begin
	core_rst <= 1'd0;
	core_rst <= hr_reset_req;
	core_rst <= hyperram_rst;
// synthesis translate_off
	dummy_d <= dummy_s;
// synthesis translate_on
end
assign core_latency = hyperram_latency;
assign hyperramsdrphy_rise = (hyperramsdrphy_phase == 2'd3);
assign hyperramsdrphy_fall = (hyperramsdrphy_phase == 1'd1);

// synthesis translate_off
reg dummy_d_1;
// synthesis translate_on
always @(*) begin
	hyperram_clk <= 1'd0;
	case (hyperramsdrphy_phase)
		1'd0: begin
			hyperram_clk <= 1'd0;
		end
		1'd1: begin
			hyperram_clk <= 1'd1;
		end
		2'd2: begin
			hyperram_clk <= 1'd1;
		end
		2'd3: begin
			hyperram_clk <= 1'd0;
		end
	endcase
// synthesis translate_off
	dummy_d_1 <= dummy_s;
// synthesis translate_on
end

// synthesis translate_off
reg dummy_d_2;
// synthesis translate_on
always @(*) begin
	hyperramsdrphy_sink_ready <= 1'd0;
	hyperramsdrphy_source_valid <= 1'd0;
	hyperramsdrphy_source_last <= 1'd0;
	hyperramsdrphy_source_payload_dq <= 8'd0;
	hyperramsdrphy_ios_clk <= 1'd0;
	hyperramsdrphy_ios_cs_n <= 1'd0;
	hyperramsdrphy_ios_dq_o <= 8'd0;
	hyperramsdrphy_ios_dq_oe <= 1'd0;
	hyperramsdrphy_ios_rwds_o <= 1'd0;
	hyperramsdrphy_ios_rwds_oe <= 1'd0;
	clockdomainsrenamer_next_state <= 2'd0;
	if ((hyperramsdrphy_sink_valid & hyperramsdrphy_sink_payload_dat_r)) begin
		if ((hyperramsdrphy_ios_rwds_i ^ hyperramsdrphy_rwds_i_d)) begin
			hyperramsdrphy_source_valid <= 1'd1;
			hyperramsdrphy_source_payload_dq <= hyperramsdrphy_ios_dq_i;
		end
	end
	clockdomainsrenamer_next_state <= clockdomainsrenamer_state;
	case (clockdomainsrenamer_state)
		1'd1: begin
			if (hyperramsdrphy_sink_valid) begin
				hyperramsdrphy_ios_clk <= 1'd1;
				hyperramsdrphy_ios_dq_o <= hyperramsdrphy_sink_payload_dq;
				hyperramsdrphy_ios_dq_oe <= hyperramsdrphy_sink_payload_dq_oe;
				hyperramsdrphy_ios_rwds_o <= hyperramsdrphy_sink_payload_rwds;
				hyperramsdrphy_ios_rwds_oe <= hyperramsdrphy_sink_payload_rwds_oe;
				if ((hyperramsdrphy_rise | hyperramsdrphy_fall)) begin
					hyperramsdrphy_sink_ready <= 1'd1;
				end
			end else begin
				clockdomainsrenamer_next_state <= 2'd2;
			end
		end
		2'd2: begin
			hyperramsdrphy_source_valid <= 1'd1;
			hyperramsdrphy_source_last <= 1'd1;
			if (hyperramsdrphy_source_ready) begin
				clockdomainsrenamer_next_state <= 1'd0;
			end
		end
		default: begin
			hyperramsdrphy_ios_cs_n <= 1'd1;
			if ((hyperramsdrphy_sink_valid & hyperramsdrphy_rise)) begin
				clockdomainsrenamer_next_state <= 1'd1;
			end
		end
	endcase
// synthesis translate_off
	dummy_d_2 <= dummy_s;
// synthesis translate_on
end
assign syncfifo0_syncfifo0_din = {syncfifo0_fifo_in_last, syncfifo0_fifo_in_first, syncfifo0_fifo_in_payload_rwds_oe, syncfifo0_fifo_in_payload_rwds, syncfifo0_fifo_in_payload_dq_oe, syncfifo0_fifo_in_payload_dq, syncfifo0_fifo_in_payload_dat_r, syncfifo0_fifo_in_payload_dat_w, syncfifo0_fifo_in_payload_cmd};
assign {syncfifo0_fifo_out_last, syncfifo0_fifo_out_first, syncfifo0_fifo_out_payload_rwds_oe, syncfifo0_fifo_out_payload_rwds, syncfifo0_fifo_out_payload_dq_oe, syncfifo0_fifo_out_payload_dq, syncfifo0_fifo_out_payload_dat_r, syncfifo0_fifo_out_payload_dat_w, syncfifo0_fifo_out_payload_cmd} = syncfifo0_syncfifo0_dout;
assign syncfifo0_sink_ready = syncfifo0_syncfifo0_writable;
assign syncfifo0_syncfifo0_we = syncfifo0_sink_valid;
assign syncfifo0_fifo_in_first = syncfifo0_sink_first;
assign syncfifo0_fifo_in_last = syncfifo0_sink_last;
assign syncfifo0_fifo_in_payload_cmd = syncfifo0_sink_payload_cmd;
assign syncfifo0_fifo_in_payload_dat_w = syncfifo0_sink_payload_dat_w;
assign syncfifo0_fifo_in_payload_dat_r = syncfifo0_sink_payload_dat_r;
assign syncfifo0_fifo_in_payload_dq = syncfifo0_sink_payload_dq;
assign syncfifo0_fifo_in_payload_dq_oe = syncfifo0_sink_payload_dq_oe;
assign syncfifo0_fifo_in_payload_rwds = syncfifo0_sink_payload_rwds;
assign syncfifo0_fifo_in_payload_rwds_oe = syncfifo0_sink_payload_rwds_oe;
assign syncfifo0_source_valid = syncfifo0_syncfifo0_readable;
assign syncfifo0_source_first = syncfifo0_fifo_out_first;
assign syncfifo0_source_last = syncfifo0_fifo_out_last;
assign syncfifo0_source_payload_cmd = syncfifo0_fifo_out_payload_cmd;
assign syncfifo0_source_payload_dat_w = syncfifo0_fifo_out_payload_dat_w;
assign syncfifo0_source_payload_dat_r = syncfifo0_fifo_out_payload_dat_r;
assign syncfifo0_source_payload_dq = syncfifo0_fifo_out_payload_dq;
assign syncfifo0_source_payload_dq_oe = syncfifo0_fifo_out_payload_dq_oe;
assign syncfifo0_source_payload_rwds = syncfifo0_fifo_out_payload_rwds;
assign syncfifo0_source_payload_rwds_oe = syncfifo0_fifo_out_payload_rwds_oe;
assign syncfifo0_syncfifo0_re = syncfifo0_source_ready;

// synthesis translate_off
reg dummy_d_3;
// synthesis translate_on
always @(*) begin
	syncfifo0_wrport_adr <= 2'd0;
	if (syncfifo0_replace) begin
		syncfifo0_wrport_adr <= (syncfifo0_produce - 1'd1);
	end else begin
		syncfifo0_wrport_adr <= syncfifo0_produce;
	end
// synthesis translate_off
	dummy_d_3 <= dummy_s;
// synthesis translate_on
end
assign syncfifo0_wrport_dat_w = syncfifo0_syncfifo0_din;
assign syncfifo0_wrport_we = (syncfifo0_syncfifo0_we & (syncfifo0_syncfifo0_writable | syncfifo0_replace));
assign syncfifo0_do_read = (syncfifo0_syncfifo0_readable & syncfifo0_syncfifo0_re);
assign syncfifo0_rdport_adr = syncfifo0_consume;
assign syncfifo0_syncfifo0_dout = syncfifo0_rdport_dat_r;
assign syncfifo0_syncfifo0_writable = (syncfifo0_level != 3'd4);
assign syncfifo0_syncfifo0_readable = (syncfifo0_level != 1'd0);
assign syncfifo1_syncfifo1_din = {syncfifo1_fifo_in_last, syncfifo1_fifo_in_first, syncfifo1_fifo_in_payload_dq};
assign {syncfifo1_fifo_out_last, syncfifo1_fifo_out_first, syncfifo1_fifo_out_payload_dq} = syncfifo1_syncfifo1_dout;
assign syncfifo1_sink_ready = syncfifo1_syncfifo1_writable;
assign syncfifo1_syncfifo1_we = syncfifo1_sink_valid;
assign syncfifo1_fifo_in_first = syncfifo1_sink_first;
assign syncfifo1_fifo_in_last = syncfifo1_sink_last;
assign syncfifo1_fifo_in_payload_dq = syncfifo1_sink_payload_dq;
assign syncfifo1_source_valid = syncfifo1_syncfifo1_readable;
assign syncfifo1_source_first = syncfifo1_fifo_out_first;
assign syncfifo1_source_last = syncfifo1_fifo_out_last;
assign syncfifo1_source_payload_dq = syncfifo1_fifo_out_payload_dq;
assign syncfifo1_syncfifo1_re = syncfifo1_source_ready;

// synthesis translate_off
reg dummy_d_4;
// synthesis translate_on
always @(*) begin
	syncfifo1_wrport_adr <= 2'd0;
	if (syncfifo1_replace) begin
		syncfifo1_wrport_adr <= (syncfifo1_produce - 1'd1);
	end else begin
		syncfifo1_wrport_adr <= syncfifo1_produce;
	end
// synthesis translate_off
	dummy_d_4 <= dummy_s;
// synthesis translate_on
end
assign syncfifo1_wrport_dat_w = syncfifo1_syncfifo1_din;
assign syncfifo1_wrport_we = (syncfifo1_syncfifo1_we & (syncfifo1_syncfifo1_writable | syncfifo1_replace));
assign syncfifo1_do_read = (syncfifo1_syncfifo1_readable & syncfifo1_syncfifo1_re);
assign syncfifo1_rdport_adr = syncfifo1_consume;
assign syncfifo1_syncfifo1_dout = syncfifo1_rdport_dat_r;
assign syncfifo1_syncfifo1_writable = (syncfifo1_level != 3'd4);
assign syncfifo1_syncfifo1_readable = (syncfifo1_level != 1'd0);
assign tx_cdc_cdc_sink_valid = tx_cdc_sink_sink_valid;
assign tx_cdc_sink_sink_ready = tx_cdc_cdc_sink_ready;
assign tx_cdc_cdc_sink_first = tx_cdc_sink_sink_first;
assign tx_cdc_cdc_sink_last = tx_cdc_sink_sink_last;
assign tx_cdc_cdc_sink_payload_cmd = tx_cdc_sink_sink_payload_cmd;
assign tx_cdc_cdc_sink_payload_dat_w = tx_cdc_sink_sink_payload_dat_w;
assign tx_cdc_cdc_sink_payload_dat_r = tx_cdc_sink_sink_payload_dat_r;
assign tx_cdc_cdc_sink_payload_dq = tx_cdc_sink_sink_payload_dq;
assign tx_cdc_cdc_sink_payload_dq_oe = tx_cdc_sink_sink_payload_dq_oe;
assign tx_cdc_cdc_sink_payload_rwds = tx_cdc_sink_sink_payload_rwds;
assign tx_cdc_cdc_sink_payload_rwds_oe = tx_cdc_sink_sink_payload_rwds_oe;
assign tx_cdc_source_source_valid = tx_cdc_cdc_source_valid;
assign tx_cdc_cdc_source_ready = tx_cdc_source_source_ready;
assign tx_cdc_source_source_first = tx_cdc_cdc_source_first;
assign tx_cdc_source_source_last = tx_cdc_cdc_source_last;
assign tx_cdc_source_source_payload_cmd = tx_cdc_cdc_source_payload_cmd;
assign tx_cdc_source_source_payload_dat_w = tx_cdc_cdc_source_payload_dat_w;
assign tx_cdc_source_source_payload_dat_r = tx_cdc_cdc_source_payload_dat_r;
assign tx_cdc_source_source_payload_dq = tx_cdc_cdc_source_payload_dq;
assign tx_cdc_source_source_payload_dq_oe = tx_cdc_cdc_source_payload_dq_oe;
assign tx_cdc_source_source_payload_rwds = tx_cdc_cdc_source_payload_rwds;
assign tx_cdc_source_source_payload_rwds_oe = tx_cdc_cdc_source_payload_rwds_oe;
assign tx_cdc_cdc_asyncfifo_din = {tx_cdc_cdc_fifo_in_last, tx_cdc_cdc_fifo_in_first, tx_cdc_cdc_fifo_in_payload_rwds_oe, tx_cdc_cdc_fifo_in_payload_rwds, tx_cdc_cdc_fifo_in_payload_dq_oe, tx_cdc_cdc_fifo_in_payload_dq, tx_cdc_cdc_fifo_in_payload_dat_r, tx_cdc_cdc_fifo_in_payload_dat_w, tx_cdc_cdc_fifo_in_payload_cmd};
assign {tx_cdc_cdc_fifo_out_last, tx_cdc_cdc_fifo_out_first, tx_cdc_cdc_fifo_out_payload_rwds_oe, tx_cdc_cdc_fifo_out_payload_rwds, tx_cdc_cdc_fifo_out_payload_dq_oe, tx_cdc_cdc_fifo_out_payload_dq, tx_cdc_cdc_fifo_out_payload_dat_r, tx_cdc_cdc_fifo_out_payload_dat_w, tx_cdc_cdc_fifo_out_payload_cmd} = tx_cdc_cdc_asyncfifo_dout;
assign tx_cdc_cdc_sink_ready = tx_cdc_cdc_asyncfifo_writable;
assign tx_cdc_cdc_asyncfifo_we = tx_cdc_cdc_sink_valid;
assign tx_cdc_cdc_fifo_in_first = tx_cdc_cdc_sink_first;
assign tx_cdc_cdc_fifo_in_last = tx_cdc_cdc_sink_last;
assign tx_cdc_cdc_fifo_in_payload_cmd = tx_cdc_cdc_sink_payload_cmd;
assign tx_cdc_cdc_fifo_in_payload_dat_w = tx_cdc_cdc_sink_payload_dat_w;
assign tx_cdc_cdc_fifo_in_payload_dat_r = tx_cdc_cdc_sink_payload_dat_r;
assign tx_cdc_cdc_fifo_in_payload_dq = tx_cdc_cdc_sink_payload_dq;
assign tx_cdc_cdc_fifo_in_payload_dq_oe = tx_cdc_cdc_sink_payload_dq_oe;
assign tx_cdc_cdc_fifo_in_payload_rwds = tx_cdc_cdc_sink_payload_rwds;
assign tx_cdc_cdc_fifo_in_payload_rwds_oe = tx_cdc_cdc_sink_payload_rwds_oe;
assign tx_cdc_cdc_source_valid = tx_cdc_cdc_asyncfifo_readable;
assign tx_cdc_cdc_source_first = tx_cdc_cdc_fifo_out_first;
assign tx_cdc_cdc_source_last = tx_cdc_cdc_fifo_out_last;
assign tx_cdc_cdc_source_payload_cmd = tx_cdc_cdc_fifo_out_payload_cmd;
assign tx_cdc_cdc_source_payload_dat_w = tx_cdc_cdc_fifo_out_payload_dat_w;
assign tx_cdc_cdc_source_payload_dat_r = tx_cdc_cdc_fifo_out_payload_dat_r;
assign tx_cdc_cdc_source_payload_dq = tx_cdc_cdc_fifo_out_payload_dq;
assign tx_cdc_cdc_source_payload_dq_oe = tx_cdc_cdc_fifo_out_payload_dq_oe;
assign tx_cdc_cdc_source_payload_rwds = tx_cdc_cdc_fifo_out_payload_rwds;
assign tx_cdc_cdc_source_payload_rwds_oe = tx_cdc_cdc_fifo_out_payload_rwds_oe;
assign tx_cdc_cdc_asyncfifo_re = tx_cdc_cdc_source_ready;
assign tx_cdc_cdc_graycounter0_ce = (tx_cdc_cdc_asyncfifo_writable & tx_cdc_cdc_asyncfifo_we);
assign tx_cdc_cdc_graycounter1_ce = (tx_cdc_cdc_asyncfifo_readable & tx_cdc_cdc_asyncfifo_re);
assign tx_cdc_cdc_asyncfifo_writable = (((tx_cdc_cdc_graycounter0_q[2] == tx_cdc_cdc_consume_wdomain[2]) | (tx_cdc_cdc_graycounter0_q[1] == tx_cdc_cdc_consume_wdomain[1])) | (tx_cdc_cdc_graycounter0_q[0] != tx_cdc_cdc_consume_wdomain[0]));
assign tx_cdc_cdc_asyncfifo_readable = (tx_cdc_cdc_graycounter1_q != tx_cdc_cdc_produce_rdomain);
assign tx_cdc_cdc_wrport_adr = tx_cdc_cdc_graycounter0_q_binary[1:0];
assign tx_cdc_cdc_wrport_dat_w = tx_cdc_cdc_asyncfifo_din;
assign tx_cdc_cdc_wrport_we = tx_cdc_cdc_graycounter0_ce;
assign tx_cdc_cdc_rdport_adr = tx_cdc_cdc_graycounter1_q_next_binary[1:0];
assign tx_cdc_cdc_asyncfifo_dout = tx_cdc_cdc_rdport_dat_r;

// synthesis translate_off
reg dummy_d_5;
// synthesis translate_on
always @(*) begin
	tx_cdc_cdc_graycounter0_q_next_binary <= 3'd0;
	if (tx_cdc_cdc_graycounter0_ce) begin
		tx_cdc_cdc_graycounter0_q_next_binary <= (tx_cdc_cdc_graycounter0_q_binary + 1'd1);
	end else begin
		tx_cdc_cdc_graycounter0_q_next_binary <= tx_cdc_cdc_graycounter0_q_binary;
	end
// synthesis translate_off
	dummy_d_5 <= dummy_s;
// synthesis translate_on
end
assign tx_cdc_cdc_graycounter0_q_next = (tx_cdc_cdc_graycounter0_q_next_binary ^ tx_cdc_cdc_graycounter0_q_next_binary[2:1]);

// synthesis translate_off
reg dummy_d_6;
// synthesis translate_on
always @(*) begin
	tx_cdc_cdc_graycounter1_q_next_binary <= 3'd0;
	if (tx_cdc_cdc_graycounter1_ce) begin
		tx_cdc_cdc_graycounter1_q_next_binary <= (tx_cdc_cdc_graycounter1_q_binary + 1'd1);
	end else begin
		tx_cdc_cdc_graycounter1_q_next_binary <= tx_cdc_cdc_graycounter1_q_binary;
	end
// synthesis translate_off
	dummy_d_6 <= dummy_s;
// synthesis translate_on
end
assign tx_cdc_cdc_graycounter1_q_next = (tx_cdc_cdc_graycounter1_q_next_binary ^ tx_cdc_cdc_graycounter1_q_next_binary[2:1]);
assign rx_cdc_cdc_sink_valid = rx_cdc_sink_sink_valid;
assign rx_cdc_sink_sink_ready = rx_cdc_cdc_sink_ready;
assign rx_cdc_cdc_sink_first = rx_cdc_sink_sink_first;
assign rx_cdc_cdc_sink_last = rx_cdc_sink_sink_last;
assign rx_cdc_cdc_sink_payload_dq = rx_cdc_sink_sink_payload_dq;
assign rx_cdc_source_source_valid = rx_cdc_cdc_source_valid;
assign rx_cdc_cdc_source_ready = rx_cdc_source_source_ready;
assign rx_cdc_source_source_first = rx_cdc_cdc_source_first;
assign rx_cdc_source_source_last = rx_cdc_cdc_source_last;
assign rx_cdc_source_source_payload_dq = rx_cdc_cdc_source_payload_dq;
assign rx_cdc_cdc_asyncfifo_din = {rx_cdc_cdc_fifo_in_last, rx_cdc_cdc_fifo_in_first, rx_cdc_cdc_fifo_in_payload_dq};
assign {rx_cdc_cdc_fifo_out_last, rx_cdc_cdc_fifo_out_first, rx_cdc_cdc_fifo_out_payload_dq} = rx_cdc_cdc_asyncfifo_dout;
assign rx_cdc_cdc_sink_ready = rx_cdc_cdc_asyncfifo_writable;
assign rx_cdc_cdc_asyncfifo_we = rx_cdc_cdc_sink_valid;
assign rx_cdc_cdc_fifo_in_first = rx_cdc_cdc_sink_first;
assign rx_cdc_cdc_fifo_in_last = rx_cdc_cdc_sink_last;
assign rx_cdc_cdc_fifo_in_payload_dq = rx_cdc_cdc_sink_payload_dq;
assign rx_cdc_cdc_source_valid = rx_cdc_cdc_asyncfifo_readable;
assign rx_cdc_cdc_source_first = rx_cdc_cdc_fifo_out_first;
assign rx_cdc_cdc_source_last = rx_cdc_cdc_fifo_out_last;
assign rx_cdc_cdc_source_payload_dq = rx_cdc_cdc_fifo_out_payload_dq;
assign rx_cdc_cdc_asyncfifo_re = rx_cdc_cdc_source_ready;
assign rx_cdc_cdc_graycounter0_ce = (rx_cdc_cdc_asyncfifo_writable & rx_cdc_cdc_asyncfifo_we);
assign rx_cdc_cdc_graycounter1_ce = (rx_cdc_cdc_asyncfifo_readable & rx_cdc_cdc_asyncfifo_re);
assign rx_cdc_cdc_asyncfifo_writable = (((rx_cdc_cdc_graycounter0_q[2] == rx_cdc_cdc_consume_wdomain[2]) | (rx_cdc_cdc_graycounter0_q[1] == rx_cdc_cdc_consume_wdomain[1])) | (rx_cdc_cdc_graycounter0_q[0] != rx_cdc_cdc_consume_wdomain[0]));
assign rx_cdc_cdc_asyncfifo_readable = (rx_cdc_cdc_graycounter1_q != rx_cdc_cdc_produce_rdomain);
assign rx_cdc_cdc_wrport_adr = rx_cdc_cdc_graycounter0_q_binary[1:0];
assign rx_cdc_cdc_wrport_dat_w = rx_cdc_cdc_asyncfifo_din;
assign rx_cdc_cdc_wrport_we = rx_cdc_cdc_graycounter0_ce;
assign rx_cdc_cdc_rdport_adr = rx_cdc_cdc_graycounter1_q_next_binary[1:0];
assign rx_cdc_cdc_asyncfifo_dout = rx_cdc_cdc_rdport_dat_r;

// synthesis translate_off
reg dummy_d_7;
// synthesis translate_on
always @(*) begin
	rx_cdc_cdc_graycounter0_q_next_binary <= 3'd0;
	if (rx_cdc_cdc_graycounter0_ce) begin
		rx_cdc_cdc_graycounter0_q_next_binary <= (rx_cdc_cdc_graycounter0_q_binary + 1'd1);
	end else begin
		rx_cdc_cdc_graycounter0_q_next_binary <= rx_cdc_cdc_graycounter0_q_binary;
	end
// synthesis translate_off
	dummy_d_7 <= dummy_s;
// synthesis translate_on
end
assign rx_cdc_cdc_graycounter0_q_next = (rx_cdc_cdc_graycounter0_q_next_binary ^ rx_cdc_cdc_graycounter0_q_next_binary[2:1]);

// synthesis translate_off
reg dummy_d_8;
// synthesis translate_on
always @(*) begin
	rx_cdc_cdc_graycounter1_q_next_binary <= 3'd0;
	if (rx_cdc_cdc_graycounter1_ce) begin
		rx_cdc_cdc_graycounter1_q_next_binary <= (rx_cdc_cdc_graycounter1_q_binary + 1'd1);
	end else begin
		rx_cdc_cdc_graycounter1_q_next_binary <= rx_cdc_cdc_graycounter1_q_binary;
	end
// synthesis translate_off
	dummy_d_8 <= dummy_s;
// synthesis translate_on
end
assign rx_cdc_cdc_graycounter1_q_next = (rx_cdc_cdc_graycounter1_q_next_binary ^ rx_cdc_cdc_graycounter1_q_next_binary[2:1]);
assign hyperramsdrphy_ios_rst_n = (~core_rst);

// synthesis translate_off
reg dummy_d_9;
// synthesis translate_on
always @(*) begin
	core_sink_ready <= 1'd0;
	core_reg_rx_conv_sink_sink_valid <= 1'd0;
	core_reg_rx_conv_sink_sink_first <= 1'd0;
	core_reg_rx_conv_sink_sink_last <= 1'd0;
	core_reg_rx_conv_sink_sink_payload_dq <= 8'd0;
	core_dat_rx_conv_sink_sink_valid <= 1'd0;
	core_dat_rx_conv_sink_sink_first <= 1'd0;
	core_dat_rx_conv_sink_sink_last <= 1'd0;
	core_dat_rx_conv_sink_sink_payload_dq <= 8'd0;
	if ((core_reg_stb & (~core_reg_we))) begin
		core_reg_rx_conv_sink_sink_valid <= core_sink_valid;
		core_sink_ready <= core_reg_rx_conv_sink_sink_ready;
		core_reg_rx_conv_sink_sink_first <= core_sink_first;
		core_reg_rx_conv_sink_sink_last <= core_sink_last;
		core_reg_rx_conv_sink_sink_payload_dq <= core_sink_payload_dq;
	end else begin
		core_dat_rx_conv_sink_sink_valid <= core_sink_valid;
		core_sink_ready <= core_dat_rx_conv_sink_sink_ready;
		core_dat_rx_conv_sink_sink_first <= core_sink_first;
		core_dat_rx_conv_sink_sink_last <= core_sink_last;
		core_dat_rx_conv_sink_sink_payload_dq <= core_sink_payload_dq;
	end
// synthesis translate_off
	dummy_d_9 <= dummy_s;
// synthesis translate_on
end
assign core_reg_rx_conv_source_source_ready = 1'd1;
assign core_dat_rx_conv_source_source_ready = 1'd1;

// synthesis translate_off
reg dummy_d_10;
// synthesis translate_on
always @(*) begin
	core_cmd <= 48'd0;
	if (core_reg_stb) begin
		core_cmd[47] <= (~core_reg_we);
		core_cmd[46] <= 1'd1;
		core_cmd[45] <= 1'd1;
		case (core_reg_adr)
			1'd0: begin
				core_cmd[39:0] <= 1'd0;
			end
			1'd1: begin
				core_cmd[39:0] <= 1'd1;
			end
			2'd2: begin
				core_cmd[39:0] <= 25'd16777216;
			end
			2'd3: begin
				core_cmd[39:0] <= 25'd16777217;
			end
		endcase
	end else begin
		core_cmd[47] <= (~core_bus_we1);
		core_cmd[46] <= 1'd0;
		core_cmd[45] <= 1'd1;
		core_cmd[44:16] <= core_bus_adr1[31:2];
		core_cmd[2:1] <= core_bus_adr1;
	end
// synthesis translate_off
	dummy_d_10 <= dummy_s;
// synthesis translate_on
end
assign core_burst_allowed = 1'd1;
assign core_burst_w = ((((core_burst_allowed & ((core_bus_cti1 == 2'd2) | core_bus_we1)) & core_req_valid) & (core_req_write == core_bus_we1)) & (core_req_addr == (core_bus_adr1 + 1'd1)));
assign core_burst_r = (((((core_burst_allowed & ((core_bus_cti1 == 2'd2) | (~core_bus_we1))) & core_req_valid) & (~core_req_write)) & (~core_bus_we1)) & (core_req_addr == (core_bus_adr1 + 1'd1)));
assign core_read_accept = ((core_req_valid & core_req_ready) & (~bus_we));
assign core_write_accept = ((core_req_valid & core_req_ready) & bus_we);
assign core_req_valid = (((bus_cyc & bus_stb) & (~core_pending_read)) & (~core_pending_write));
assign core_req_write = bus_we;
assign core_req_addr = bus_adr;
assign core_req_wdata = bus_dat_w;
assign core_req_sel = bus_sel;
assign core_req_burst = (bus_cti == 2'd2);
assign core_rsp_ready = 1'd1;

// synthesis translate_off
reg dummy_d_11;
// synthesis translate_on
always @(*) begin
	bus_dat_r <= 32'd0;
	bus_ack <= 1'd0;
	if ((core_pending_read | core_read_accept)) begin
		bus_ack <= core_rsp_valid;
		bus_dat_r <= core_rsp_rdata;
	end else begin
		if ((core_pending_write | core_write_accept)) begin
			bus_ack <= core_rsp_valid;
		end else begin
			bus_ack <= 1'd0;
		end
	end
// synthesis translate_off
	dummy_d_11 <= dummy_s;
// synthesis translate_on
end
assign core_cmd_tx_conv_source_source_valid = core_cmd_tx_conv_converter_source_valid;
assign core_cmd_tx_conv_converter_source_ready = core_cmd_tx_conv_source_source_ready;
assign core_cmd_tx_conv_source_source_first = core_cmd_tx_conv_converter_source_first;
assign core_cmd_tx_conv_source_source_last = core_cmd_tx_conv_converter_source_last;
assign core_cmd_tx_conv_source_source_payload_data = core_cmd_tx_conv_converter_source_payload_data;
assign core_cmd_tx_conv_converter_first = (core_cmd_tx_conv_converter_mux == 1'd0);
assign core_cmd_tx_conv_converter_last = (core_cmd_tx_conv_converter_mux == 3'd5);
assign core_cmd_tx_conv_converter_source_valid = core_cmd_tx_conv_converter_sink_valid;
assign core_cmd_tx_conv_converter_source_first = (core_cmd_tx_conv_converter_sink_first & core_cmd_tx_conv_converter_first);
assign core_cmd_tx_conv_converter_source_last = (core_cmd_tx_conv_converter_sink_last & core_cmd_tx_conv_converter_last);
assign core_cmd_tx_conv_converter_sink_ready = (core_cmd_tx_conv_converter_last & core_cmd_tx_conv_converter_source_ready);

// synthesis translate_off
reg dummy_d_12;
// synthesis translate_on
always @(*) begin
	core_cmd_tx_conv_converter_source_payload_data <= 8'd0;
	case (core_cmd_tx_conv_converter_mux)
		1'd0: begin
			core_cmd_tx_conv_converter_source_payload_data <= core_cmd_tx_conv_converter_sink_payload_data[47:40];
		end
		1'd1: begin
			core_cmd_tx_conv_converter_source_payload_data <= core_cmd_tx_conv_converter_sink_payload_data[39:32];
		end
		2'd2: begin
			core_cmd_tx_conv_converter_source_payload_data <= core_cmd_tx_conv_converter_sink_payload_data[31:24];
		end
		2'd3: begin
			core_cmd_tx_conv_converter_source_payload_data <= core_cmd_tx_conv_converter_sink_payload_data[23:16];
		end
		3'd4: begin
			core_cmd_tx_conv_converter_source_payload_data <= core_cmd_tx_conv_converter_sink_payload_data[15:8];
		end
		default: begin
			core_cmd_tx_conv_converter_source_payload_data <= core_cmd_tx_conv_converter_sink_payload_data[7:0];
		end
	endcase
// synthesis translate_off
	dummy_d_12 <= dummy_s;
// synthesis translate_on
end
assign core_cmd_tx_conv_converter_source_payload_valid_token_count = core_cmd_tx_conv_converter_last;
assign core_reg_tx_conv_converter_sink_valid = core_reg_tx_conv_sink_sink_valid;
assign core_reg_tx_conv_converter_sink_first = core_reg_tx_conv_sink_sink_first;
assign core_reg_tx_conv_converter_sink_last = core_reg_tx_conv_sink_sink_last;
assign core_reg_tx_conv_sink_sink_ready = core_reg_tx_conv_converter_sink_ready;

// synthesis translate_off
reg dummy_d_13;
// synthesis translate_on
always @(*) begin
	core_reg_tx_conv_converter_sink_payload_data <= 18'd0;
	core_reg_tx_conv_converter_sink_payload_data[7:0] <= core_reg_tx_conv_sink_sink_payload_dq[7:0];
	core_reg_tx_conv_converter_sink_payload_data[8] <= core_reg_tx_conv_sink_sink_payload_rwds[0];
	core_reg_tx_conv_converter_sink_payload_data[16:9] <= core_reg_tx_conv_sink_sink_payload_dq[15:8];
	core_reg_tx_conv_converter_sink_payload_data[17] <= core_reg_tx_conv_sink_sink_payload_rwds[1];
// synthesis translate_off
	dummy_d_13 <= dummy_s;
// synthesis translate_on
end
assign core_reg_tx_conv_source_source_valid = core_reg_tx_conv_converter_source_valid;
assign core_reg_tx_conv_source_source_first = core_reg_tx_conv_converter_source_first;
assign core_reg_tx_conv_source_source_last = core_reg_tx_conv_converter_source_last;
assign core_reg_tx_conv_converter_source_ready = core_reg_tx_conv_source_source_ready;
assign {core_reg_tx_conv_source_source_payload_rwds, core_reg_tx_conv_source_source_payload_dq} = core_reg_tx_conv_converter_source_payload_data;
assign core_reg_tx_conv_converter_first = (core_reg_tx_conv_converter_mux == 1'd0);
assign core_reg_tx_conv_converter_last = (core_reg_tx_conv_converter_mux == 1'd1);
assign core_reg_tx_conv_converter_source_valid = core_reg_tx_conv_converter_sink_valid;
assign core_reg_tx_conv_converter_source_first = (core_reg_tx_conv_converter_sink_first & core_reg_tx_conv_converter_first);
assign core_reg_tx_conv_converter_source_last = (core_reg_tx_conv_converter_sink_last & core_reg_tx_conv_converter_last);
assign core_reg_tx_conv_converter_sink_ready = (core_reg_tx_conv_converter_last & core_reg_tx_conv_converter_source_ready);

// synthesis translate_off
reg dummy_d_14;
// synthesis translate_on
always @(*) begin
	core_reg_tx_conv_converter_source_payload_data <= 9'd0;
	case (core_reg_tx_conv_converter_mux)
		1'd0: begin
			core_reg_tx_conv_converter_source_payload_data <= core_reg_tx_conv_converter_sink_payload_data[17:9];
		end
		default: begin
			core_reg_tx_conv_converter_source_payload_data <= core_reg_tx_conv_converter_sink_payload_data[8:0];
		end
	endcase
// synthesis translate_off
	dummy_d_14 <= dummy_s;
// synthesis translate_on
end
assign core_reg_tx_conv_converter_source_payload_valid_token_count = core_reg_tx_conv_converter_last;
assign core_reg_rx_conv_converter_sink_valid = core_reg_rx_conv_sink_sink_valid;
assign core_reg_rx_conv_converter_sink_first = core_reg_rx_conv_sink_sink_first;
assign core_reg_rx_conv_converter_sink_last = core_reg_rx_conv_sink_sink_last;
assign core_reg_rx_conv_sink_sink_ready = core_reg_rx_conv_converter_sink_ready;
assign core_reg_rx_conv_converter_sink_payload_data = {core_reg_rx_conv_sink_sink_payload_dq};
assign core_reg_rx_conv_source_source_valid = core_reg_rx_conv_converter_source_valid;
assign core_reg_rx_conv_source_source_first = core_reg_rx_conv_converter_source_first;
assign core_reg_rx_conv_source_source_last = core_reg_rx_conv_converter_source_last;
assign core_reg_rx_conv_converter_source_ready = core_reg_rx_conv_source_source_ready;

// synthesis translate_off
reg dummy_d_15;
// synthesis translate_on
always @(*) begin
	core_reg_rx_conv_source_source_payload_dq <= 16'd0;
	core_reg_rx_conv_source_source_payload_dq[7:0] <= core_reg_rx_conv_converter_source_payload_data[7:0];
	core_reg_rx_conv_source_source_payload_dq[15:8] <= core_reg_rx_conv_converter_source_payload_data[15:8];
// synthesis translate_off
	dummy_d_15 <= dummy_s;
// synthesis translate_on
end
assign core_reg_rx_conv_converter_sink_ready = ((~core_reg_rx_conv_converter_strobe_all) | core_reg_rx_conv_converter_source_ready);
assign core_reg_rx_conv_converter_source_valid = core_reg_rx_conv_converter_strobe_all;
assign core_reg_rx_conv_converter_load_part = (core_reg_rx_conv_converter_sink_valid & core_reg_rx_conv_converter_sink_ready);
assign core_dat_tx_conv_converter_sink_valid = core_dat_tx_conv_sink_sink_valid;
assign core_dat_tx_conv_converter_sink_first = core_dat_tx_conv_sink_sink_first;
assign core_dat_tx_conv_converter_sink_last = core_dat_tx_conv_sink_sink_last;
assign core_dat_tx_conv_sink_sink_ready = core_dat_tx_conv_converter_sink_ready;

// synthesis translate_off
reg dummy_d_16;
// synthesis translate_on
always @(*) begin
	core_dat_tx_conv_converter_sink_payload_data <= 36'd0;
	core_dat_tx_conv_converter_sink_payload_data[7:0] <= core_dat_tx_conv_sink_sink_payload_dq[7:0];
	core_dat_tx_conv_converter_sink_payload_data[8] <= core_dat_tx_conv_sink_sink_payload_rwds[0];
	core_dat_tx_conv_converter_sink_payload_data[16:9] <= core_dat_tx_conv_sink_sink_payload_dq[15:8];
	core_dat_tx_conv_converter_sink_payload_data[17] <= core_dat_tx_conv_sink_sink_payload_rwds[1];
	core_dat_tx_conv_converter_sink_payload_data[25:18] <= core_dat_tx_conv_sink_sink_payload_dq[23:16];
	core_dat_tx_conv_converter_sink_payload_data[26] <= core_dat_tx_conv_sink_sink_payload_rwds[2];
	core_dat_tx_conv_converter_sink_payload_data[34:27] <= core_dat_tx_conv_sink_sink_payload_dq[31:24];
	core_dat_tx_conv_converter_sink_payload_data[35] <= core_dat_tx_conv_sink_sink_payload_rwds[3];
// synthesis translate_off
	dummy_d_16 <= dummy_s;
// synthesis translate_on
end
assign core_dat_tx_conv_source_source_valid = core_dat_tx_conv_converter_source_valid;
assign core_dat_tx_conv_source_source_first = core_dat_tx_conv_converter_source_first;
assign core_dat_tx_conv_source_source_last = core_dat_tx_conv_converter_source_last;
assign core_dat_tx_conv_converter_source_ready = core_dat_tx_conv_source_source_ready;
assign {core_dat_tx_conv_source_source_payload_rwds, core_dat_tx_conv_source_source_payload_dq} = core_dat_tx_conv_converter_source_payload_data;
assign core_dat_tx_conv_converter_first = (core_dat_tx_conv_converter_mux == 1'd0);
assign core_dat_tx_conv_converter_last = (core_dat_tx_conv_converter_mux == 2'd3);
assign core_dat_tx_conv_converter_source_valid = core_dat_tx_conv_converter_sink_valid;
assign core_dat_tx_conv_converter_source_first = (core_dat_tx_conv_converter_sink_first & core_dat_tx_conv_converter_first);
assign core_dat_tx_conv_converter_source_last = (core_dat_tx_conv_converter_sink_last & core_dat_tx_conv_converter_last);
assign core_dat_tx_conv_converter_sink_ready = (core_dat_tx_conv_converter_last & core_dat_tx_conv_converter_source_ready);

// synthesis translate_off
reg dummy_d_17;
// synthesis translate_on
always @(*) begin
	core_dat_tx_conv_converter_source_payload_data <= 9'd0;
	case (core_dat_tx_conv_converter_mux)
		1'd0: begin
			core_dat_tx_conv_converter_source_payload_data <= core_dat_tx_conv_converter_sink_payload_data[35:27];
		end
		1'd1: begin
			core_dat_tx_conv_converter_source_payload_data <= core_dat_tx_conv_converter_sink_payload_data[26:18];
		end
		2'd2: begin
			core_dat_tx_conv_converter_source_payload_data <= core_dat_tx_conv_converter_sink_payload_data[17:9];
		end
		default: begin
			core_dat_tx_conv_converter_source_payload_data <= core_dat_tx_conv_converter_sink_payload_data[8:0];
		end
	endcase
// synthesis translate_off
	dummy_d_17 <= dummy_s;
// synthesis translate_on
end
assign core_dat_tx_conv_converter_source_payload_valid_token_count = core_dat_tx_conv_converter_last;
assign core_dat_rx_conv_converter_sink_valid = core_dat_rx_conv_sink_sink_valid;
assign core_dat_rx_conv_converter_sink_first = core_dat_rx_conv_sink_sink_first;
assign core_dat_rx_conv_converter_sink_last = core_dat_rx_conv_sink_sink_last;
assign core_dat_rx_conv_sink_sink_ready = core_dat_rx_conv_converter_sink_ready;
assign core_dat_rx_conv_converter_sink_payload_data = {core_dat_rx_conv_sink_sink_payload_dq};
assign core_dat_rx_conv_source_source_valid = core_dat_rx_conv_converter_source_valid;
assign core_dat_rx_conv_source_source_first = core_dat_rx_conv_converter_source_first;
assign core_dat_rx_conv_source_source_last = core_dat_rx_conv_converter_source_last;
assign core_dat_rx_conv_converter_source_ready = core_dat_rx_conv_source_source_ready;

// synthesis translate_off
reg dummy_d_18;
// synthesis translate_on
always @(*) begin
	core_dat_rx_conv_source_source_payload_dq <= 32'd0;
	core_dat_rx_conv_source_source_payload_dq[7:0] <= core_dat_rx_conv_converter_source_payload_data[7:0];
	core_dat_rx_conv_source_source_payload_dq[15:8] <= core_dat_rx_conv_converter_source_payload_data[15:8];
	core_dat_rx_conv_source_source_payload_dq[23:16] <= core_dat_rx_conv_converter_source_payload_data[23:16];
	core_dat_rx_conv_source_source_payload_dq[31:24] <= core_dat_rx_conv_converter_source_payload_data[31:24];
// synthesis translate_off
	dummy_d_18 <= dummy_s;
// synthesis translate_on
end
assign core_dat_rx_conv_converter_sink_ready = ((~core_dat_rx_conv_converter_strobe_all) | core_dat_rx_conv_converter_source_ready);
assign core_dat_rx_conv_converter_source_valid = core_dat_rx_conv_converter_strobe_all;
assign core_dat_rx_conv_converter_load_part = (core_dat_rx_conv_converter_sink_valid & core_dat_rx_conv_converter_sink_ready);

// synthesis translate_off
reg dummy_d_19;
// synthesis translate_on
always @(*) begin
	core_req_ready <= 1'd0;
	core_rsp_valid <= 1'd0;
	core_rsp_rdata <= 32'd0;
	core_reg_dat_r <= 16'd0;
	core_reg_ack <= 1'd0;
	core_source_valid <= 1'd0;
	core_source_first <= 1'd0;
	core_source_last <= 1'd0;
	core_source_payload_cmd <= 1'd0;
	core_source_payload_dat_w <= 1'd0;
	core_source_payload_dat_r <= 1'd0;
	core_source_payload_dq <= 8'd0;
	core_source_payload_dq_oe <= 1'd0;
	core_source_payload_rwds <= 1'd0;
	core_source_payload_rwds_oe <= 1'd0;
	core_bus_latch <= 1'd0;
	core_cmd_tx_conv_converter_sink_valid <= 1'd0;
	core_cmd_tx_conv_converter_sink_payload_data <= 48'd0;
	core_cmd_tx_conv_source_source_ready <= 1'd0;
	core_reg_tx_conv_sink_sink_valid <= 1'd0;
	core_reg_tx_conv_sink_sink_payload_dq <= 16'd0;
	core_reg_tx_conv_source_source_ready <= 1'd0;
	core_dat_tx_conv_sink_sink_valid <= 1'd0;
	core_dat_tx_conv_sink_sink_payload_dq <= 32'd0;
	core_dat_tx_conv_sink_sink_payload_rwds <= 4'd0;
	core_dat_tx_conv_source_source_ready <= 1'd0;
	core_next_state <= 4'd0;
	core_latency_x2___main___next_value0 <= 1'd0;
	core_latency_x2___main___next_value_ce0 <= 1'd0;
	core_cycles___main___next_value1 <= 8'd0;
	core_cycles___main___next_value_ce1 <= 1'd0;
	core_burst_r_first___main___next_value2 <= 1'd0;
	core_burst_r_first___main___next_value_ce2 <= 1'd0;
	core_next_state <= core_state;
	case (core_state)
		1'd1: begin
			core_cmd_tx_conv_converter_sink_valid <= 1'd1;
			core_cmd_tx_conv_converter_sink_payload_data <= core_cmd;
			core_source_valid <= core_cmd_tx_conv_source_source_valid;
			core_cmd_tx_conv_source_source_ready <= core_source_ready;
			core_source_payload_cmd <= 1'd1;
			core_source_payload_dq <= core_cmd_tx_conv_source_source_payload_data;
			core_source_payload_dq_oe <= 1'd1;
			if (core_cmd_tx_conv_converter_sink_ready) begin
				if ((core_reg_stb & core_reg_we)) begin
					core_next_state <= 2'd3;
				end else begin
					core_next_state <= 2'd2;
				end
			end
		end
		2'd2: begin
			if ((core_cycles == 1'd0)) begin
				core_latency_x2___main___next_value0 <= (hyperramsdrphy_ios_rwds_i | 1'd1);
				core_latency_x2___main___next_value_ce0 <= 1'd1;
			end
			core_source_valid <= 1'd1;
			if (core_source_ready) begin
				core_cycles___main___next_value1 <= (core_cycles + 1'd1);
				core_cycles___main___next_value_ce1 <= 1'd1;
				if ((core_cycles == ((2'd2 * (((core_latency_x2 + 1'd1) * core_latency) - 1'd1)) - 1'd1))) begin
					if ((core_reg_stb & (~core_reg_we))) begin
						core_next_state <= 3'd4;
					end else begin
						if (core_bus_we1) begin
							core_rsp_valid <= 1'd1;
							if (core_rsp_ready) begin
								core_next_state <= 3'd5;
							end
						end else begin
							core_burst_r_first___main___next_value2 <= 1'd1;
							core_burst_r_first___main___next_value_ce2 <= 1'd1;
							core_next_state <= 3'd6;
						end
					end
				end
			end
		end
		2'd3: begin
			core_reg_tx_conv_sink_sink_valid <= 1'd1;
			core_reg_tx_conv_sink_sink_payload_dq <= core_reg_dat_w;
			core_source_valid <= core_reg_tx_conv_source_source_valid;
			core_reg_tx_conv_source_source_ready <= core_source_ready;
			core_source_first <= core_reg_tx_conv_source_source_first;
			core_source_last <= core_reg_tx_conv_source_source_last;
			core_source_payload_dq <= core_reg_tx_conv_source_source_payload_dq;
			core_source_payload_rwds <= core_reg_tx_conv_source_source_payload_rwds;
			core_source_payload_dat_w <= 1'd1;
			core_source_payload_dq_oe <= 1'd1;
			if (core_reg_tx_conv_sink_sink_ready) begin
				core_reg_ack <= 1'd1;
				core_next_state <= 4'd8;
			end
		end
		3'd4: begin
			core_source_valid <= 1'd1;
			core_source_payload_dat_r <= 1'd1;
			if (core_reg_rx_conv_source_source_valid) begin
				core_reg_ack <= 1'd1;
				core_reg_dat_r <= core_reg_rx_conv_source_source_payload_dq;
				core_next_state <= 4'd8;
			end
		end
		3'd5: begin
			core_dat_tx_conv_sink_sink_valid <= 1'd1;
			core_dat_tx_conv_sink_sink_payload_dq <= core_bus_dat_w1;
			core_dat_tx_conv_sink_sink_payload_rwds <= (~core_bus_sel1);
			core_source_valid <= core_dat_tx_conv_source_source_valid;
			core_dat_tx_conv_source_source_ready <= core_source_ready;
			core_source_first <= core_dat_tx_conv_source_source_first;
			core_source_last <= core_dat_tx_conv_source_source_last;
			core_source_payload_dq <= core_dat_tx_conv_source_source_payload_dq;
			core_source_payload_rwds <= core_dat_tx_conv_source_source_payload_rwds;
			core_source_payload_dq_oe <= 1'd1;
			core_source_payload_rwds_oe <= 1'd1;
			core_source_payload_dat_w <= 1'd1;
			if (core_dat_tx_conv_sink_sink_ready) begin
				if (((1'd1 & core_burst_w) & core_req_valid)) begin
					core_req_ready <= 1'd1;
					core_rsp_valid <= 1'd1;
					if (core_rsp_ready) begin
						core_bus_latch <= 1'd1;
						core_next_state <= 3'd5;
					end
				end else begin
					core_next_state <= 4'd8;
				end
			end
		end
		3'd6: begin
			core_source_valid <= 1'd1;
			core_source_payload_dat_r <= 1'd1;
			if (core_dat_rx_conv_source_source_valid) begin
				core_rsp_valid <= 1'd1;
				core_rsp_rdata <= core_dat_rx_conv_source_source_payload_dq;
				if (core_rsp_ready) begin
					core_burst_r_first___main___next_value2 <= 1'd0;
					core_burst_r_first___main___next_value_ce2 <= 1'd1;
					if (((1'd1 & core_burst_r) & core_req_valid)) begin
						core_burst_r_first___main___next_value2 <= 1'd0;
						core_burst_r_first___main___next_value_ce2 <= 1'd1;
						core_req_ready <= 1'd1;
						core_bus_latch <= 1'd1;
						core_next_state <= 3'd6;
					end else begin
						if (core_burst_r_first) begin
							core_burst_r_first___main___next_value2 <= 1'd0;
							core_burst_r_first___main___next_value_ce2 <= 1'd1;
							core_next_state <= 3'd7;
						end else begin
							core_next_state <= 4'd8;
						end
					end
				end
			end
		end
		3'd7: begin
			core_source_valid <= 1'd1;
			core_source_payload_dat_r <= 1'd1;
			if (core_dat_rx_conv_source_source_valid) begin
				if (((1'd1 & core_burst_r) & core_req_valid)) begin
					core_rsp_valid <= 1'd1;
					core_rsp_rdata <= core_dat_rx_conv_source_source_payload_dq;
					if (core_rsp_ready) begin
						core_req_ready <= 1'd1;
						core_bus_latch <= 1'd1;
						core_next_state <= 3'd6;
					end
				end else begin
					core_next_state <= 4'd8;
				end
			end
		end
		4'd8: begin
			core_cycles___main___next_value1 <= (core_cycles + 1'd1);
			core_cycles___main___next_value_ce1 <= 1'd1;
			if ((core_cycles == 4'd8)) begin
				core_next_state <= 1'd0;
			end
		end
		default: begin
			if (core_reg_stb) begin
				core_next_state <= 1'd1;
			end else begin
				if (core_req_valid) begin
					core_req_ready <= 1'd1;
					core_bus_latch <= 1'd1;
					core_next_state <= 1'd1;
				end
			end
		end
	endcase
// synthesis translate_off
	dummy_d_19 <= dummy_s;
// synthesis translate_on
end
assign tx_cdc_sink_sink_valid = core_source_valid;
assign core_source_ready = tx_cdc_sink_sink_ready;
assign tx_cdc_sink_sink_first = core_source_first;
assign tx_cdc_sink_sink_last = core_source_last;
assign tx_cdc_sink_sink_payload_cmd = core_source_payload_cmd;
assign tx_cdc_sink_sink_payload_dat_w = core_source_payload_dat_w;
assign tx_cdc_sink_sink_payload_dat_r = core_source_payload_dat_r;
assign tx_cdc_sink_sink_payload_dq = core_source_payload_dq;
assign tx_cdc_sink_sink_payload_dq_oe = core_source_payload_dq_oe;
assign tx_cdc_sink_sink_payload_rwds = core_source_payload_rwds;
assign tx_cdc_sink_sink_payload_rwds_oe = core_source_payload_rwds_oe;
assign syncfifo0_sink_valid = tx_cdc_source_source_valid;
assign tx_cdc_source_source_ready = syncfifo0_sink_ready;
assign syncfifo0_sink_first = tx_cdc_source_source_first;
assign syncfifo0_sink_last = tx_cdc_source_source_last;
assign syncfifo0_sink_payload_cmd = tx_cdc_source_source_payload_cmd;
assign syncfifo0_sink_payload_dat_w = tx_cdc_source_source_payload_dat_w;
assign syncfifo0_sink_payload_dat_r = tx_cdc_source_source_payload_dat_r;
assign syncfifo0_sink_payload_dq = tx_cdc_source_source_payload_dq;
assign syncfifo0_sink_payload_dq_oe = tx_cdc_source_source_payload_dq_oe;
assign syncfifo0_sink_payload_rwds = tx_cdc_source_source_payload_rwds;
assign syncfifo0_sink_payload_rwds_oe = tx_cdc_source_source_payload_rwds_oe;
assign hyperramsdrphy_sink_valid = syncfifo0_source_valid;
assign syncfifo0_source_ready = hyperramsdrphy_sink_ready;
assign hyperramsdrphy_sink_first = syncfifo0_source_first;
assign hyperramsdrphy_sink_last = syncfifo0_source_last;
assign hyperramsdrphy_sink_payload_cmd = syncfifo0_source_payload_cmd;
assign hyperramsdrphy_sink_payload_dat_w = syncfifo0_source_payload_dat_w;
assign hyperramsdrphy_sink_payload_dat_r = syncfifo0_source_payload_dat_r;
assign hyperramsdrphy_sink_payload_dq = syncfifo0_source_payload_dq;
assign hyperramsdrphy_sink_payload_dq_oe = syncfifo0_source_payload_dq_oe;
assign hyperramsdrphy_sink_payload_rwds = syncfifo0_source_payload_rwds;
assign hyperramsdrphy_sink_payload_rwds_oe = syncfifo0_source_payload_rwds_oe;
assign syncfifo1_sink_valid = hyperramsdrphy_source_valid;
assign hyperramsdrphy_source_ready = syncfifo1_sink_ready;
assign syncfifo1_sink_first = hyperramsdrphy_source_first;
assign syncfifo1_sink_last = hyperramsdrphy_source_last;
assign syncfifo1_sink_payload_dq = hyperramsdrphy_source_payload_dq;
assign rx_cdc_sink_sink_valid = syncfifo1_source_valid;
assign syncfifo1_source_ready = rx_cdc_sink_sink_ready;
assign rx_cdc_sink_sink_first = syncfifo1_source_first;
assign rx_cdc_sink_sink_last = syncfifo1_source_last;
assign rx_cdc_sink_sink_payload_dq = syncfifo1_source_payload_dq;
assign core_sink_valid = rx_cdc_source_source_valid;
assign rx_cdc_source_source_ready = core_sink_ready;
assign core_sink_first = rx_cdc_source_source_first;
assign core_sink_last = rx_cdc_source_source_last;
assign core_sink_payload_dq = rx_cdc_source_source_payload_dq;

// synthesis translate_off
reg dummy_d_20;
// synthesis translate_on
always @(*) begin
	core_reg_adr <= 3'd0;
	core_reg_dat_w <= 16'd0;
	core_reg_stb <= 1'd0;
	core_reg_we <= 1'd0;
	hyperram_done <= 1'd0;
	fsm_next_state <= 2'd0;
	hyperram_status_convert_next_value <= 16'd0;
	hyperram_status_convert_next_value_ce <= 1'd0;
	fsm_next_state <= fsm_state;
	case (fsm_state)
		1'd1: begin
			core_reg_stb <= 1'd1;
			core_reg_we <= 1'd1;
			core_reg_adr <= hyperram_addr;
			core_reg_dat_w <= hyperram_storage;
			if (core_reg_ack) begin
				fsm_next_state <= 1'd0;
			end
		end
		2'd2: begin
			core_reg_stb <= 1'd1;
			core_reg_we <= 1'd0;
			core_reg_adr <= hyperram_addr;
			if (core_reg_ack) begin
				hyperram_status_convert_next_value <= core_reg_dat_r;
				hyperram_status_convert_next_value_ce <= 1'd1;
				fsm_next_state <= 1'd0;
			end
		end
		default: begin
			hyperram_done <= 1'd1;
			if (hyperram_write) begin
				fsm_next_state <= 1'd1;
			end else begin
				if (hyperram_read) begin
					fsm_next_state <= 2'd2;
				end
			end
		end
	endcase
// synthesis translate_off
	dummy_d_20 <= dummy_s;
// synthesis translate_on
end
assign hr_cs_n = multiregimpl0;
assign hr_rst_n = multiregimpl1;
assign hr_clk = multiregimpl22;
assign hr_dq_oe = multiregimpl32;

// synthesis translate_off
reg dummy_d_21;
// synthesis translate_on
always @(*) begin
	hr_dq_o <= 8'd0;
	hr_dq_o[0] <= multiregimpl42;
	hr_dq_o[1] <= multiregimpl62;
	hr_dq_o[2] <= multiregimpl82;
	hr_dq_o[3] <= multiregimpl102;
	hr_dq_o[4] <= multiregimpl122;
	hr_dq_o[5] <= multiregimpl142;
	hr_dq_o[6] <= multiregimpl162;
	hr_dq_o[7] <= multiregimpl182;
// synthesis translate_off
	dummy_d_21 <= dummy_s;
// synthesis translate_on
end

// synthesis translate_off
reg dummy_d_22;
// synthesis translate_on
always @(*) begin
	hyperramsdrphy_ios_dq_i <= 8'd0;
	hyperramsdrphy_ios_dq_i[0] <= multiregimpl5;
	hyperramsdrphy_ios_dq_i[1] <= multiregimpl7;
	hyperramsdrphy_ios_dq_i[2] <= multiregimpl9;
	hyperramsdrphy_ios_dq_i[3] <= multiregimpl11;
	hyperramsdrphy_ios_dq_i[4] <= multiregimpl13;
	hyperramsdrphy_ios_dq_i[5] <= multiregimpl15;
	hyperramsdrphy_ios_dq_i[6] <= multiregimpl17;
	hyperramsdrphy_ios_dq_i[7] <= multiregimpl19;
// synthesis translate_off
	dummy_d_22 <= dummy_s;
// synthesis translate_on
end
assign hr_rwds_oe = multiregimpl202;
assign hr_rwds_o = multiregimpl212;
assign hyperramsdrphy_ios_rwds_i = multiregimpl22_1;
assign tx_cdc_cdc_produce_rdomain = multiregimpl231;
assign tx_cdc_cdc_consume_wdomain = multiregimpl241;
assign rx_cdc_cdc_produce_rdomain = multiregimpl251;
assign rx_cdc_cdc_consume_wdomain = multiregimpl261;

always @(posedge sys_clk) begin
	tx_cdc_cdc_graycounter0_q_binary <= tx_cdc_cdc_graycounter0_q_next_binary;
	tx_cdc_cdc_graycounter0_q <= tx_cdc_cdc_graycounter0_q_next;
	rx_cdc_cdc_graycounter1_q_binary <= rx_cdc_cdc_graycounter1_q_next_binary;
	rx_cdc_cdc_graycounter1_q <= rx_cdc_cdc_graycounter1_q_next;
	if (core_bus_latch) begin
		core_bus_cti1 <= (core_req_burst ? 2'd2 : 3'd7);
		core_bus_we1 <= core_req_write;
		core_bus_sel1 <= core_req_sel;
		core_bus_adr1 <= core_req_addr;
		core_bus_dat_w1 <= core_req_wdata;
	end
	if ((core_next_state != core_state)) begin
		core_cycles <= 1'd0;
	end
	if ((core_read_accept & (~core_rsp_valid))) begin
		core_pending_read <= 1'd1;
	end else begin
		if ((core_rsp_valid & core_pending_read)) begin
			core_pending_read <= 1'd0;
		end
	end
	if ((core_write_accept & (~core_rsp_valid))) begin
		core_pending_write <= 1'd1;
	end else begin
		if ((core_rsp_valid & core_pending_write)) begin
			core_pending_write <= 1'd0;
		end
	end
	if ((core_cmd_tx_conv_converter_source_valid & core_cmd_tx_conv_converter_source_ready)) begin
		if (core_cmd_tx_conv_converter_last) begin
			core_cmd_tx_conv_converter_mux <= 1'd0;
		end else begin
			core_cmd_tx_conv_converter_mux <= (core_cmd_tx_conv_converter_mux + 1'd1);
		end
	end
	if ((core_reg_tx_conv_converter_source_valid & core_reg_tx_conv_converter_source_ready)) begin
		if (core_reg_tx_conv_converter_last) begin
			core_reg_tx_conv_converter_mux <= 1'd0;
		end else begin
			core_reg_tx_conv_converter_mux <= (core_reg_tx_conv_converter_mux + 1'd1);
		end
	end
	if ((core_reg_rx_conv_converter_sink_valid & core_reg_rx_conv_converter_sink_ready)) begin
	end
	if (core_reg_rx_conv_converter_source_ready) begin
		core_reg_rx_conv_converter_strobe_all <= 1'd0;
	end
	if (core_reg_rx_conv_converter_load_part) begin
		if (((core_reg_rx_conv_converter_demux == 1'd1) | core_reg_rx_conv_converter_sink_last)) begin
			core_reg_rx_conv_converter_demux <= 1'd0;
			core_reg_rx_conv_converter_strobe_all <= 1'd1;
		end else begin
			core_reg_rx_conv_converter_demux <= (core_reg_rx_conv_converter_demux + 1'd1);
		end
	end
	if ((core_reg_rx_conv_converter_source_valid & core_reg_rx_conv_converter_source_ready)) begin
		if ((core_reg_rx_conv_converter_sink_valid & core_reg_rx_conv_converter_sink_ready)) begin
			core_reg_rx_conv_converter_source_first <= core_reg_rx_conv_converter_sink_first;
			core_reg_rx_conv_converter_source_last <= core_reg_rx_conv_converter_sink_last;
		end else begin
			core_reg_rx_conv_converter_source_first <= 1'd0;
			core_reg_rx_conv_converter_source_last <= 1'd0;
		end
	end else begin
		if ((core_reg_rx_conv_converter_sink_valid & core_reg_rx_conv_converter_sink_ready)) begin
			core_reg_rx_conv_converter_source_first <= (core_reg_rx_conv_converter_sink_first | core_reg_rx_conv_converter_source_first);
			core_reg_rx_conv_converter_source_last <= (core_reg_rx_conv_converter_sink_last | core_reg_rx_conv_converter_source_last);
		end
	end
	if (core_reg_rx_conv_converter_load_part) begin
		case (core_reg_rx_conv_converter_demux)
			1'd0: begin
				core_reg_rx_conv_converter_source_payload_data[15:8] <= core_reg_rx_conv_converter_sink_payload_data;
			end
			1'd1: begin
				core_reg_rx_conv_converter_source_payload_data[7:0] <= core_reg_rx_conv_converter_sink_payload_data;
			end
		endcase
	end
	if (core_reg_rx_conv_converter_load_part) begin
		core_reg_rx_conv_converter_source_payload_valid_token_count <= (core_reg_rx_conv_converter_demux + 1'd1);
	end
	if ((core_dat_tx_conv_converter_source_valid & core_dat_tx_conv_converter_source_ready)) begin
		if (core_dat_tx_conv_converter_last) begin
			core_dat_tx_conv_converter_mux <= 1'd0;
		end else begin
			core_dat_tx_conv_converter_mux <= (core_dat_tx_conv_converter_mux + 1'd1);
		end
	end
	if ((core_dat_rx_conv_converter_sink_valid & core_dat_rx_conv_converter_sink_ready)) begin
	end
	if (core_dat_rx_conv_converter_source_ready) begin
		core_dat_rx_conv_converter_strobe_all <= 1'd0;
	end
	if (core_dat_rx_conv_converter_load_part) begin
		if (((core_dat_rx_conv_converter_demux == 2'd3) | core_dat_rx_conv_converter_sink_last)) begin
			core_dat_rx_conv_converter_demux <= 1'd0;
			core_dat_rx_conv_converter_strobe_all <= 1'd1;
		end else begin
			core_dat_rx_conv_converter_demux <= (core_dat_rx_conv_converter_demux + 1'd1);
		end
	end
	if ((core_dat_rx_conv_converter_source_valid & core_dat_rx_conv_converter_source_ready)) begin
		if ((core_dat_rx_conv_converter_sink_valid & core_dat_rx_conv_converter_sink_ready)) begin
			core_dat_rx_conv_converter_source_first <= core_dat_rx_conv_converter_sink_first;
			core_dat_rx_conv_converter_source_last <= core_dat_rx_conv_converter_sink_last;
		end else begin
			core_dat_rx_conv_converter_source_first <= 1'd0;
			core_dat_rx_conv_converter_source_last <= 1'd0;
		end
	end else begin
		if ((core_dat_rx_conv_converter_sink_valid & core_dat_rx_conv_converter_sink_ready)) begin
			core_dat_rx_conv_converter_source_first <= (core_dat_rx_conv_converter_sink_first | core_dat_rx_conv_converter_source_first);
			core_dat_rx_conv_converter_source_last <= (core_dat_rx_conv_converter_sink_last | core_dat_rx_conv_converter_source_last);
		end
	end
	if (core_dat_rx_conv_converter_load_part) begin
		case (core_dat_rx_conv_converter_demux)
			1'd0: begin
				core_dat_rx_conv_converter_source_payload_data[31:24] <= core_dat_rx_conv_converter_sink_payload_data;
			end
			1'd1: begin
				core_dat_rx_conv_converter_source_payload_data[23:16] <= core_dat_rx_conv_converter_sink_payload_data;
			end
			2'd2: begin
				core_dat_rx_conv_converter_source_payload_data[15:8] <= core_dat_rx_conv_converter_sink_payload_data;
			end
			2'd3: begin
				core_dat_rx_conv_converter_source_payload_data[7:0] <= core_dat_rx_conv_converter_sink_payload_data;
			end
		endcase
	end
	if (core_dat_rx_conv_converter_load_part) begin
		core_dat_rx_conv_converter_source_payload_valid_token_count <= (core_dat_rx_conv_converter_demux + 1'd1);
	end
	core_state <= core_next_state;
	if (core_latency_x2___main___next_value_ce0) begin
		core_latency_x2 <= core_latency_x2___main___next_value0;
	end
	if (core_cycles___main___next_value_ce1) begin
		core_cycles <= core_cycles___main___next_value1;
	end
	if (core_burst_r_first___main___next_value_ce2) begin
		core_burst_r_first <= core_burst_r_first___main___next_value2;
	end
	fsm_state <= fsm_next_state;
	if (hyperram_status_convert_next_value_ce) begin
		hyperram_status <= hyperram_status_convert_next_value;
	end
	if (sys_rst) begin
		tx_cdc_cdc_graycounter0_q <= 3'd0;
		tx_cdc_cdc_graycounter0_q_binary <= 3'd0;
		rx_cdc_cdc_graycounter1_q <= 3'd0;
		rx_cdc_cdc_graycounter1_q_binary <= 3'd0;
		core_pending_read <= 1'd0;
		core_pending_write <= 1'd0;
		core_cycles <= 8'd0;
		core_latency_x2 <= 1'd0;
		core_bus_cti1 <= 3'd0;
		core_bus_we1 <= 1'd0;
		core_bus_sel1 <= 4'd0;
		core_bus_adr1 <= 32'd0;
		core_bus_dat_w1 <= 32'd0;
		core_burst_r_first <= 1'd0;
		core_cmd_tx_conv_converter_mux <= 3'd0;
		core_reg_tx_conv_converter_mux <= 1'd0;
		core_reg_rx_conv_converter_demux <= 1'd0;
		core_reg_rx_conv_converter_strobe_all <= 1'd0;
		core_dat_tx_conv_converter_mux <= 2'd0;
		core_dat_rx_conv_converter_demux <= 2'd0;
		core_dat_rx_conv_converter_strobe_all <= 1'd0;
		core_state <= 4'd0;
		hyperram_status <= 16'd0;
		fsm_state <= 2'd0;
	end
	multiregimpl240 <= tx_cdc_cdc_graycounter1_q;
	multiregimpl241 <= multiregimpl240;
	multiregimpl250 <= rx_cdc_cdc_graycounter0_q;
	multiregimpl251 <= multiregimpl250;
end

always @(posedge sys2x_clk) begin
	hyperramsdrphy_rwds_i_d <= hyperramsdrphy_ios_rwds_i;
	hyperramsdrphy_phase <= (hyperramsdrphy_phase + 1'd1);
	clockdomainsrenamer_state <= clockdomainsrenamer_next_state;
	if (((syncfifo0_syncfifo0_we & syncfifo0_syncfifo0_writable) & (~syncfifo0_replace))) begin
		syncfifo0_produce <= (syncfifo0_produce + 1'd1);
	end
	if (syncfifo0_do_read) begin
		syncfifo0_consume <= (syncfifo0_consume + 1'd1);
	end
	if (((syncfifo0_syncfifo0_we & syncfifo0_syncfifo0_writable) & (~syncfifo0_replace))) begin
		if ((~syncfifo0_do_read)) begin
			syncfifo0_level <= (syncfifo0_level + 1'd1);
		end
	end else begin
		if (syncfifo0_do_read) begin
			syncfifo0_level <= (syncfifo0_level - 1'd1);
		end
	end
	if (((syncfifo1_syncfifo1_we & syncfifo1_syncfifo1_writable) & (~syncfifo1_replace))) begin
		syncfifo1_produce <= (syncfifo1_produce + 1'd1);
	end
	if (syncfifo1_do_read) begin
		syncfifo1_consume <= (syncfifo1_consume + 1'd1);
	end
	if (((syncfifo1_syncfifo1_we & syncfifo1_syncfifo1_writable) & (~syncfifo1_replace))) begin
		if ((~syncfifo1_do_read)) begin
			syncfifo1_level <= (syncfifo1_level + 1'd1);
		end
	end else begin
		if (syncfifo1_do_read) begin
			syncfifo1_level <= (syncfifo1_level - 1'd1);
		end
	end
	tx_cdc_cdc_graycounter1_q_binary <= tx_cdc_cdc_graycounter1_q_next_binary;
	tx_cdc_cdc_graycounter1_q <= tx_cdc_cdc_graycounter1_q_next;
	rx_cdc_cdc_graycounter0_q_binary <= rx_cdc_cdc_graycounter0_q_next_binary;
	rx_cdc_cdc_graycounter0_q <= rx_cdc_cdc_graycounter0_q_next;
	if (sys2x_rst) begin
		hyperramsdrphy_phase <= 2'd0;
		hyperramsdrphy_rwds_i_d <= 1'd0;
		syncfifo0_level <= 3'd0;
		syncfifo0_produce <= 2'd0;
		syncfifo0_consume <= 2'd0;
		syncfifo1_level <= 3'd0;
		syncfifo1_produce <= 2'd0;
		syncfifo1_consume <= 2'd0;
		tx_cdc_cdc_graycounter1_q <= 3'd0;
		tx_cdc_cdc_graycounter1_q_binary <= 3'd0;
		rx_cdc_cdc_graycounter0_q <= 3'd0;
		rx_cdc_cdc_graycounter0_q_binary <= 3'd0;
		clockdomainsrenamer_state <= 2'd0;
	end
	multiregimpl0 <= hyperramsdrphy_ios_cs_n;
	multiregimpl1 <= hyperramsdrphy_ios_rst_n;
	multiregimpl20 <= (hyperramsdrphy_ios_clk & hyperram_clk);
	multiregimpl21 <= multiregimpl20;
	multiregimpl22 <= multiregimpl21;
	multiregimpl30 <= hyperramsdrphy_ios_dq_oe;
	multiregimpl31 <= multiregimpl30;
	multiregimpl32 <= multiregimpl31;
	multiregimpl40 <= hyperramsdrphy_ios_dq_o[0];
	multiregimpl41 <= multiregimpl40;
	multiregimpl42 <= multiregimpl41;
	multiregimpl5 <= hr_dq_i[0];
	multiregimpl60 <= hyperramsdrphy_ios_dq_o[1];
	multiregimpl61 <= multiregimpl60;
	multiregimpl62 <= multiregimpl61;
	multiregimpl7 <= hr_dq_i[1];
	multiregimpl80 <= hyperramsdrphy_ios_dq_o[2];
	multiregimpl81 <= multiregimpl80;
	multiregimpl82 <= multiregimpl81;
	multiregimpl9 <= hr_dq_i[2];
	multiregimpl100 <= hyperramsdrphy_ios_dq_o[3];
	multiregimpl101 <= multiregimpl100;
	multiregimpl102 <= multiregimpl101;
	multiregimpl11 <= hr_dq_i[3];
	multiregimpl120 <= hyperramsdrphy_ios_dq_o[4];
	multiregimpl121 <= multiregimpl120;
	multiregimpl122 <= multiregimpl121;
	multiregimpl13 <= hr_dq_i[4];
	multiregimpl140 <= hyperramsdrphy_ios_dq_o[5];
	multiregimpl141 <= multiregimpl140;
	multiregimpl142 <= multiregimpl141;
	multiregimpl15 <= hr_dq_i[5];
	multiregimpl160 <= hyperramsdrphy_ios_dq_o[6];
	multiregimpl161 <= multiregimpl160;
	multiregimpl162 <= multiregimpl161;
	multiregimpl17 <= hr_dq_i[6];
	multiregimpl180 <= hyperramsdrphy_ios_dq_o[7];
	multiregimpl181 <= multiregimpl180;
	multiregimpl182 <= multiregimpl181;
	multiregimpl19 <= hr_dq_i[7];
	multiregimpl200 <= hyperramsdrphy_ios_rwds_oe;
	multiregimpl201 <= multiregimpl200;
	multiregimpl202 <= multiregimpl201;
	multiregimpl210 <= hyperramsdrphy_ios_rwds_o;
	multiregimpl211 <= multiregimpl210;
	multiregimpl212 <= multiregimpl211;
	multiregimpl22_1 <= hr_rwds_i;
	multiregimpl230 <= tx_cdc_cdc_graycounter0_q;
	multiregimpl231 <= multiregimpl230;
	multiregimpl260 <= rx_cdc_cdc_graycounter1_q;
	multiregimpl261 <= multiregimpl260;
end

reg [15:0] storage[0:3];
reg [15:0] memdat;
always @(posedge sys2x_clk) begin : mem_write_block
	if (syncfifo0_wrport_we)
		storage[syncfifo0_wrport_adr] <= syncfifo0_wrport_dat_w;
	memdat <= storage[syncfifo0_wrport_adr];
end

always @(posedge sys2x_clk) begin : mem_write_block_1
end

assign syncfifo0_wrport_dat_r = memdat;
assign syncfifo0_rdport_dat_r = storage[syncfifo0_rdport_adr];

reg [9:0] storage_1[0:3];
reg [9:0] memdat_1;
always @(posedge sys2x_clk) begin : mem_write_block_2
	if (syncfifo1_wrport_we)
		storage_1[syncfifo1_wrport_adr] <= syncfifo1_wrport_dat_w;
	memdat_1 <= storage_1[syncfifo1_wrport_adr];
end

always @(posedge sys2x_clk) begin : mem_write_block_3
end

assign syncfifo1_wrport_dat_r = memdat_1;
assign syncfifo1_rdport_dat_r = storage_1[syncfifo1_rdport_adr];

reg [15:0] storage_2[0:3];
reg [1:0] memadr;
reg [1:0] memadr_1;
always @(posedge sys_clk) begin : mem_write_block_4
	if (tx_cdc_cdc_wrport_we)
		storage_2[tx_cdc_cdc_wrport_adr] <= tx_cdc_cdc_wrport_dat_w;
	memadr <= tx_cdc_cdc_wrport_adr;
end

always @(posedge sys2x_clk) begin : mem_write_block_5
	memadr_1 <= tx_cdc_cdc_rdport_adr;
end

assign tx_cdc_cdc_wrport_dat_r = storage_2[memadr];
assign tx_cdc_cdc_rdport_dat_r = storage_2[memadr_1];

reg [9:0] storage_3[0:3];
reg [1:0] memadr_2;
reg [1:0] memadr_3;
always @(posedge sys2x_clk) begin : mem_write_block_6
	if (rx_cdc_cdc_wrport_we)
		storage_3[rx_cdc_cdc_wrport_adr] <= rx_cdc_cdc_wrport_dat_w;
	memadr_2 <= rx_cdc_cdc_wrport_adr;
end

always @(posedge sys_clk) begin : mem_write_block_7
	memadr_3 <= rx_cdc_cdc_rdport_adr;
end

assign rx_cdc_cdc_wrport_dat_r = storage_3[memadr_2];
assign rx_cdc_cdc_rdport_dat_r = storage_3[memadr_3];

endmodule
