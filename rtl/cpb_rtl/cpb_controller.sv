/***************************************************************************************************
* Command Processing Block - CPB Controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_controller
  import cpb_pkg::*;
#(
    parameter int G_NUM_COIS
) (
  input  logic                  clk_sys_stealed,
  input  logic                  rst,
  ////////////////////////////////////////////////////////////////////
  // CII interface (control signals)
  ////////////////////////////////////////////////////////////////////
  input  logic                  cii_req,
  output logic                  cii_gnt,
  input  logic                  cii_write,
  ////////////////////////////////////////////////////////////////////
  // COI interface (control signals)
  ////////////////////////////////////////////////////////////////////
  input  logic                  coi_req               [G_NUM_COIS],
  output logic                  coi_gnt               [G_NUM_COIS],
  input  logic                  coi_write             [G_NUM_COIS],
  ////////////////////////////////////////////////////////////////////
  // from REGISTER MAP
  ////////////////////////////////////////////////////////////////////
  input  logic                  config_epck,
  input  T_STATUS_REG           status_reg,                          // registered state
  input  T_PCR_RES_REG          pcr_res_reg,
  input  logic                  debug_enable,
  ////////////////////////////////////////////////////////////////////
  // Control signal outputs to DATAPATH
  ////////////////////////////////////////////////////////////////////
  // Privilige Checker
  output logic                  pcheck_ongoing,
  //
  output logic                  dmem_read,
  output logic                  dmem_addr_clear,
  output logic                  dmem_addr_incr,
  //
  output logic                  shift_cnt_load,
  output logic                  shift_cnt_decr,
  //
  output logic                  cmd_val_load,
  output logic                  cmd_val_shift,
  // Command Buffer
  output logic                  cmd_buffer_write,
  output logic                  cmd_buffer_read_data  [G_NUM_COIS],
  output logic                  cmd_buffer_read_zero  [G_NUM_COIS],
  output logic                  cmd_buffer_read_rand  [G_NUM_COIS],
  // Result Buffer
  output logic                  res_buffer_write      [G_NUM_COIS],
  output logic                  res_buffer_read_data,
  output logic                  res_buffer_read_rua,
  output logic                  res_buffer_read_zero,
  output logic                  res_buffer_read_rand,
  ////////////////////////////////////////////////////////////////////
  // Control and status output to REGISTER MAP
  ////////////////////////////////////////////////////////////////////
  output logic                  status_pcd_set,                      // set STATUS[PCD] when Privilege check is done
  output logic                  status_cna_eval,
  //
  output logic                  status_pcr_clear,
  output logic                  status_pcr_eval,                     // evaluate new STATUS[PCR] value
  //
  output logic                  status_rua_clear,
  output logic                  status_rua_eval,                     // evaluate new STATUS[RUA] value
  //
  output logic                  status_sec_clear,
  output logic                  status_sec_eval,                     // evaluate new STATUS[SEC] value
  // CII counters
  output               [15 : 0] cii_counters_write_cnt,
  output               [15 : 0] cii_counters_read_cnt,
  ////////////////////////////////////////////////////////////////////
  // state from DATAPATH
  ////////////////////////////////////////////////////////////////////
  input  logic                  dmem_addr_last,
  input  logic                  shift_cnt_zero,
  ////////////////////////////////////////////////////////////////////
  // Error
  ////////////////////////////////////////////////////////////////////
  output logic                  bit_flip_err
);

  // Bit flip errors
  logic bit_flip_err_cii;
  logic bit_flip_err_coi;
  logic bit_flip_err_pcheck_ctrl;

  ////////////////////////////////////////////////////////////////////
  // CII HANDSHAKE
  ////////////////////////////////////////////////////////////////////

  cpb_cii_handshake i_cpb_cii_handshake (
      .clk_sys_stealed       (clk_sys_stealed),
      .rst                   (rst),
      // CII interface (only controll signals)
      .cii_req               (cii_req),
      .cii_gnt               (cii_gnt),
      .cii_write             (cii_write),
      // from Control and status registers
      .config_epck           (config_epck),
      .status_reg            (status_reg),
      // Control signals output
      .cmd_buffer_write      (cmd_buffer_write),
      .res_buffer_read_data  (res_buffer_read_data),
      .res_buffer_read_rua   (res_buffer_read_rua),
      .res_buffer_read_zero  (res_buffer_read_zero),
      .res_buffer_read_rand  (res_buffer_read_rand),
      .status_rua_clear      (status_rua_clear),
      // CII counters
      .cii_counters_write_cnt(cii_counters_write_cnt),
      .cii_counters_read_cnt (cii_counters_read_cnt),
      // Error
      .bit_flip_err          (bit_flip_err_cii)
  );

  ////////////////////////////////////////////////////////////////////
  // COI HANDSHAKE
  ////////////////////////////////////////////////////////////////////

  cpb_coi_handshake #(
      .G_NUM_COIS(G_NUM_COIS)
  ) i_cpb_coi_handshake (
      .clk_sys_stealed     (clk_sys_stealed),
      .rst                 (rst),
      // COI interface (only controll signals)
      .coi_req             (coi_req),
      .coi_gnt             (coi_gnt),
      .coi_write           (coi_write),
      // Control and status registers
      .config_epck         (config_epck),
      .status_reg          (status_reg),
      .pcr_res_reg         (pcr_res_reg),
      .debug_enable        (debug_enable),
      // Control signals output
      .res_buffer_write    (res_buffer_write),
      .cmd_buffer_read_data(cmd_buffer_read_data),
      .cmd_buffer_read_zero(cmd_buffer_read_zero),
      .cmd_buffer_read_rand(cmd_buffer_read_rand),
      // Error
      .bit_flip_err        (bit_flip_err_coi)
  );

  ////////////////////////////////////////////////////////////////////
  // PRIVILIGE CHECK CONTROLLER
  ////////////////////////////////////////////////////////////////////

  cpb_pcheck_ctrl i_cpb_pcheck_ctrl (
      .clk_sys_stealed (clk_sys_stealed),
      .rst             (rst),
      // CII interface (control signals)
      .cii_req         (cii_req),
      .cii_write       (cii_write),
      // from REGISTER MAP
      .config_epck     (config_epck),
      .status_reg      (status_reg),
      // Control signal outputs to DATAPATH
      .pcheck_ongoing  (pcheck_ongoing),
      .dmem_read       (dmem_read),
      .dmem_addr_clear (dmem_addr_clear),
      .dmem_addr_incr  (dmem_addr_incr),
      .shift_cnt_load  (shift_cnt_load),
      .shift_cnt_decr  (shift_cnt_decr),
      .cmd_val_load    (cmd_val_load),
      .cmd_val_shift   (cmd_val_shift),
      // Control signals output to REGISTER MAP
      .status_pcd_set  (status_pcd_set),
      .status_cna_eval (status_cna_eval),
      .status_pcr_clear(status_pcr_clear),
      .status_pcr_eval (status_pcr_eval),
      .status_rua_eval (status_rua_eval),
      .status_sec_clear(status_sec_clear),
      .status_sec_eval (status_sec_eval),
      // state from DATAPATH
      .dmem_addr_last  (dmem_addr_last),
      .shift_cnt_zero  (shift_cnt_zero),
      .bit_flip_err    (bit_flip_err_pcheck_ctrl)
  );

  ////////////////////////////////////////////////////////////////////
  // Output assignment
  ////////////////////////////////////////////////////////////////////

  assign bit_flip_err = bit_flip_err_cii | bit_flip_err_coi | bit_flip_err_pcheck_ctrl;

endmodule
