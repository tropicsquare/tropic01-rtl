/***************************************************************************************************
* Key Distribution Block - Configuration Memory
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_cmem
  import kdb_pkg::*;
#(
    parameter int G_NUM_CONFIG_MEM_ENTRIES
) (
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                    clk_sys,
  input  logic                    rst,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // AHB Bus
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                    ahb_hsel_cmem,
  input  logic                    ahb_hwrite,
  input  logic           [11 : 0] ahb_haddr,
  input  logic           [31 : 0] ahb_hwdata,
  output logic                    ahb_hready_cmem,
  output logic           [31 : 0] ahb_hrdata,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // To/From Controller
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic           [ 7 : 0] status_act_ktype,
  input  logic                    cmem_req,
  output logic                    cmem_match,
  output T_CMEM_UNPACKED          cmem_data
);
  localparam int C_CMEM_ADDR_WIDTH = $clog2(G_NUM_CONFIG_MEM_ENTRIES);

  // capture HB controll
  logic                                     ahb_write_q;
  logic                                     ahb_read_q;
  logic        [                    11 : 0] ahb_addr_q;
  logic        [                    31 : 0] ahb_rdata_q;

  T_CMEM_UNION                              cmem        [G_NUM_CONFIG_MEM_ENTRIES];

  logic        [C_CMEM_ADDR_WIDTH -  1 : 0] cmem_addr_q;
  logic        [C_CMEM_ADDR_WIDTH -  1 : 0] cmem_addr_c;

  /////////////////////////////////////////////////////////////////////////////
  // Capture AHB control signals
  /////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys or posedge rst) begin : b_ahb_ctrl
    if (rst) begin
      ahb_write_q <= 1'b0;
      ahb_addr_q  <= '0;
    end else if (ahb_hsel_cmem) begin
      ahb_write_q <= ahb_hwrite;
      ahb_read_q  <= ~ahb_hwrite;
      ahb_addr_q  <= ahb_haddr;
    end else begin
      ahb_write_q <= 1'b0;
      ahb_read_q  <= 1'b0;
    end
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // AHB memory access
  ///////////////////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys or posedge rst) begin : b_ahb_write
    if (rst) begin
      foreach (cmem[i]) cmem[i].aview <= '0;
    end else if (ahb_write_q) begin
      cmem[ahb_addr_q[11:4]].aview[ahb_addr_q[3:2]] <= ahb_hwdata;
    end
  end

  always_ff @(posedge clk_sys or posedge rst) begin : b_ahb_read
    if (rst) begin
      ahb_rdata_q <= '0;
    end else if (ahb_read_q) begin
      ahb_rdata_q <= cmem[ahb_addr_q[11:4]].aview[ahb_addr_q[3:2]];
    end
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // Controller access
  ///////////////////////////////////////////////////////////////////////////////////////////

  always_comb begin : b_match_comb
    cmem_match  = 1'b0;
    cmem_addr_c = '0;

    for (int i = G_NUM_CONFIG_MEM_ENTRIES - 1; i >= 0; i--) begin
      if (cmem[i].sview.key_type == status_act_ktype) begin
        cmem_match  = 1'b1;
        cmem_addr_c = unsigned'(i);
      end
    end
  end

  always_ff @(posedge clk_sys or posedge rst) begin : b_match_seq
    if (rst) begin
      cmem_addr_q <= '0;
    end else if (cmem_req) begin
      cmem_addr_q <= cmem_addr_c;
    end
  end
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Assign output CMEM data
  ///////////////////////////////////////////////////////////////////////////////////////////

  // unpacked structure is used to eliminate unconnected signals (dummy fields of packed record)

  assign cmem_data.slot_size        = cmem[cmem_addr_q].sview.slot_size;
  assign cmem_data.dmi_base_address = cmem[cmem_addr_q].sview.dmi_base_address;
  assign cmem_data.puf_lp           = cmem[cmem_addr_q].sview.puf_lp;
  assign cmem_data.puf_offset       = cmem[cmem_addr_q].sview.puf_offset;
  assign cmem_data.puf_challenge    = cmem[cmem_addr_q].sview.puf_challenge;
  assign cmem_data.key_type         = cmem[cmem_addr_q].sview.key_type;

  // one cycle delay of AHB read
  assign ahb_hready_cmem            = ~ahb_read_q;
  assign ahb_hrdata                 = ahb_rdata_q;

endmodule
