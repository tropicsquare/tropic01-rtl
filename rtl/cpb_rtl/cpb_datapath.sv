/***************************************************************************************************
* Command Processing Block - Datapath
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_datapath
  import cpb_pkg::*;
#(
    parameter int G_NUM_COIS,
    parameter int G_COI_ADDR_WIDTH,
    parameter int G_NUM_DESCRIPTORS,
    parameter int G_MBOX_CMD_DEPTH,
    parameter int G_MBOX_RES_DEPTH,
    parameter int G_BAHB_ADDR_WIDTH
`ifdef TS_MBIST
    ,parameter int G_MBIST_ADDR_WIDTH
`endif
) (
  input  logic                                    clk_sys_stealed,
  input  logic                                    rst,
  input  logic                                    scan_mode,
  ////////////////////////////////////////////////////////////////////
  // CII
  ////////////////////////////////////////////////////////////////////
  input  logic         [                   3 : 0] cii_address,
  input  logic         [                  31 : 0] cii_wdata,
  output logic         [                  31 : 0] cii_rdata,
  ////////////////////////////////////////////////////////////////////
  // COI
  ////////////////////////////////////////////////////////////////////
  input  logic         [  G_COI_ADDR_WIDTH-1 : 0] coi_address           [G_NUM_COIS],
  input  logic         [                  31 : 0] coi_wdata             [G_NUM_COIS],
  output logic         [                  31 : 0] coi_rdata             [G_NUM_COIS],
  ////////////////////////////////////////////////////////////////////
  // from REGISTER MAP
  ////////////////////////////////////////////////////////////////////
  input  logic         [                   7 : 0] codes_unauthorized,
  input  logic         [                  15 : 0] pointers_cmd_ptr,
  input  logic         [                  15 : 0] pointers_res_ptr,
  input  T_STATUS_REG                             status_reg,
  ////////////////////////////////////////////////////////////////////
  // Control signals inputs (from controller)
  ////////////////////////////////////////////////////////////////////
  // Privilege Checker
  input  logic                                    pcheck_ongoing,
  input  logic                                    dmem_read,
  input  logic                                    dmem_addr_clear,
  input  logic                                    dmem_addr_incr,
  input  logic                                    shift_cnt_load,
  input  logic                                    shift_cnt_decr,
  input  logic                                    cmd_val_load,
  input  logic                                    cmd_val_shift,
  input  logic                                    status_pcr_clear,
  input  logic                                    status_pcr_eval,  // evaluate new STATUS[PCR] value
  // CII Handshake controller
  input  logic                                    cmd_buffer_write,
  input  logic                                    res_buffer_read_data,
  input  logic                                    res_buffer_read_rua,
  input  logic                                    res_buffer_read_zero,
  input  logic                                    res_buffer_read_rand,
  // COI Handshake controller
  input  logic                                    cmd_buffer_read_data  [G_NUM_COIS],
  input   logic                                   cmd_buffer_read_zero  [G_NUM_COIS],
  input  logic                                    cmd_buffer_read_rand  [G_NUM_COIS],
  input  logic                                    res_buffer_write      [G_NUM_COIS],
  ////////////////////////////////////////////////////////////////////
  // Datapath current state to CONTROLLER
  ////////////////////////////////////////////////////////////////////
  output logic                                    dmem_addr_last,
  output logic                                    shift_cnt_zero,
  ////////////////////////////////////////////////////////////////////
  // Datapath current state to REGISTER MAP
  ////////////////////////////////////////////////////////////////////
  output logic                                    dmem_sec,
  output T_PCR_RES_REG                            pcr_res_d,
  output logic                                    status_pcr_ce,
  output T_STATUS_PCR                             status_pcr_d,
  ////////////////////////////////////////////////////////////////////
  // Bridged interface from AHB
  ////////////////////////////////////////////////////////////////////
  input  logic                                    bahb_read_dmem,
  input  logic                                    bahb_read_cmd_buffer,
  input  logic                                    bahb_read_res_buffer,
  input  logic                                    bahb_write_dmem,
  input  logic                                    bahb_write_cmd_buffer,
  input  logic                                    bahb_write_res_buffer,
  output logic                                    bahb_ready_dmem,
  output logic                                    bahb_ready_cmd_buffer,
  output logic                                    bahb_ready_res_buffer,
  input  logic         [ G_BAHB_ADDR_WIDTH-1 : 0] bahb_address,
  input  logic         [                  31 : 0] bahb_wdata,
  output logic         [                  31 : 0] bahb_rdata_dmem,
  output logic         [                  31 : 0] bahb_rdata_cmd_buffer,
  output logic         [                  31 : 0] bahb_rdatra_res_buffer,
  ////////////////////////////////////////////////////////////////////
  // MBIST
  ////////////////////////////////////////////////////////////////////
`ifdef TS_MBIST
  input  logic                                    mbist_en              [         3],
  input  logic                                    mbist_clk             [         3],
  input  logic                                    mbist_cs              [         3],
  input  logic                                    mbist_write,
  input  logic         [G_MBIST_ADDR_WIDTH-1 : 0] mbist_addr,
  input  logic         [                  31 : 0] mbist_wdata,
  output logic         [                  31 : 0] mbist_rdata           [         3],
`endif
  ////////////////////////////////////////////////////////////////////
  // MISC
  ////////////////////////////////////////////////////////////////////
  input  logic         [                  31 : 0] random_seed
);

  ////////////////////////////////////////////////////////////////////
  // Privilege Checker
  ////////////////////////////////////////////////////////////////////

  cpb_priv_check #(
      .G_NUM_DESCRIPTORS(G_NUM_DESCRIPTORS),
      .G_BAHB_ADDR_WIDTH(G_BAHB_ADDR_WIDTH)
  ) i_cpb_priv_check (
      .clk_sys_stealed (clk_sys_stealed),
      .rst             (rst),
      .scan_mode       (scan_mode),
      // CII
      .cmd_id          (cii_wdata[7:0]),
      .cmd_val         (cii_wdata[23:8]),
      // Control signals inputs (from controller)
      .pcheck_ongoing  (pcheck_ongoing),
      .dmem_read       (dmem_read),
      .dmem_addr_clear (dmem_addr_clear),
      .dmem_addr_incr  (dmem_addr_incr),
      .shift_cnt_load  (shift_cnt_load),
      .shift_cnt_decr  (shift_cnt_decr),
      .cmd_val_load    (cmd_val_load),
      .cmd_val_shift   (cmd_val_shift),
      .status_pcr_clear(status_pcr_clear),
      .status_pcr_eval (status_pcr_eval),
      // Datapath current state to CONTROLLER
      .dmem_addr_last  (dmem_addr_last),
      .shift_cnt_zero  (shift_cnt_zero),
      // Current state from REGISTER MAP
      .status_reg      (status_reg),
      // Datapath current state to REGISTER MAP
      .dmem_sec        (dmem_sec),
      .pcr_res_d       (pcr_res_d),
      .status_pcr_ce   (status_pcr_ce),
      .status_pcr_d    (status_pcr_d),
      // Bridged interface from AHB (R/W operation with DMEM)
      .bahb_read       (bahb_read_dmem),
      .bahb_write      (bahb_write_dmem),
      .bahb_ready      (bahb_ready_dmem),
      .bahb_address    (bahb_address),
      .bahb_wdata      (bahb_wdata),
      .bahb_rdata      (bahb_rdata_dmem)
`ifdef TS_MBIST,
      // MBIST
      .mbist_en        (mbist_en[0]),
      .mbist_clk       (mbist_clk[0]),
      .mbist_cs        (mbist_cs[0]),
      .mbist_write     (mbist_write),
      .mbist_addr      (mbist_addr[$clog2(G_NUM_DESCRIPTORS)-1:0]),
      .mbist_wdata     (mbist_wdata),
      .mbist_rdata     (mbist_rdata[0])
`endif
  );

  ////////////////////////////////////////////////////////////////////
  // Command Buffer
  ////////////////////////////////////////////////////////////////////

  cpb_cmd_buffer #(
      .G_NUM_COIS      (G_NUM_COIS),
      .G_COI_ADDR_WIDTH(G_COI_ADDR_WIDTH),
      .G_MBOX_CMD_DEPTH(G_MBOX_CMD_DEPTH)
  ) i_cpb_cmd_buffer (
      .clk_sys_stealed      (clk_sys_stealed),
      .rst                  (rst),
      .scan_mode            (scan_mode),
      // Controll and status registers
      .pointers_cmd_ptr     (pointers_cmd_ptr),
      // CII & COI Handshake controller
      .cmd_buffer_write     (cmd_buffer_write),
      .cmd_buffer_read_data (cmd_buffer_read_data),
      .cmd_buffer_read_zero (cmd_buffer_read_zero),
      .cmd_buffer_read_rand (cmd_buffer_read_rand),
      // Bridged interface from AHB
      .bahb_write_cmd_buffer(bahb_write_cmd_buffer),
      .bahb_ready_cmd_buffer(bahb_ready_cmd_buffer),
      .bahb_address         (bahb_address[$clog2(G_MBOX_CMD_DEPTH)+1:0]),  //AHB is byte addressable
      .bahb_wdata           (bahb_wdata),
      .bahb_rdata_cmd_buffer(bahb_rdata_cmd_buffer),
      // CII
      .cii_address          (cii_address),
      .cii_wdata            (cii_wdata),
      // COI
      .coi_address          (coi_address),
      .coi_rdata            (coi_rdata),
      //
`ifdef TS_MBIST
      // MBIST
      .mbist_en             (mbist_en[1]),
      .mbist_clk            (mbist_clk[1]),
      .mbist_cs             (mbist_cs[1]),
      .mbist_write          (mbist_write),
      .mbist_addr           (mbist_addr[$clog2(G_MBOX_CMD_DEPTH)-1:0]),
      .mbist_wdata          (mbist_wdata),
      .mbist_rdata          (mbist_rdata[1]),
`endif
      .random_seed          (random_seed)
  );

  ////////////////////////////////////////////////////////////////////
  // Result Buffer
  ////////////////////////////////////////////////////////////////////

  cpb_res_buffer #(
      .G_NUM_COIS      (G_NUM_COIS),
      .G_COI_ADDR_WIDTH(G_COI_ADDR_WIDTH),
      .G_MBOX_RES_DEPTH(G_MBOX_RES_DEPTH)
  ) i_cpb_res_buffer (
      .clk_sys_stealed       (clk_sys_stealed),
      .rst                   (rst),
      .scan_mode             (scan_mode),
      // Controll and status registers
      .codes_unauthorized    (codes_unauthorized),
      .pointers_res_ptr      (pointers_res_ptr),
      // CII&COI Handshake controller
      .res_buffer_write      (res_buffer_write),
      .res_buffer_read_data  (res_buffer_read_data),
      .res_buffer_read_rua   (res_buffer_read_rua),
      .res_buffer_read_zero  (res_buffer_read_zero),
      .res_buffer_read_rand  (res_buffer_read_rand),
      // Bridged interface from AHB
      .bahb_read_res_buffer  (bahb_read_res_buffer),
      .bahb_write_res_buffer (bahb_write_res_buffer),
      .bahb_ready_res_buffer (bahb_ready_res_buffer),
      .bahb_address          (bahb_address[$clog2(G_MBOX_RES_DEPTH)+1:0]),
      .bahb_wdata            (bahb_wdata),
      .bahb_rdatra_res_buffer(bahb_rdatra_res_buffer),
      // CII
      .cii_address           (cii_address),
      .cii_rdata             (cii_rdata),
      // COI
      .coi_address           (coi_address),
      .coi_wdata             (coi_wdata),
      //
`ifdef TS_MBIST
      // MBIST
      .mbist_en              (mbist_en[2]),
      .mbist_clk             (mbist_clk[2]),
      .mbist_cs              (mbist_cs[2]),
      .mbist_write           (mbist_write),
      .mbist_addr            (mbist_addr[$clog2(G_MBOX_RES_DEPTH)-1:0]),
      .mbist_wdata           (mbist_wdata),
      .mbist_rdata           (mbist_rdata[2]),
`endif
      //
      .random_seed           (random_seed)
  );

endmodule
