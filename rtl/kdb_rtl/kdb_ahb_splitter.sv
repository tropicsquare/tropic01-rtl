/***************************************************************************************************
* Key Distribution Block - AHB Splitter
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/


module kdb_ahb_splitter
  import kdb_pkg::*;
#(
    parameter int G_NUM_CONFIG_MEM_ENTRIES
) (
  // Clock and Reset
  input  logic          clk_sys,
  input  logic          rst,
  /////////////////////////////////////////////////////////////////////////////
  // AHB Bus MASTER
  /////////////////////////////////////////////////////////////////////////////
  input  logic          hsel,
  input  logic [15 : 0] haddr,
  output logic          hready,
  output logic [31 : 0] hrdata,
  /////////////////////////////////////////////////////////////////////////////
  // AHB to REGISTER MAP
  /////////////////////////////////////////////////////////////////////////////
  output logic          hsel_reg_map,
  input  logic          hready_reg_map,
  input  logic [31 : 0] hrdata_reg_map,
  /////////////////////////////////////////////////////////////////////////////
  // AHB to Configuration Memory
  /////////////////////////////////////////////////////////////////////////////
  output logic          hsel_cmem,
  input  logic          hready_cmem,
  input  logic [31 : 0] hrdata_cmem
);

  // CMEM addr high could not be defined in package due to dependence on G_NUM_CONFIG_MEM_ENTRIES
  localparam logic [15 : 0] C_CMEM_ADDR_HIGH = unsigned'(C_CMEM_ADDR_LOW + G_NUM_CONFIG_MEM_ENTRIES * C_CMEM_ADDR_ENTRY_SIZE);


  logic hsel_reg_map_d;
  logic hsel_reg_map_q;
  logic hsel_cmem_d;
  logic hsel_cmem_q;
  logic hready_all;
  logic [1:0] cs_vect_q;

  assign hready_all     = hready_reg_map & hready_cmem;

  // Select AHB slave
  assign hsel_reg_map_d = hsel && (haddr >= C_RM_ADDR_LOW)   && (haddr <= C_RM_ADDR_HIGH);
  assign hsel_cmem_d    = hsel && (haddr >= C_CMEM_ADDR_LOW) && (haddr < C_CMEM_ADDR_HIGH);

  /////////////////////////////////////////////////////////////////////////////
  // HSEL register (controll AHB slave response MUX)
  /////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys or posedge rst) begin
    if (rst) begin
      hsel_reg_map_q <= 1'b0;
      hsel_cmem_q    <= 1'b0;
    end else begin
      if (hready_all) begin
        hsel_reg_map_q <= hsel_reg_map_d;
        hsel_cmem_q    <= hsel_cmem_d;
      end
    end
  end

  /////////////////////////////////////////////////////////////////////////////
  // Slave response MUX
  /////////////////////////////////////////////////////////////////////////////

  always_comb begin
    if (hsel_reg_map_q) begin
      hready = hready_reg_map;
    end else if (hsel_cmem_q) begin
      hready = hready_cmem;
    end else begin
      hready = 1'b1;
    end
  end

  always_comb begin
    hrdata = '0;

    unique0 case(1'b1)
      hsel_reg_map_q:
      begin
        hrdata = hrdata_reg_map;
      end
      hsel_cmem_q:
      begin
        hrdata = hrdata_cmem;
      end
    endcase
  end

  /////////////////////////////////////////////////////////////////////////////
  // Output assignment
  /////////////////////////////////////////////////////////////////////////////

  assign hsel_cmem    = hsel_cmem_d;
  assign hsel_reg_map = hsel_reg_map_d;

endmodule
