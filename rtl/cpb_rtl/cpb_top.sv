/***************************************************************************************************
* Command Processing Block - Top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

/*
Command Processing Block (CPB) checks User Access Privileges of L3 Command packet
and stores L3 Command packet/Result packet in a Mailbox.
Mailbox has two separate parts:
    Command Buffer - Holds L3 Command packet.
    Result Buffer  - Holds L3 Result packet.
*/

module cpb_top
  import cpb_pkg::*;
#(
    parameter int G_NUM_COIS = 3,  // number of COI interfaces.
    parameter int G_MBOX_CMD_DEPTH = 36,  // depth of Command Buffer (number of 32-bit words)
    parameter int G_MBOX_RES_DEPTH = 32,  // depth of Result  Buffer (number of 32-bit words)
    parameter int G_COI_ADDR_WIDTH = 8,  // address width of COI interface (byte addressable)
    parameter int G_NUM_DESCRIPTORS = 40,  // depth of Privilige Check Descriptor memory
    parameter logic [31 : 0] G_LOCK_KEY = 32'h1234567
    //
`ifdef TS_MBIST,
    //address width of MBIST interface
    localparam P_MBIST_ADDR_WIDTH = G_MBOX_CMD_DEPTH > G_MBOX_RES_DEPTH ?
      (G_NUM_DESCRIPTORS > G_MBOX_CMD_DEPTH ? $clog2(
        G_NUM_DESCRIPTORS
    ) : $clog2(
        G_MBOX_CMD_DEPTH
    )) : (G_NUM_DESCRIPTORS > G_MBOX_RES_DEPTH ? $clog2(
        G_NUM_DESCRIPTORS
    ) : $clog2(
        G_MBOX_RES_DEPTH
    ))
`endif
) (
  ////////////////////////////////////////////////////////////////////
  // Clock and reset
  ////////////////////////////////////////////////////////////////////
  input  logic                            clk_sys,
  input  logic                            clk_sys_stealed,
  input  logic                            rst,
  ////////////////////////////////////////////////////////////////////
  // AHB Bus
  ////////////////////////////////////////////////////////////////////
  input  logic                            hsel,
  input  logic                            hwrite,
  input  logic [                  15 : 0] haddr,
  input  logic [                   2 : 0] hsize,
  input  logic [                  31 : 0] hwdata,
  input  logic [                   1 : 0] htrans,
  input  logic                            hready_in,
  output logic                            hready,
  output logic [                  31 : 0] hrdata,
  ////////////////////////////////////////////////////////////////////
  // CII
  ////////////////////////////////////////////////////////////////////
  input  logic                            cii_req,
  output logic                            cii_gnt,
  input  logic                            cii_write,
  input  logic [                   3 : 0] cii_address,
  input  logic [                  31 : 0] cii_wdata,
  output logic [                  31 : 0] cii_rdata,
  ////////////////////////////////////////////////////////////////////
  // COI
  ////////////////////////////////////////////////////////////////////
  input  logic                            coi_req        [G_NUM_COIS],
  output logic                            coi_gnt        [G_NUM_COIS],
  input  logic                            coi_write      [G_NUM_COIS],
  input  logic [  G_COI_ADDR_WIDTH-1 : 0] coi_address    [G_NUM_COIS],
  input  logic [                  31 : 0] coi_wdata      [G_NUM_COIS],
  output logic [                  31 : 0] coi_rdata      [G_NUM_COIS],
  //
`ifdef TS_MBIST
  ////////////////////////////////////////////////////////////////////
  // MBIST
  ////////////////////////////////////////////////////////////////////
  input  logic                            mbist_en       [         3],
  input  logic                            mbist_clk      [         3],
  input  logic                            mbist_cs       [         3],
  input  logic                            mbist_write,
  input  logic [P_MBIST_ADDR_WIDTH-1 : 0] mbist_addr,
  input  logic [                  31 : 0] mbist_wdata,
  output logic [                  31 : 0] mbist_rdata    [         3],
`endif
  //
  ////////////////////////////////////////////////////////////////////
  // Interrupts
  ////////////////////////////////////////////////////////////////////
  output logic                            int_cpb_pcd,
  output logic                            int_cpb_cna,
  ////////////////////////////////////////////////////////////////////
  // Others
  ////////////////////////////////////////////////////////////////////
  input  logic                            scan_mode,
  input  logic [                   3 : 0] cpb_rev_code,
  input  logic [                  31 : 0] lock_bus,
  input  logic [                  31 : 0] random_seed,
  output logic                            bit_flip_err
);

  localparam int C_BAHB_ADDR_WIDTH = 16;

  ////////////////////////////////////////////////////////////////////
  // Internal wires
  ////////////////////////////////////////////////////////////////////

  // Configuration from regmap
  logic                                   config_epck;
  logic         [                 15 : 0] pointers_cmd_ptr;
  logic         [                 15 : 0] pointers_res_ptr;
  logic         [                  7 : 0] codes_unauthorized;
  logic                                   debug_enable;

  // STATUS register
  logic                                   status_pcr_ce;
  T_STATUS_PCR                            status_pcr_d;  // new state (from DATAPATH)
  T_STATUS_REG                            status_reg;

  // PCR_RES register
  T_PCR_RES_REG                           pcr_res_d;  // new state (from DATAPATH)
  T_PCR_RES_REG                           pcr_res;  // registered state

  // CII_COUNTERS
  logic         [                 15 : 0] cii_counters_write_cnt;
  logic         [                 15 : 0] cii_counters_read_cnt;

  // control from CONTROLLER to DATAPATH
  logic                                   pcheck_ongoing;
  logic                                   dmem_read;
  logic                                   dmem_addr_clear;
  logic                                   dmem_addr_incr;
  logic                                   shift_cnt_load;
  logic                                   shift_cnt_decr;
  logic                                   cmd_val_load;
  logic                                   cmd_val_shift;

  // from CII Handshake controller do DATAPATH
  logic                                   cmd_buffer_write;
  logic                                   res_buffer_read_data;
  logic                                   res_buffer_read_rua;
  logic                                   res_buffer_read_zero;
  logic                                   res_buffer_read_rand;

  // from COI Handshake controller do DATAPATH
  logic                                   cmd_buffer_read_data                                            [G_NUM_COIS];
  logic                                   cmd_buffer_read_zero                                            [G_NUM_COIS];
  logic                                   cmd_buffer_read_rand                                            [G_NUM_COIS];
  logic                                   res_buffer_write                                                [G_NUM_COIS];

  // control from CONTROLLER to REGISTER MAP
  logic                                   status_pcd_set;  // set STATUS[PCD] when Privilege check is done
  logic                                   status_cna_eval;
  logic                                   status_pcr_clear;
  logic                                   status_pcr_eval;  // evaluate new STATUS[PCR] value
  logic                                   status_rua_eval;  // evaluate new STATUS[RUA] value
  logic                                   status_rua_clear;
  logic                                   status_sec_clear;
  logic                                   status_sec_eval;  // evaluate new STATUS[SEC] value

  // Status signals from DATAPATH to CONTROLLER
  logic                                   dmem_addr_last;
  logic                                   shift_cnt_zero;

  // Status signals from DATAPATH to REGISTER MAP
  logic                                   dmem_sec;

  // AHB wires
  logic                                   hsel_reg_map;
  logic                                   hsel_bridge;
  logic                                   hready_reg_map;
  logic                                   hready_bridge;
  logic         [                 31 : 0] hrdata_reg_map;
  logic         [                 31 : 0] hrdata_bridge;

  // Bridged AHB to memories (Descriptot Memory, Command/Result Buffers)
  logic                                   bahb_read_dmem;
  logic                                   bahb_read_cmd_buffer;
  logic                                   bahb_read_res_buffer;
  logic                                   bahb_write_dmem;
  logic                                   bahb_write_cmd_buffer;
  logic                                   bahb_write_res_buffer;
  logic                                   bahb_ready_dmem;
  logic                                   bahb_ready_cmd_buffer;
  logic                                   bahb_ready_res_buffer;

  logic         [C_BAHB_ADDR_WIDTH-1 : 0] bahb_address;
  logic         [                 31 : 0] bahb_wdata;
  logic         [                 31 : 0] bahb_rdata_dmem;
  logic         [                 31 : 0] bahb_rdata_cmd_buffer;
  logic         [                 31 : 0] bahb_rdatra_res_buffer;

  // Bit flip errors
  logic                                   bit_flip_err_ahb_bridge;
  logic                                   bit_flip_err_reg_map;
  logic                                   bit_flip_err_controller;

  ////////////////////////////////////////////////////////////////////
  // AHB Splitter
  ////////////////////////////////////////////////////////////////////

  cpb_ahb_splitter i_cpb_ahb_splitter (
      .clk_sys       (clk_sys),
      .rst           (rst),
      // AHB Bus Master
      .hsel          (hsel),
      .haddr         (haddr),
      .hready        (hready),
      .hrdata        (hrdata),
      // AHB to REGISTER MAP
      .hsel_reg_map  (hsel_reg_map),
      .hready_reg_map(hready_reg_map),
      .hrdata_reg_map(hrdata_reg_map),
      // AHB to MEMORY BRIDGE
      .hsel_bridge   (hsel_bridge),
      .hready_bridge (hready_bridge),
      .hrdata_bridge (hrdata_bridge)
  );

  ////////////////////////////////////////////////////////////////////
  // AHB Bridge
  ////////////////////////////////////////////////////////////////////

  cpb_ahb_bridge i_cpb_ahb_bridge (
      .clk_sys              (clk_sys),
      .clk_sys_stealed      (clk_sys_stealed),
      .rst                  (rst),
      // from REGISTER MAP
      .status_pcd           (status_reg.pcd),
      .pcr_res_coi_id       (pcr_res.coi_id),
      .debug_enable         (debug_enable),
      // AHB Bus
      .hsel_bridge          (hsel_bridge),
      .hwrite               (hwrite),
      .haddr                (haddr),
      .hsize                (hsize),
      .hready_in            (hready_in),
      .hready               (hready_bridge),
      .hwdata               (hwdata),
      .hrdata               (hrdata_bridge),
      // Bridge interface to CPB memories
      .bahb_read_dmem       (bahb_read_dmem),
      .bahb_read_cmd_buffer (bahb_read_cmd_buffer),
      .bahb_read_res_buffer (bahb_read_res_buffer),
      .bahb_write_dmem      (bahb_write_dmem),
      .bahb_write_cmd_buffer(bahb_write_cmd_buffer),
      .bahb_write_res_buffer(bahb_write_res_buffer),
      .bahb_ready_dmem      (bahb_ready_dmem),
      .bahb_ready_cmd_buffer(bahb_ready_cmd_buffer),
      .bahb_ready_res_buffer(bahb_ready_res_buffer),
      .bahb_address         (bahb_address),
      .bahb_wdata           (bahb_wdata),
      .bahb_rdata_dmem      (bahb_rdata_dmem),
      .bahb_rdata_cmd_buffer(bahb_rdata_cmd_buffer),
      .bahb_rdata_res_buffer(bahb_rdatra_res_buffer),
      // Others
      .bit_flip_err         (bit_flip_err_ahb_bridge),
      .lock_bus             (lock_bus)
  );

  ////////////////////////////////////////////////////////////////////
  // REGISTER MAP
  ////////////////////////////////////////////////////////////////////

  cpb_reg_map #(
      .G_LOCK_KEY(G_LOCK_KEY)
  ) i_cpb_reg_map (
      // Clock and reset
      .clk_sys               (clk_sys),
      .rst                   (rst),
      // Testability
      .cpb_rev_code          (cpb_rev_code),
      .scan_mode             (scan_mode),
      .lock_bus              (lock_bus),
      // AHB
      .ahb_hsel              (hsel_reg_map),
      .ahb_hwrite            (hwrite),
      .ahb_haddr             (haddr),
      .ahb_hsize             (hsize),
      .ahb_hwdata            (hwdata),
      .ahb_htrans            (htrans),
      .ahb_hready_in         (hready_in),
      .ahb_hready            (hready_reg_map),
      .ahb_hrdata            (hrdata_reg_map),
      // Configuration
      .config_epck           (config_epck),
      .pointers_cmd_ptr      (pointers_cmd_ptr),
      .pointers_res_ptr      (pointers_res_ptr),
      .codes_unauthorized    (codes_unauthorized),
      .debug_enable          (debug_enable),
      // STATUR register
      .status_reg            (status_reg),
      // PCR_RES register
      .pcr_res               (pcr_res),
      // CII_COUNTERS
      .cii_counters_write_cnt(cii_counters_write_cnt),
      .cii_counters_read_cnt (cii_counters_read_cnt),
      // Next state from DATAPATH
      .dmem_sec              (dmem_sec),
      .status_pcr_d          (status_pcr_d),
      .status_pcr_ce         (status_pcr_ce),
      .pcr_res_d             (pcr_res_d),
      // Control signals from CONTROLLER
      .status_pcd_set        (status_pcd_set),
      .status_cna_eval       (status_cna_eval),
      .status_rua_eval       (status_rua_eval),
      .status_rua_clear      (status_rua_clear),
      .status_sec_clear      (status_sec_clear),
      .status_sec_eval       (status_sec_eval),
      // Interupt and error outputs
      .int_cpb_pcd           (int_cpb_pcd),
      .int_cpb_cna           (int_cpb_cna),
      .bit_flip_err          (bit_flip_err_reg_map)
  );

  ////////////////////////////////////////////////////////////////////
  // CONTROLLER
  ////////////////////////////////////////////////////////////////////

  cpb_controller #(
      .G_NUM_COIS(G_NUM_COIS)
  ) i_cpb_controller (
      .clk_sys_stealed       (clk_sys_stealed),
      .rst                   (rst),
      // CII interface (control signals)
      .cii_req               (cii_req),
      .cii_gnt               (cii_gnt),
      .cii_write             (cii_write),
      // COI interface (control signals)
      .coi_req               (coi_req),
      .coi_gnt               (coi_gnt),
      .coi_write             (coi_write),
      // from REGISTER MAP
      .config_epck           (config_epck),
      .status_reg            (status_reg),
      .pcr_res_reg           (pcr_res),
      .debug_enable          (debug_enable),
      // Control signal outputs to DATAPATH
      .pcheck_ongoing        (pcheck_ongoing),
      .dmem_read             (dmem_read),
      .dmem_addr_clear       (dmem_addr_clear),
      .dmem_addr_incr        (dmem_addr_incr),
      .shift_cnt_load        (shift_cnt_load),
      .shift_cnt_decr        (shift_cnt_decr),
      .cmd_val_load          (cmd_val_load),
      .cmd_val_shift         (cmd_val_shift),
      .cmd_buffer_write      (cmd_buffer_write),
      .cmd_buffer_read_data  (cmd_buffer_read_data),
      .cmd_buffer_read_zero  (cmd_buffer_read_zero),
      .cmd_buffer_read_rand  (cmd_buffer_read_rand),
      .res_buffer_write      (res_buffer_write),
      .res_buffer_read_data  (res_buffer_read_data),
      .res_buffer_read_rua   (res_buffer_read_rua),
      .res_buffer_read_zero  (res_buffer_read_zero),
      .res_buffer_read_rand  (res_buffer_read_rand),
      // Control signals output to REGISTER MAP
      .status_pcd_set        (status_pcd_set),
      .status_cna_eval       (status_cna_eval),
      .status_pcr_clear      (status_pcr_clear),
      .status_pcr_eval       (status_pcr_eval),
      .status_rua_clear      (status_rua_clear),
      .status_rua_eval       (status_rua_eval),
      .status_sec_clear      (status_sec_clear),
      .status_sec_eval       (status_sec_eval),
      .cii_counters_write_cnt(cii_counters_write_cnt),
      .cii_counters_read_cnt (cii_counters_read_cnt),
      // state from DATAPATH
      .dmem_addr_last        (dmem_addr_last),
      .shift_cnt_zero        (shift_cnt_zero),
      // error
      .bit_flip_err          (bit_flip_err_controller)
  );

  ////////////////////////////////////////////////////////////////////
  // DATAPATH
  ////////////////////////////////////////////////////////////////////

  cpb_datapath #(
      .G_NUM_COIS        (G_NUM_COIS),
      .G_COI_ADDR_WIDTH  (G_COI_ADDR_WIDTH),
      .G_NUM_DESCRIPTORS (G_NUM_DESCRIPTORS),
      .G_MBOX_CMD_DEPTH  (G_MBOX_CMD_DEPTH),
      .G_MBOX_RES_DEPTH  (G_MBOX_RES_DEPTH),
      .G_BAHB_ADDR_WIDTH (C_BAHB_ADDR_WIDTH)
`ifdef TS_MBIST,
      .G_MBIST_ADDR_WIDTH(P_MBIST_ADDR_WIDTH)
`endif
  ) i_cpb_datapath (
      .clk_sys_stealed       (clk_sys_stealed),
      .rst                   (rst),
      .scan_mode             (scan_mode),
      // CII
      .cii_address           (cii_address),
      .cii_wdata             (cii_wdata),
      .cii_rdata             (cii_rdata),
      // COI
      .coi_address           (coi_address),
      .coi_wdata             (coi_wdata),
      .coi_rdata             (coi_rdata),
      // from REGISTER MAP
      .codes_unauthorized    (codes_unauthorized),
      .pointers_cmd_ptr      (pointers_cmd_ptr),
      .pointers_res_ptr      (pointers_res_ptr),
      .status_reg            (status_reg),
      // Control signals from CONTROLLER
      .pcheck_ongoing        (pcheck_ongoing),
      .dmem_read             (dmem_read),
      .dmem_addr_clear       (dmem_addr_clear),
      .dmem_addr_incr        (dmem_addr_incr),
      .shift_cnt_load        (shift_cnt_load),
      .shift_cnt_decr        (shift_cnt_decr),
      .cmd_val_load          (cmd_val_load),
      .cmd_val_shift         (cmd_val_shift),
      .status_pcr_clear      (status_pcr_clear),
      .status_pcr_eval       (status_pcr_eval),
      .cmd_buffer_write      (cmd_buffer_write),
      .cmd_buffer_read_data  (cmd_buffer_read_data),
      .cmd_buffer_read_zero  (cmd_buffer_read_zero),
      .cmd_buffer_read_rand  (cmd_buffer_read_rand),
      .res_buffer_write      (res_buffer_write),
      .res_buffer_read_data  (res_buffer_read_data),
      .res_buffer_read_rua   (res_buffer_read_rua),
      .res_buffer_read_zero  (res_buffer_read_zero),
      .res_buffer_read_rand  (res_buffer_read_rand),
      // state to CONTROLLER
      .dmem_addr_last        (dmem_addr_last),
      .shift_cnt_zero        (shift_cnt_zero),
      // current state to REGISTER MAP
      .dmem_sec              (dmem_sec),
      .pcr_res_d             (pcr_res_d),
      .status_pcr_ce         (status_pcr_ce),
      .status_pcr_d          (status_pcr_d),
      // Bridged interface from AHB
      .bahb_read_dmem        (bahb_read_dmem),
      .bahb_read_cmd_buffer  (bahb_read_cmd_buffer),
      .bahb_read_res_buffer  (bahb_read_res_buffer),
      .bahb_write_dmem       (bahb_write_dmem),
      .bahb_write_cmd_buffer (bahb_write_cmd_buffer),
      .bahb_write_res_buffer (bahb_write_res_buffer),
      .bahb_ready_dmem       (bahb_ready_dmem),
      .bahb_ready_cmd_buffer (bahb_ready_cmd_buffer),
      .bahb_ready_res_buffer (bahb_ready_res_buffer),
      .bahb_address          (bahb_address),
      .bahb_wdata            (bahb_wdata),
      .bahb_rdata_dmem       (bahb_rdata_dmem),
      .bahb_rdata_cmd_buffer (bahb_rdata_cmd_buffer),
      .bahb_rdatra_res_buffer(bahb_rdatra_res_buffer),
      //
`ifdef TS_MBIST
      // MBIST
      .mbist_en              (mbist_en),
      .mbist_clk             (mbist_clk),
      .mbist_cs              (mbist_cs),
      .mbist_write           (mbist_write),
      .mbist_addr            (mbist_addr),
      .mbist_wdata           (mbist_wdata),
      .mbist_rdata           (mbist_rdata),
`endif
      // MISC
      .random_seed           (random_seed)
  );

  ////////////////////////////////////////////////////////////////////
  // Output assignment
  ////////////////////////////////////////////////////////////////////

  assign bit_flip_err = bit_flip_err_ahb_bridge | bit_flip_err_controller | bit_flip_err_reg_map;


  ////////////////////////////////////////////////////////////////////
  // ASSERTIONS
  ////////////////////////////////////////////////////////////////////

  // synthesis translate_off
  // synthesis translate_on

endmodule
