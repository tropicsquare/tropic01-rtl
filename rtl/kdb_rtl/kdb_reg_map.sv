/***************************************************************************************************
* Key Distribution Block - Register Map
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_reg_map
  import kdb_pkg::*;
#(
    parameter logic [31 : 0] G_LOCK_KEY
) (
  ////////////////////////////////////////////////////////////////////
  // Clock and reset
  ////////////////////////////////////////////////////////////////////
  input  logic          clk_sys,
  input  logic          rst,
  ////////////////////////////////////////////////////////////////////
  // Testability/Locking
  ////////////////////////////////////////////////////////////////////
  input  logic [ 3 : 0] kdb_rev_code,
  input  logic          scan_mode,
  input  logic [31 : 0] lock_bus,
  ////////////////////////////////////////////////////////////////////
  // AHB bus
  ////////////////////////////////////////////////////////////////////
  input  logic          ahb_hsel,
  input  logic          ahb_hwrite,
  input  logic [15 : 0] ahb_haddr,
  input  logic [ 2 : 0] ahb_hsize,
  input  logic [31 : 0] ahb_hwdata,
  input  logic [ 1 : 0] ahb_htrans,
  input  logic          ahb_hready_in,
  output logic          ahb_hready,
  output logic [31 : 0] ahb_hrdata,
  ////////////////////////////////////////////////////////////////////
  // Configuration registeres (RO from HW)
  ////////////////////////////////////////////////////////////////////
  output logic          config_mode_debug,
  output logic          config_mode_normal,
  output logic          config_dbgwt,
  ////////////////////////////////////////////////////////////////////
  // from/to Controller
  ////////////////////////////////////////////////////////////////////
  input  logic          status_mem_map_err_set,
  input  logic          status_ktype_err_set,
  input  logic          status_deadlock_set,
  input  logic [ 7 : 0] status_act_ktype,
  ////////////////////////////////////////////////////////////////////
  // from/to Debug master
  ////////////////////////////////////////////////////////////////////
  input  logic          status_dtrpnd_set,
  output logic          status_dtrpnd,
  output logic [31 : 0] debug_key_val,
  output logic          debug_error_flag_val,
  ////////////////////////////////////////////////////////////////////
  // Interupt
  ////////////////////////////////////////////////////////////////////
  output logic          int_kdb
);

  logic       clk_sys_gated;
  logic       gclk_en;

  logic       lock_key_match;
  logic [1:0] config_mode;

  // Status reg out
  logic       status_mem_map_err;
  logic       status_ktype_err;
  logic       status_deadlock;

  // Error/Interupt
  logic       mem_map_err_int_en;
  logic       ktype_err_int_en;
  logic       dtrpnd_int_en;
  logic       deadlock_int_en;

  ////////////////////////////////////////////////////////////////////
  // Clock gater for jrdl_logic
  ////////////////////////////////////////////////////////////////////

  clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) i_clk_gate_latch_and_dft (
      .clk_in (clk_sys),
      .clk_en (gclk_en),
      .tst_en (scan_mode),
      .clk_out(clk_sys_gated)
  );

  ////////////////////////////////////////////////////////////////////
  // Register map
  ////////////////////////////////////////////////////////////////////

  kdb_pio i_kdb_pio (
      .uclk                                           (clk_sys),
      .gclk                                           (clk_sys_gated),
      .reset                                          (rst),
      .gclk_en                                        (gclk_en),
      .h2l_r_block_id_f_id_code_w                     (C_KDB_ID_CODE),
      .h2l_r_block_id_f_rev_code_w                    (kdb_rev_code),
      // AHB
      .ahb_hwdata                                     (ahb_hwdata),
      .ahb_hsel                                       (ahb_hsel),
      .ahb_hwrite                                     (ahb_hwrite),
      .ahb_haddr                                      (ahb_haddr[4:2]),
      .ahb_hsize                                      (ahb_hsize),
      .ahb_htrans                                     (ahb_htrans),
      .ahb_hready_in                                  (ahb_hready_in),
      .ahb_hready                                     (ahb_hready),
      .ahb_hrdata                                     (ahb_hrdata),
      // STATUS regicter ifc
      .h2l_r_status_f_mem_map_err_hwset               (status_mem_map_err_set),
      .h2l_r_status_f_mem_map_err_hwclr               (1'b0),
      .h2l_r_status_f_ktype_err_hwset                 (status_ktype_err_set),
      .h2l_r_status_f_ktype_err_hwclr                 (1'b0),
      .h2l_r_status_f_dtrpnd_hwset                    (status_dtrpnd_set),
      .h2l_r_status_f_dtrpnd_hwclr                    (1'b0),
      .h2l_r_status_f_deadlock_hwset                  (status_deadlock_set),
      .h2l_r_status_f_deadlock_hwclr                  (1'b0),
      .h2l_r_status_f_act_ktype_w                     (status_act_ktype),
      .l2h_r_status_f_mem_map_err_r                   (status_mem_map_err),
      .l2h_r_status_f_ktype_err_r                     (status_ktype_err),
      .l2h_r_status_f_dtrpnd_r                        (status_dtrpnd),
      .l2h_r_status_f_deadlock_r                      (status_deadlock),
      // CONFIG register
      .l2h_r_config_f_mode_r                          (config_mode),
      .l2h_r_config_f_dbgwt_r                         (config_dbgwt),
      // INT_EN register
      .l2h_r_int_en_f_mem_map_err_int_en_r            (mem_map_err_int_en),
      .l2h_r_int_en_f_ktype_err_int_en_r              (ktype_err_int_en),
      .l2h_r_int_en_f_dtrpnd_int_en_r                 (dtrpnd_int_en),
      .l2h_r_int_en_f_deadlock_int_en_r               (deadlock_int_en),
      // DEBUG register
      .l2h_r_debug_key_f_debug_key_val_r              (debug_key_val),
      .l2h_r_debug_error_flag_f_debug_error_flag_val_r(debug_error_flag_val)
  );

  // Mode
  assign lock_key_match = G_LOCK_KEY == lock_bus;
  assign config_mode_normal = (config_mode == 2'b10) || 
                             ((config_mode == 2'b01) && ~lock_key_match);
  assign config_mode_debug  = (config_mode == 2'b01) && lock_key_match;

  // Interupt
  assign int_kdb = (status_mem_map_err & mem_map_err_int_en) |
                   (status_ktype_err   & ktype_err_int_en)   |
                   (status_dtrpnd      & dtrpnd_int_en)      |
                   (status_deadlock    & deadlock_int_en);

endmodule
