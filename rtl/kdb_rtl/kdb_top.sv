/***************************************************************************************************
* Key Distribution Block - Top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_top
  import kdb_pkg::*;
#(
    parameter int G_NUM_KBUS_SLAVES = 4,
    parameter int G_NUM_DMI_MASTERS = 2,  // 0: FSS, 1: OTP
    parameter int G_NUM_CONFIG_MEM_ENTRIES = 8,  // one entry per key type
    parameter int G_DMI_ADDR_WIDTH = 20,
    parameter logic [31 : 0] G_DMI_LOW_ADDRESSES[G_NUM_DMI_MASTERS] = {32'h0500_0000, 32'h0600_0000},
    parameter logic [31 : 0] G_DMI_ADDRESSES_MASK[G_NUM_DMI_MASTERS] = {32'h0007_FFFF, 32'h0000_FFFF},
    parameter logic [31 : 0] G_LOCK_KEY = 32'hDEAD_BEEF
) (
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                          clk_sys,
  input  logic                          clk_sys_stealed,
  input  logic                          rst,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // AHB Bus to register map
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                          ahb_hsel,
  input  logic                          ahb_hwrite,
  input  logic [                15 : 0] ahb_haddr,
  input  logic [                31 : 0] ahb_hwdata,
  input  logic [                 2 : 0] ahb_hsize,
  input  logic [                 1 : 0] ahb_htrans,
  input  logic                          ahb_hready_in,
  output logic                          ahb_hready,
  output logic [                31 : 0] ahb_hrdata,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // KBUS Slave(s)
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                          kbus_req       [G_NUM_KBUS_SLAVES],
  output logic                          kbus_gnt       [G_NUM_KBUS_SLAVES],
  input  logic [                31 : 0] kbus_wdata     [G_NUM_KBUS_SLAVES],
  output logic [                31 : 0] kbus_rdata     [G_NUM_KBUS_SLAVES],
  input  logic [                 3 : 0] kbus_opcode    [G_NUM_KBUS_SLAVES],
  input  logic [                 7 : 0] kbus_type      [G_NUM_KBUS_SLAVES],
  input  logic [                 7 : 0] kbus_slot      [G_NUM_KBUS_SLAVES],
  input  logic [                 7 : 0] kbus_offset    [G_NUM_KBUS_SLAVES],
  output logic                          kbus_error     [G_NUM_KBUS_SLAVES],
  ///////////////////////////////////////////////////////////////////////////////////////////
  // DMI Master(s)
  ///////////////////////////////////////////////////////////////////////////////////////////
  output logic                          dmi_req        [G_NUM_DMI_MASTERS],
  input  logic                          dmi_gnt        [G_NUM_DMI_MASTERS],
  output logic [                31 : 0] dmi_wdata      [G_NUM_DMI_MASTERS],
  input  logic [                31 : 0] dmi_rdata      [G_NUM_DMI_MASTERS],
  output logic [G_DMI_ADDR_WIDTH-1 : 0] dmi_address    [G_NUM_DMI_MASTERS],
  output logic [                 3 : 0] dmi_opcode     [G_NUM_DMI_MASTERS],
  input  logic                          dmi_error      [G_NUM_DMI_MASTERS],
  ///////////////////////////////////////////////////////////////////////////////////////////
  // PUF output sampling
  ///////////////////////////////////////////////////////////////////////////////////////////
  output logic                          puf_req,
  input  logic                          puf_gnt,
  output logic [                31 : 0] puf_challenge,
  input  logic [               255 : 0] puf_data,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Others
  ///////////////////////////////////////////////////////////////////////////////////////////
  output logic                          int_kdb,
  input  logic [                 3 : 0] rev_code,
  input  logic                          scan_mode,
  input  logic [                31 : 0] lock_bus,
  input  logic [                31 : 0] rubbish,
  output logic                          bit_flip_err
);

  // numter of output interfaces of KDB
  localparam int C_NUM_XBAR_OUTPUTS = G_NUM_DMI_MASTERS + C_NUM_NONDMI_MASTERS;
  localparam int C_XBAR_ADDR_WIDTH = 32;

  // Register Map
  logic                                        config_mode_debug;
  logic                                        config_mode_normal;
  logic                                        config_dbgwt;
  logic                                        status_mem_map_err_set;
  logic                                        status_ktype_err_set;
  logic                                        status_deadlock_set;
  logic                                        status_dtrpnd_set;
  logic                                        status_dtrpnd;
  logic           [                     7 : 0] status_act_ktype;
  logic           [                    31 : 0] debug_key_val;
  logic                                        debug_error_flag_val;

  // Controller - Configuration Memory
  logic                                        cmem_req;
  logic                                        cmem_match;
  T_CMEM_UNPACKED                              cmem_data;

  // AHB splitter
  logic                                        ahb_hsel_reg_map;
  logic                                        ahb_hready_reg_map;
  logic           [                    31 : 0] ahb_hrdata_reg_map;
  logic                                        ahb_hsel_cmem;
  logic                                        ahb_hready_cmem;
  logic           [                    31 : 0] ahb_hrdata_cmem;

  // KBUS slaves - Contoller (request decoding)
  logic           [ G_NUM_KBUS_SLAVES - 1 : 0] decode_start;
  logic           [ G_NUM_KBUS_SLAVES - 1 : 0] decode_finish;
  logic           [C_NUM_XBAR_OUTPUTS - 1 : 0] decode_request;
  logic           [ C_XBAR_ADDR_WIDTH - 1 : 0] decode_address;

  // KBUS slaves - Crossbar
  logic                                        slave2xbar_req          [ G_NUM_KBUS_SLAVES];
  logic                                        slave2xbar_gnt          [ G_NUM_KBUS_SLAVES];
  logic           [                    31 : 0] slave2xbar_rdata        [ G_NUM_KBUS_SLAVES];
  logic           [ C_XBAR_ADDR_WIDTH - 1 : 0] slave2xbar_addr         [ G_NUM_KBUS_SLAVES];
  logic                                        slave2xbar_error        [ G_NUM_KBUS_SLAVES];

  // Slave access request array
  logic           [C_NUM_XBAR_OUTPUTS - 1 : 0] request                 [ G_NUM_KBUS_SLAVES];
  logic           [C_NUM_XBAR_OUTPUTS - 1 : 0] master_granted;

  // Crossbar - DMI/PUF/DEBUG masters
  logic                                        xbar2master_req         [C_NUM_XBAR_OUTPUTS];
  logic                                        xbar2master_gnt         [C_NUM_XBAR_OUTPUTS];
  logic           [                     7 : 0] xbar2master_offset      [C_NUM_XBAR_OUTPUTS];
  logic           [                    31 : 0] xbar2master_wdata       [C_NUM_XBAR_OUTPUTS];
  logic           [                    31 : 0] xbar2master_rdata       [C_NUM_XBAR_OUTPUTS];
  logic           [                     3 : 0] xbar2master_opcode      [C_NUM_XBAR_OUTPUTS];
  logic           [ C_XBAR_ADDR_WIDTH - 1 : 0] xbar2master_addr        [C_NUM_XBAR_OUTPUTS];
  logic                                        xbar2master_error       [C_NUM_XBAR_OUTPUTS];

  // bitflit error
  logic                                        bit_flip_err_controller;

  //////////////////////////////////////////////////////////////////////////////////////////
  // AHB splitter (Config Memory, Register Map)
  ///////////////////////////////////////////////////////////////////////////////////////////

  kdb_ahb_splitter #(
    .G_NUM_CONFIG_MEM_ENTRIES(G_NUM_CONFIG_MEM_ENTRIES)
  )i_kdb_ahb_splitter (
      .clk_sys       (clk_sys),
      .rst           (rst),
      // master
      .hsel          (ahb_hsel),
      .haddr         (ahb_haddr),
      .hready        (ahb_hready),
      .hrdata        (ahb_hrdata),
      // slaves
      .hsel_reg_map  (ahb_hsel_reg_map),
      .hready_reg_map(ahb_hready_reg_map),
      .hrdata_reg_map(ahb_hrdata_reg_map),
      .hsel_cmem     (ahb_hsel_cmem),
      .hready_cmem   (ahb_hready_cmem),
      .hrdata_cmem   (ahb_hrdata_cmem)
  );

  //////////////////////////////////////////////////////////////////////////////////////////
  // Register Map
  ///////////////////////////////////////////////////////////////////////////////////////////

  kdb_reg_map #(
      .G_LOCK_KEY(G_LOCK_KEY)
  ) i_kdb_reg_map (
      .clk_sys               (clk_sys),
      .rst                   (rst),
      // Testability/Locking
      .kdb_rev_code          (rev_code),
      .scan_mode             (scan_mode),
      .lock_bus              (lock_bus),
      // AHB
      .ahb_hsel              (ahb_hsel_reg_map),
      .ahb_hwrite            (ahb_hwrite),
      .ahb_haddr             (ahb_haddr),
      .ahb_hsize             (ahb_hsize),
      .ahb_hwdata            (ahb_hwdata),
      .ahb_htrans            (ahb_htrans),
      .ahb_hready_in         (ahb_hready_in),
      .ahb_hready            (ahb_hready_reg_map),
      .ahb_hrdata            (ahb_hrdata_reg_map),
      // Registers
      .config_mode_debug     (config_mode_debug),
      .config_mode_normal    (config_mode_normal),
      .config_dbgwt          (config_dbgwt),
      .status_mem_map_err_set(status_mem_map_err_set),
      .status_ktype_err_set  (status_ktype_err_set),
      .status_deadlock_set   (status_deadlock_set),
      .status_act_ktype      (status_act_ktype),
      // from/to DEBUG master
      .status_dtrpnd_set     (status_dtrpnd_set),
      .status_dtrpnd         (status_dtrpnd),
      .debug_key_val         (debug_key_val),
      .debug_error_flag_val  (debug_error_flag_val),
      .int_kdb               (int_kdb)
  );


  ///////////////////////////////////////////////////////////////////////////////////////////
  // Controller
  ///////////////////////////////////////////////////////////////////////////////////////////

  kdb_controller #(
      .G_NUM_KBUS_SLAVES       (G_NUM_KBUS_SLAVES),
      .G_NUM_DMI_MASTERS       (G_NUM_DMI_MASTERS),
      .G_NUM_CONFIG_MEM_ENTRIES(G_NUM_CONFIG_MEM_ENTRIES),
      .G_DMI_LOW_ADDRESSES     (G_DMI_LOW_ADDRESSES),
      .G_DMI_ADDRESSES_MASK    (G_DMI_ADDRESSES_MASK)
  ) i_kdb_controller (
      .clk_sys_stealed        (clk_sys_stealed),
      .rst                    (rst),
      // Configuration Memory
      .cmem_match             (cmem_match),
      .cmem_data              (cmem_data),
      .cmem_req               (cmem_req),
      // KBUS slaves
      .decode_start           (decode_start),
      .decode_finish          (decode_finish),
      .decode_request         (decode_request),
      .decode_address         (decode_address),
      // KBUS inputs
      .kbus_type              (kbus_type),
      .kbus_slot              (kbus_slot),
      .kbus_offset            (kbus_offset),
      // from Crossbar
      .master_granted          (master_granted),
      // Register Map
      .config_mode_debug      (config_mode_debug),
      .config_mode_normal     (config_mode_normal),
      .status_ktype_err_set   (status_ktype_err_set),
      .status_mem_map_err_set (status_mem_map_err_set),
      .status_deadlock_set    (status_deadlock_set),
      .status_act_ktype       (status_act_ktype),
      .bit_flip_err_controller(bit_flip_err_controller)
  );

  ///////////////////////////////////////////////////////////////////////////////////////////
  // Configuration Memory
  ///////////////////////////////////////////////////////////////////////////////////////////

  kdb_cmem #(
      .G_NUM_CONFIG_MEM_ENTRIES(G_NUM_CONFIG_MEM_ENTRIES)
  ) i_kdb_cmem (
      .clk_sys         (clk_sys),
      .rst             (rst),
      // AHB
      .ahb_hsel_cmem   (ahb_hsel_cmem),
      .ahb_hwrite      (ahb_hwrite),
      .ahb_haddr       (ahb_haddr[11 : 0]),
      .ahb_hwdata      (ahb_hwdata),
      .ahb_hready_cmem (ahb_hready_cmem),
      .ahb_hrdata      (ahb_hrdata_cmem),
      // Controller
      .status_act_ktype(status_act_ktype),
      .cmem_req        (cmem_req),
      .cmem_match      (cmem_match),
      .cmem_data       (cmem_data)
  );

  ///////////////////////////////////////////////////////////////////////////////////////////
  // KBUS slaves
  ///////////////////////////////////////////////////////////////////////////////////////////

  generate
    genvar i;
    for (i = 0; i < G_NUM_KBUS_SLAVES; i++) begin

      kdb_kbus_slave #(
          .G_NUM_MASTERS(C_NUM_XBAR_OUTPUTS)
      ) i_kdb_kbus_slave (
          .clk_sys_stealed(clk_sys_stealed),
          .rst            (rst),
          // Request Controller to decode the slave
          .decode_start   (decode_start[i]),
          .decode_finish  (decode_finish[i]),
          .decode_request (decode_request),
          .decode_address (decode_address),
          // KBUS
          .kbus_req       (kbus_req[i]),
          .kbus_gnt       (kbus_gnt[i]),
          .kbus_rdata     (kbus_rdata[i]),
          .kbus_error     (kbus_error[i]),
          // Crossbar
          .request        (request[i]),
          .xbar_req       (slave2xbar_req[i]),
          .xbar_gnt       (slave2xbar_gnt[i]),
          .xbar_rdata     (slave2xbar_rdata[i]),
          .xbar_addr      (slave2xbar_addr[i]),
          .xbar_error     (slave2xbar_error[i]),
          // Other
          .rubbish        (rubbish)
      );

    end
  endgenerate

  ///////////////////////////////////////////////////////////////////////////////////////////
  // Crossbar
  ///////////////////////////////////////////////////////////////////////////////////////////

  kdb_crossbar #(
      .G_NUM_SLAVES  (G_NUM_KBUS_SLAVES),
      .G_NUM_MASTERS (C_NUM_XBAR_OUTPUTS),
      .G_ADDR_WIDTH (32)
  ) i_kdb_crossbar (
      .clk_sys_stealed(clk_sys_stealed),
      .rst            (rst),
      // request/granted
      .request        (request),
      .master_granted  (master_granted),
      // KBUS slaves
      .s_req          (slave2xbar_req),
      .s_gnt          (slave2xbar_gnt),
      .s_offset       (kbus_offset),
      .s_wdata        (kbus_wdata),
      .s_rdata        (slave2xbar_rdata),
      .s_opcode       (kbus_opcode),
      .s_addr         (slave2xbar_addr),
      .s_error        (slave2xbar_error),
      // DMI/PUF/DEBUG masters
      .m_req          (xbar2master_req),
      .m_gnt          (xbar2master_gnt),
      .m_offset       (xbar2master_offset),
      .m_wdata        (xbar2master_wdata),
      .m_rdata        (xbar2master_rdata),
      .m_opcode       (xbar2master_opcode),
      .m_addr         (xbar2master_addr),
      .m_error        (xbar2master_error)
  );

  ///////////////////////////////////////////////////////////////////////////////////////////
  // DMI masters
  ///////////////////////////////////////////////////////////////////////////////////////////

  generate
    genvar iDMI;
    for (iDMI = 0; iDMI < G_NUM_DMI_MASTERS; iDMI++) begin

      localparam int iXBAR = iDMI + C_DMI_BASE_MASTER_IDX;

      kdb_dmi_master #(
          .G_DMI_ADDR_WIDTH(G_DMI_ADDR_WIDTH)
      ) i_kdb_dmi_master (
          .clk_sys_stealed(clk_sys_stealed),
          .rst            (rst),
          // XBAR
          .xbar_req       (xbar2master_req[iXBAR]),
          .xbar_gnt       (xbar2master_gnt[iXBAR]),
          .xbar_wdata     (xbar2master_wdata[iXBAR]),
          .xbar_rdata     (xbar2master_rdata[iXBAR]),
          .xbar_addr      (xbar2master_addr[iXBAR]),
          .xbar_opcode    (xbar2master_opcode[iXBAR]),
          .xbar_error     (xbar2master_error[iXBAR]),
          // DMI output
          .dmi_req        (dmi_req[iDMI]),
          .dmi_gnt        (dmi_gnt[iDMI]),
          .dmi_wdata      (dmi_wdata[iDMI]),
          .dmi_rdata      (dmi_rdata[iDMI]),
          .dmi_address    (dmi_address[iDMI]),
          .dmi_opcode     (dmi_opcode[iDMI]),
          .dmi_error      (dmi_error[iDMI]),
          // Other
          .rubbish        (rubbish)
      );
    end
  endgenerate

  ///////////////////////////////////////////////////////////////////////////////////////////
  // PUF master
  ///////////////////////////////////////////////////////////////////////////////////////////

  kdb_puf_master i_kdb_puf_master (
      .clk_sys_stealed(clk_sys_stealed),
      .rst            (rst),
      // XBAR
      .xbar_req       (xbar2master_req[C_PUF_MASTER_IDX]),
      .xbar_gnt       (xbar2master_gnt[C_PUF_MASTER_IDX]),
      .xbar_offset    (xbar2master_offset[C_PUF_MASTER_IDX]),
      .xbar_challenge (xbar2master_addr[C_PUF_MASTER_IDX]),
      .xbar_rdata     (xbar2master_rdata[C_PUF_MASTER_IDX]),
      .xbar_error     (xbar2master_error[C_PUF_MASTER_IDX]),
      // OUTPUT
      .puf_req        (puf_req),
      .puf_gnt        (puf_gnt),
      .puf_challenge  (puf_challenge),
      .puf_data       (puf_data)
  );

  ///////////////////////////////////////////////////////////////////////////////////////////
  // DEBUG master
  ///////////////////////////////////////////////////////////////////////////////////////////

  assign xbar2master_rdata[C_DEBUG_MASTER_IDX] = debug_key_val;
  assign xbar2master_error[C_DEBUG_MASTER_IDX] = debug_error_flag_val;

  kdb_debug_master i_kdb_debug_master (
      .clk_sys_stealed  (clk_sys_stealed),
      .rst              (rst),
      .config_dbgwt     (config_dbgwt),
      .status_dtrpnd    (status_dtrpnd),
      .status_dtrpnd_set(status_dtrpnd_set),
      .xbar_req         (xbar2master_req[C_DEBUG_MASTER_IDX]),
      .xbar_gnt         (xbar2master_gnt[C_DEBUG_MASTER_IDX])
  );

  ///////////////////////////////////////////////////////////////////////////////////////////
  // ERROR master
  ///////////////////////////////////////////////////////////////////////////////////////////

  kdb_error_master i_kdb_error_master (
      .clk_sys_stealed(clk_sys_stealed),
      .rst            (rst),
      .xbar_req       (xbar2master_req[C_ERROR_MASTER_IDX]),
      .xbar_gnt       (xbar2master_gnt[C_ERROR_MASTER_IDX]),
      .xbar_rdata     (xbar2master_rdata[C_ERROR_MASTER_IDX]),
      .xbar_error     (xbar2master_error[C_ERROR_MASTER_IDX])
  );

  ///////////////////////////////////////////////////////////////////////////////////////////
  // Output assignment
  ///////////////////////////////////////////////////////////////////////////////////////////

  assign bit_flip_err = bit_flip_err_controller;

endmodule
