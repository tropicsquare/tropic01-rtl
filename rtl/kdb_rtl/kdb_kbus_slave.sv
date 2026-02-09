/***************************************************************************************************
* Key Distribution Block - KBUS slave
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_kbus_slave #(
    parameter int G_NUM_MASTERS
) (
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                         clk_sys_stealed,
  input  logic                         rst,
  //////////////////////////////////////////////////////////////////////////////////////////
  // From/To Controller
  ///////////////////////////////////////////////////////////////////////////////////////////
  output logic                         decode_start,
  input  logic                         decode_finish,
  input  logic [G_NUM_MASTERS - 1 : 0] decode_request,
  input  logic [               31 : 0] decode_address,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // KBUS
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                         kbus_req,
  output logic                         kbus_gnt,
  output logic [               31 : 0] kbus_rdata,
  output logic                         kbus_error,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // From/To Crossbar
  ///////////////////////////////////////////////////////////////////////////////////////////
  output       [G_NUM_MASTERS - 1 : 0] request,
  output                               xbar_req,
  input                                xbar_gnt,
  input        [               31 : 0] xbar_rdata,
  output       [               31 : 0] xbar_addr,
  input                                xbar_error,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Other
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic [               31 : 0] rubbish
);

  // request register
  logic [G_NUM_MASTERS - 1 : 0] request_q;
  logic                         xbar_req_q;
  logic [               31 : 0] xbar_address_q;

  // output registers
  logic                         kbus_gnt_q;
  logic [               31 : 0] kbus_rdata_q;
  logic                         kbus_error_q;

  assign decode_start = kbus_req & ~(|request_q);

  // XBAR REQ register
  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_xbar_req_reg
    if (rst) begin
      xbar_req_q <= 1'b0;
    end else if (decode_finish) begin
      xbar_req_q <= 1'b1;
    end else if ((~kbus_req) & xbar_req_q) begin
      xbar_req_q <= 1'b0;
    end
  end

  // REQUEST and ADDRESS registers
  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_req_addr_regs
    if (rst) begin
      request_q      <= '0;
      xbar_address_q <= '0;
    end else if (decode_finish) begin
      request_q      <= decode_request;
      xbar_address_q <= decode_address;
    end else if ((~xbar_gnt) & kbus_gnt_q) begin
      request_q <= '0;
    end
  end

  // OUTPUT KBUS registers
  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_kbus_out_regs
    if (rst) begin
      kbus_gnt_q   <= 1'b0;
      kbus_rdata_q <= '0;
      kbus_error_q <= 1'b0;
    end else if (xbar_gnt) begin
      kbus_gnt_q   <= xbar_gnt;
      kbus_rdata_q <= xbar_rdata;
      kbus_error_q <= xbar_error;
    end else if ((~xbar_gnt) & kbus_gnt_q) begin
      kbus_gnt_q   <= xbar_gnt;
      kbus_rdata_q <= rubbish;
    end
  end

  // Output assignment
  assign request    = request_q;
  assign xbar_req   = xbar_req_q;
  assign xbar_addr  = xbar_address_q;

  assign kbus_gnt   = kbus_gnt_q;
  assign kbus_rdata = kbus_rdata_q;
  assign kbus_error = kbus_error_q;

endmodule
