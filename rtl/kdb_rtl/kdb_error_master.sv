/***************************************************************************************************
* Key Distribution Block - ERROR master
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_error_master (
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic          clk_sys_stealed,
  input  logic          rst,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // XBAR input
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic          xbar_req,
  output logic          xbar_gnt,
  output logic [31 : 0] xbar_rdata,
  output logic          xbar_error
);

  logic gnt_q;

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_gnt_reg
    if (rst) begin
      gnt_q <= 1'b0;
    end else begin
      gnt_q <= xbar_req;
    end
  end

  assign xbar_gnt   = gnt_q;
  assign xbar_error = 1'b1;
  assign xbar_rdata = '0;

endmodule
