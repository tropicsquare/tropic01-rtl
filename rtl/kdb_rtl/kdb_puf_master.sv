/***************************************************************************************************
* Key Distribution Block - PUF master
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_puf_master (
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic           clk_sys_stealed,
  input  logic           rst,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // XBAR input
  /////////////////////////////////////////////////////////////////////////////////////////// 
  input  logic           xbar_req,
  output logic           xbar_gnt,
  input  logic [  7 : 0] xbar_offset,
  input  logic [ 31 : 0] xbar_challenge,
  output logic [ 31 : 0] xbar_rdata,
  output logic           xbar_error,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // PUF output
  ///////////////////////////////////////////////////////////////////////////////////////////
  output logic           puf_req,
  input  logic           puf_gnt,
  output logic [ 31 : 0] puf_challenge,
  input  logic [255 : 0] puf_data
);

  // output register
  logic          puf_req_q;
  logic [31 : 0] puf_challenge_q;

  // offset register
  logic [2 : 0] data_offset_q;

  logic [7 : 0] [31 : 0] puf_data_words;

  ///////////////////////////////////////////////////////////////////////////////////////////
  // REQUEST register
  ///////////////////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_req_reg
    if (rst) begin
      puf_req_q <= 1'b0;
    end else begin
      puf_req_q <= xbar_req;
    end
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // CHALLENGE register
  ///////////////////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_chal_reg
    if (rst) begin
      puf_challenge_q <= '0;
    end else if (xbar_req & ~puf_req_q) begin
      puf_challenge_q <= xbar_challenge;
    end
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // Data offset register
  ///////////////////////////////////////////////////////////////////////////////////////////
 
  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_offset_reg
    if (rst) begin
      data_offset_q <= '0;
    end else if (xbar_req & ~puf_req_q) begin
      data_offset_q <= xbar_offset[4 : 2];
    end
  end


  // puf data to words
  assign puf_data_words = puf_data;

  // output assignment
  assign puf_req       = puf_req_q;
  assign puf_challenge = puf_challenge_q;

  assign xbar_gnt      = puf_gnt;
  assign xbar_rdata    = puf_data_words[data_offset_q];
  assign xbar_error    = 1'b0;

endmodule
