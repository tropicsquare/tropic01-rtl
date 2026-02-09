/***************************************************************************************************
* Command Processing Block - CPB COI handshake
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_coi_handshake
  import cpb_pkg::*;
#(
    parameter int G_NUM_COIS
) (
  input  logic         clk_sys_stealed,
  input  logic         rst,
  ////////////////////////////////////////////////////////////////////
  // COI interface (only controll signals)
  ////////////////////////////////////////////////////////////////////
  input  logic         coi_req             [G_NUM_COIS],
  output logic         coi_gnt             [G_NUM_COIS],
  input  logic         coi_write           [G_NUM_COIS],
  // Control and status registers
  input  logic         config_epck,
  input  T_STATUS_REG  status_reg,
  input  T_PCR_RES_REG pcr_res_reg,
  input  logic         debug_enable,
  ////////////////////////////////////////////////////////////////////
  // Contro signals to Command and Result buffers
  ////////////////////////////////////////////////////////////////////
  output logic         res_buffer_write    [G_NUM_COIS],
  output logic         cmd_buffer_read_data[G_NUM_COIS],
  output logic         cmd_buffer_read_zero[G_NUM_COIS],
  output logic         cmd_buffer_read_rand[G_NUM_COIS],
  ////////////////////////////////////////////////////////////////////
  // Error
  ////////////////////////////////////////////////////////////////////
  output logic         bit_flip_err
);

  logic                      coi_idx_ohot      [G_NUM_COIS];

  // bit flip error of COI FSM controller
  // packed array used to be able to use reduction OR operator
  logic [G_NUM_COIS - 1 : 0] bit_flip_err_vect;

  ////////////////////////////////////////////////////////////////////
  ////////////////////////////////////////////////////////////////////
  ////////////////////////////////////////////////////////////////////
  // GENERATE logic for all COI interfaces
  ////////////////////////////////////////////////////////////////////
  ////////////////////////////////////////////////////////////////////
  ////////////////////////////////////////////////////////////////////

  genvar i;

  generate
    for (i = 0; i < G_NUM_COIS; i = i + 1) begin : g_coi_logic

      // One-hot selection of COI interface which is the target of current command (descriptor DCOIX field)
      assign coi_idx_ohot[i] = (pcr_res_reg.coi_id == i);

      cpb_coi_handshake_coi i_cpb_coi_handshake_coi (
          .clk_sys_stealed     (clk_sys_stealed),
          .rst                 (rst),
          // COI interface (only controll signals)
          .coi_req             (coi_req[i]),
          .coi_gnt             (coi_gnt[i]),
          .coi_write           (coi_write[i]),
          // Control and status registers
          .status_reg          (status_reg),
          .config_epck         (config_epck),
          .coi_idx_ohot        (coi_idx_ohot[i]),
          .debug_enable        (debug_enable),
          // Control signals output
          .res_buffer_write    (res_buffer_write[i]),
          .cmd_buffer_read_data(cmd_buffer_read_data[i]),
          .cmd_buffer_read_zero(cmd_buffer_read_zero[i]),
          .cmd_buffer_read_rand(cmd_buffer_read_rand[i]),
          // Error
          .bit_flip_err        (bit_flip_err_vect[i])
      );
    end
  endgenerate

  assign bit_flip_err = |bit_flip_err_vect;

endmodule
