/***************************************************************************************************
* Key Distribution Block - Crossbar
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_crossbar #(
    parameter int G_NUM_SLAVES,   // number of slaves
    parameter int G_NUM_MASTERS,  // number of masters
    parameter int G_ADDR_WIDTH

) (
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                         clk_sys_stealed,
  input  logic                         rst,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Request
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic [G_NUM_MASTERS - 1 : 0] request        [ G_NUM_SLAVES],
  output logic [G_NUM_MASTERS - 1 : 0] master_granted ,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Inputs
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                         s_req          [ G_NUM_SLAVES],
  output logic                         s_gnt          [ G_NUM_SLAVES],
  input  logic [                7 : 0] s_offset       [ G_NUM_SLAVES],
  input  logic [               31 : 0] s_wdata        [ G_NUM_SLAVES],
  output logic [               31 : 0] s_rdata        [ G_NUM_SLAVES],
  input  logic [                3 : 0] s_opcode       [ G_NUM_SLAVES],
  input  logic [ G_ADDR_WIDTH - 1 : 0] s_addr         [ G_NUM_SLAVES],
  output logic                         s_error        [ G_NUM_SLAVES],
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Outputs
  ///////////////////////////////////////////////////////////////////////////////////////////
  output logic                         m_req          [G_NUM_MASTERS],
  input  logic                         m_gnt          [G_NUM_MASTERS],
  output logic [                7 : 0] m_offset       [G_NUM_MASTERS],
  output logic [               31 : 0] m_wdata        [G_NUM_MASTERS],
  input  logic [               31 : 0] m_rdata        [G_NUM_MASTERS],
  output logic [                3 : 0] m_opcode       [G_NUM_MASTERS],
  output logic [ G_ADDR_WIDTH - 1 : 0] m_addr         [G_NUM_MASTERS],
  input  logic                         m_error        [G_NUM_MASTERS]
);

  localparam C_MASTER_IDX_WIDTH = $clog2(G_NUM_SLAVES);
  localparam C_SLAVE_IDX_WIDTH = $clog2(G_NUM_MASTERS);

  logic [      G_NUM_MASTERS - 1 : 0] grant    [ G_NUM_SLAVES];
  logic [      G_NUM_MASTERS - 1 : 0] requested[ G_NUM_SLAVES];

  logic [       G_NUM_SLAVES - 1 : 0] mgrant;
  logic [      G_NUM_MASTERS - 1 : 0] sgrant;

  // indexes
  logic [C_MASTER_IDX_WIDTH  - 1 : 0] sindex   [G_NUM_MASTERS];
  logic [ C_SLAVE_IDX_WIDTH  - 1 : 0] mindex   [ G_NUM_SLAVES];

  genvar gM, gS;

  generate

    //////////////////////////////////////////////////////////////////////////////////////////
    // Master side generate loop
    //////////////////////////////////////////////////////////////////////////////////////////

    for (gM = 0; gM < G_NUM_SLAVES; gM++) begin : GEN_GRANT_REG
      logic stay_on_channel;
      logic requested_chan_available;

      assign stay_on_channel          = |(request[gM] & grant[gM]);

      assign requested_chan_available = |(request[gM] & ~sgrant & ~requested[gM]);

      assign mgrant[gM]               = |grant[gM];

      // mindex
      always_comb begin : P_MINDEX
        mindex[gM] = 0;
        for (int iS = 0; iS < G_NUM_MASTERS; iS++) begin
          if (grant[gM][iS]) begin
            mindex[gM] = unsigned'(iS);
          end
        end
      end

      // Grant register
      always_ff @(posedge clk_sys_stealed or posedge rst) begin : P_GRANT_REG
        if (rst) begin
          grant[gM] <= '0;
        end else if (!stay_on_channel)
          if (requested_chan_available) begin
            grant[gM] <= request[gM];
          end else begin
            grant[gM] <= '0;
          end
      end
    end

    //////////////////////////////////////////////////////////////////////////////////////////
    // Slave side generate loop
    //////////////////////////////////////////////////////////////////////////////////////////

    for (gS = 0; gS < G_NUM_MASTERS; gS++) begin : GEN_SLAVES
      // Slave access granted
      always_comb begin : P_SGRANT
        sgrant[gS] = 1'b0;
        sindex[gS] = '0;
        for (int iM = 0; iM < G_NUM_SLAVES; iM++) begin
          if (grant[iM][gS]) begin
            sgrant[gS] = 1'b1;
            sindex[gS] = unsigned'(iM);
          end
        end
      end

      // Requested array
      // - fixed priority encoder, master with lower index has higher priority
      always_comb begin : P_REQUESTED
        requested[0][gS] = 1'b0;
        for (int iM = 1; iM < G_NUM_SLAVES; iM++) begin
          requested[iM][gS] = requested[iM-1][gS] | request[iM-1][gS];
        end
      end
    end
  endgenerate

  //////////////////////////////////////////////////////////////////////////////////////////
  // Crossbar
  //////////////////////////////////////////////////////////////////////////////////////////

  generate
    for (gS = 0; gS < G_NUM_MASTERS; gS++) begin : GEN_SLAVE_CROSSBAR
      always_comb begin
        if (!sgrant[gS]) begin
          m_req[gS]    = '0;
          m_offset[gS] = '0;
          m_wdata[gS]  = '0;
          m_opcode[gS] = '0;
          m_addr[gS]   = '0;
        end else begin
          m_req[gS]    = s_req[sindex[gS]];
          m_offset[gS] = s_offset[sindex[gS]];
          m_wdata[gS]  = s_wdata[sindex[gS]];
          m_opcode[gS] = s_opcode[sindex[gS]];
          m_addr[gS]   = s_addr[sindex[gS]];
        end
      end
    end

    for (gM = 0; gM < G_NUM_SLAVES; gM++) begin : GEN_MASTER_CROSSBAR
      always_comb begin
        if (!mgrant[gM]) begin
          s_gnt[gM]   = '0;
          s_rdata[gM] = '0;
          s_error[gM] = '0;
        end else begin
          s_gnt[gM]   = m_gnt[mindex[gM]];
          s_rdata[gM] = m_rdata[mindex[gM]];
          s_error[gM] = m_error[mindex[gM]];
        end
      end
    end
  endgenerate

  assign master_granted  = sgrant;

endmodule
