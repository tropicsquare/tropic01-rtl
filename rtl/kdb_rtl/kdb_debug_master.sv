/***************************************************************************************************
* Key Distribution Block - DEBUG master
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_debug_master (
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic clk_sys_stealed,
  input  logic rst,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Register map
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic config_dbgwt,
  input  logic status_dtrpnd,
  output logic status_dtrpnd_set,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // XBAR input
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic xbar_req,
  output logic xbar_gnt
);

  logic req_q;

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_req_reg
    if (rst) begin
      req_q <= 1'b0;
    end else begin
      req_q <= xbar_req;
    end
  end

  assign status_dtrpnd_set = config_dbgwt & xbar_req & (~req_q);
  assign xbar_gnt          = req_q & (~config_dbgwt | ~status_dtrpnd);

endmodule
