/***************************************************************************************************
* Key Distribution Block - DMI master
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_dmi_master
  import kdb_pkg::*;
#(
    parameter int G_DMI_ADDR_WIDTH
) (
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                            clk_sys_stealed,
  input  logic                            rst,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // XBAR input
  ///////////////////////////////////////////////////////////////////////////////////////////
  input                                   xbar_req,
  output                                  xbar_gnt,
  input        [                  31 : 0] xbar_wdata,
  output       [                  31 : 0] xbar_rdata,
  input        [                  31 : 0] xbar_addr,
  input        [                   3 : 0] xbar_opcode,
  output                                  xbar_error,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // DMI output
  ///////////////////////////////////////////////////////////////////////////////////////////
  output logic                            dmi_req,
  input  logic                            dmi_gnt,
  output logic [                  31 : 0] dmi_wdata,
  input  logic [                  31 : 0] dmi_rdata,
  output logic [G_DMI_ADDR_WIDTH - 1 : 0] dmi_address,
  output logic [                   3 : 0] dmi_opcode,
  input  logic                            dmi_error,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Other
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic [                  31 : 0] rubbish
);

  // output registers
  logic                            dmi_req_q;
  logic [                  31 : 0] dmi_wdata_q;
  logic [G_DMI_ADDR_WIDTH - 1 : 0] dmi_address_q;
  logic [                   3 : 0] dmi_opcode_q;


  // OUTPUT registers
  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_out_regs
    if (rst) begin
      dmi_req_q     <= 1'b0;
      dmi_wdata_q   <= '0;
      dmi_address_q <= '0;
      dmi_opcode_q  <= '0;
    end else if (xbar_req & (~dmi_req)) begin
      dmi_req_q     <= 1'b1;
      dmi_wdata_q   <= xbar_wdata;
      dmi_address_q <= xbar_addr[G_DMI_ADDR_WIDTH-1 : 0];
      dmi_opcode_q  <= xbar_opcode;
    end else if ((~xbar_req) & dmi_req_q) begin
      dmi_req_q   <= 1'b0;
      dmi_wdata_q <= rubbish;
    end
  end

  // output assignment
  assign xbar_gnt    = dmi_gnt;
  assign xbar_rdata  = dmi_rdata;
  assign xbar_error  = dmi_error;

  assign dmi_req     = dmi_req_q;
  assign dmi_wdata   = dmi_wdata_q;
  assign dmi_address = dmi_address_q;
  assign dmi_opcode  = dmi_opcode_q;

endmodule
