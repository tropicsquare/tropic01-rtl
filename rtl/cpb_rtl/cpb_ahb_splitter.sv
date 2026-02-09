/***************************************************************************************************
* Command Processing Block - AHB Splitter
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/


module cpb_ahb_splitter (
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
  // AHB to MEMORY BRIDGE (AHB to Descriptor, Command and Ressult buffers)
  /////////////////////////////////////////////////////////////////////////////
  output logic          hsel_bridge,
  input  logic          hready_bridge,
  input  logic [31 : 0] hrdata_bridge
);

  logic hsel_reg_map_d;
  logic hsel_reg_map_q;
  logic hsel_bridge_d;
  logic hsel_bridge_q;
  logic hready_all;

  assign hready_all     = hready_reg_map & hready_bridge;

  // Select AHB slave
  assign hsel_reg_map_d = hsel & hready_bridge & (~haddr[12]) & (~haddr[8]);
  assign hsel_bridge_d  = hsel & hready_reg_map & (haddr[12] | haddr[8]);

  /////////////////////////////////////////////////////////////////////////////
  // HSEL register (controll AHB slave response MUX)
  /////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys or posedge rst) begin
    if (rst) begin
      hsel_reg_map_q <= 1'b0;
      hsel_bridge_q  <= 1'b0;
    end else begin
      if (hready_all) begin
        hsel_reg_map_q <= hsel_reg_map_d;
        hsel_bridge_q  <= hsel_bridge_d;
      end
    end
  end

  /////////////////////////////////////////////////////////////////////////////
  // Slave response MUX
  /////////////////////////////////////////////////////////////////////////////

  always_comb begin
    if (hsel_reg_map_q) begin
      hready = hready_reg_map;
    end else if (hsel_bridge_q) begin
      hready = hready_bridge;
    end else begin
      hready = 1'b1;
    end
  end

  always_comb begin
    if (hsel_reg_map_q) begin
      // data from Command Buffer
      hrdata = hrdata_reg_map;
    end else begin
      hrdata = hrdata_bridge;
    end
  end

  /////////////////////////////////////////////////////////////////////////////
  // Output assignment
  /////////////////////////////////////////////////////////////////////////////

  assign hsel_bridge  = hsel_bridge_d;
  assign hsel_reg_map = hsel_reg_map_d;

endmodule
