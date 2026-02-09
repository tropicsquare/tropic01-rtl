/***************************************************************************************************
* Command Processing Block - Register Map
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_reg_map
  import cpb_pkg::*;
#(
  parameter logic [31 : 0] G_LOCK_KEY
) (
  ////////////////////////////////////////////////////////////////////
  // Clock and reset
  ////////////////////////////////////////////////////////////////////
  input  logic                  clk_sys,
  input  logic                  rst,
  ////////////////////////////////////////////////////////////////////
  // Testability
  ////////////////////////////////////////////////////////////////////
  input  logic         [ 3 : 0] cpb_rev_code,
  input  logic                  scan_mode,
  input  logic         [31 : 0] lock_bus,
  ////////////////////////////////////////////////////////////////////
  // AHB bus
  ////////////////////////////////////////////////////////////////////
  input  logic                  ahb_hsel,
  input  logic                  ahb_hwrite,
  input  logic         [15 : 0] ahb_haddr,
  input  logic         [ 2 : 0] ahb_hsize,
  input  logic         [31 : 0] ahb_hwdata,
  input  logic         [ 1 : 0] ahb_htrans,
  input  logic                  ahb_hready_in,
  output logic                  ahb_hready,
  output logic         [31 : 0] ahb_hrdata,
  ////////////////////////////////////////////////////////////////////
  // Configuration
  ////////////////////////////////////////////////////////////////////
  output logic                  config_epck,
  output logic         [15 : 0] pointers_cmd_ptr,
  output logic         [15 : 0] pointers_res_ptr,
  output logic         [ 7 : 0] codes_unauthorized,
  output logic                  debug_enable,
  ////////////////////////////////////////////////////////////////////
  // STATUS register
  ////////////////////////////////////////////////////////////////////
  output T_STATUS_REG           status_reg,
  ////////////////////////////////////////////////////////////////////
  // PCR_RES register
  ////////////////////////////////////////////////////////////////////
  output T_PCR_RES_REG          pcr_res,                 // registered state
  ////////////////////////////////////////////////////////////////////
  // CII_COUNTERS
  ////////////////////////////////////////////////////////////////////
  input                [15 : 0] cii_counters_write_cnt,
  input                [15 : 0] cii_counters_read_cnt,
  ////////////////////////////////////////////////////////////////////
  // Next state and control signals from DATAPATH
  ////////////////////////////////////////////////////////////////////
  input  logic                  dmem_sec,
  input  logic                  status_pcr_ce,
  input  T_STATUS_PCR           status_pcr_d,            // new state STATUS[PCR]
  input  T_PCR_RES_REG          pcr_res_d,               // new state (from DATAPATH)
  ////////////////////////////////////////////////////////////////////
  // Control signals from CONTROLLER (from stealed clock domain)
  ////////////////////////////////////////////////////////////////////
  input  logic                  status_pcd_set,          // set STATUS[PCD] when Privilege check is done
  input  logic                  status_cna_eval,
  input  logic                  status_rua_eval,
  input  logic                  status_rua_clear,
  input  logic                  status_sec_clear,
  input  logic                  status_sec_eval,         // evaluate new STATUS[SEC] value
  ////////////////////////////////////////////////////////////////////
  // Interupt and error outputs
  ////////////////////////////////////////////////////////////////////
  output logic                  int_cpb_pcd,
  output logic                  int_cpb_cna,
  output logic                  bit_flip_err
);

  // enable gated clock to cpb_jrdl_logic
  logic                  gclk_en;
  logic                  clk_sys_gated;

  // Interrup enable
  logic                  l2h_r_int_en_f_pcd_en_r;  // enable Privilege check done interrrupt
  logic                  l2h_r_int_en_f_cna_en_r;  // enable Command Not-Autorized interrupt

  // STATUS register
  logic                  status_we;
  logic                  status_re;
  T_STATUS_REG           status_q;
  T_STATUS_REG           status_d;
  logic         [31 : 0] status_r;
  logic         [31 : 0] status_w;  //32 bits of STATSU from/to PIO
  logic                  status_w_pcd;
  logic                  status_w_cna;

  // PCR_RES register
  T_PCR_RES_REG          pcr_res_q;  // registered state

  // Register bit-flit detection
  logic         [ 4 : 0] bit_flip_err_vect;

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
  // Generated register map by ORDT
  ////////////////////////////////////////////////////////////////////

  // MAP STATUS register from/to STRUCT type
  assign status_w_cna = status_w[1];
  assign status_w_pcd = status_w[0];
  assign status_r     = {18'h0, status_q.sec, status_q.rua, status_q.pcr, 6'h0, status_q.cna, status_q.pcd};

  cpb_pio i_cpb_pio (
      .uclk                            (clk_sys),
      .gclk                            (clk_sys_gated),
      .reset                           (rst),
      .gclk_en                         (gclk_en),
      .h2l_r_block_id_f_id_code_w      (C_CPB_ID_CODE),
      .h2l_r_block_id_f_rev_code_w     (cpb_rev_code),
      //STATUS
      .h2d_r_status_r                  (status_r),
      .d2h_r_status_w                  (status_w),
      .d2h_r_status_we                 (status_we),
      .d2h_r_status_re                 (status_re),
      .r_status_hready                 (1'b1),
      // PCR_RES
      .h2l_r_pcr_res_f_cmd_id_w        (pcr_res_q.cmd_id),
      .h2l_r_pcr_res_f_coi_id_w        (pcr_res_q.coi_id),
      // CII_COUNTERS
      .h2l_r_cii_counters_f_write_cnt_w(cii_counters_write_cnt),
      .h2l_r_cii_counters_f_read_cnt_w (cii_counters_read_cnt),
      //AHB
      .ahb_hwdata                      (ahb_hwdata),
      .ahb_hsel                        (ahb_hsel),
      .ahb_hwrite                      (ahb_hwrite),
      .ahb_haddr                       (ahb_haddr[4:2]),
      .ahb_hsize                       (ahb_hsize),
      .ahb_htrans                      (ahb_htrans),
      .ahb_hready_in                   (ahb_hready_in),
      .ahb_hready                      (ahb_hready),
      .ahb_hrdata                      (ahb_hrdata),
      .l2h_r_config_f_epck_r           (config_epck),
      .l2h_r_int_en_f_pcd_en_r         (l2h_r_int_en_f_pcd_en_r),
      .l2h_r_int_en_f_cna_en_r         (l2h_r_int_en_f_cna_en_r),
      .l2h_r_pointers_f_cmd_ptr_r      (pointers_cmd_ptr),
      .l2h_r_pointers_f_res_ptr_r      (pointers_res_ptr),
      .l2h_r_codes_f_unauthorized_r    (codes_unauthorized)
  );

  ////////////////////////////////////////////////////////////////////
  // STATUS register (secured by tripple majority)
  ////////////////////////////////////////////////////////////////////

  // Output of STATUS to the rest of the HW blocks
  assign status_reg   = status_q;

  // STATUS[PCD] field - Privilege Check done
  ////////////////////////////////////////////////////////////////////
  assign status_d.pcd = status_pcd_set ? 1'b1 : ((status_we & status_w_pcd) ? 1'b0 : status_q.pcd);

  tr_maj_edet_reg i_tr_maj_reg_status_pcd (
      .clk     (clk_sys),
      .rst     (rst),
      .data_in (status_d.pcd),
      .data_out(status_q.pcd),
      .err_out (bit_flip_err_vect[0])
  );

  // STATUS[CNA] field - Command Not-Authorized
  ////////////////////////////////////////////////////////////////////

  assign status_d.cna = status_cna_eval ? (status_q.pcr != e_COM_AUTORIZED) :
                        ((status_we & status_w_cna) ? 1'b0 : status_q.cna);

  tr_maj_edet_reg i_tr_maj_reg_status_cna (
      .clk     (clk_sys),
      .rst     (rst),
      .data_in (status_d.cna),
      .data_out(status_q.cna),
      .err_out (bit_flip_err_vect[1])
  );

  // STATUS[PCR] field - Privilege Check Result
  ////////////////////////////////////////////////////////////////////

  tr_maj_edet_reg_ce_vect #(
      .G_WIDTH(4)
  ) i_tr_maj_reg_status_pcr (
      .clk     (clk_sys),
      .rst     (rst),
      .clk_en  (status_pcr_ce),
      .data_in (status_pcr_d),
      .data_out({status_q.pcr}),       // cast to ENUM not working
      .err_out (bit_flip_err_vect[2])
  );

  // STATUS[RUA] field - Respond Unauthorized
  ////////////////////////////////////////////////////////////////////
  assign status_d.rua = status_rua_eval ? (status_q.pcr != e_COM_AUTORIZED) : (status_rua_clear ? 1'b0 : status_q.rua);

  tr_maj_edet_reg i_tr_maj_reg_status_rua (
      .clk     (clk_sys),
      .rst     (rst),
      .data_in (status_d.rua),
      .data_out(status_q.rua),
      .err_out (bit_flip_err_vect[3])
  );

  // STATUS[SEC] field - Single error corrected in Descriptor memory
  ////////////////////////////////////////////////////////////////////
  assign status_d.sec = status_sec_clear ? 1'b0 : ((status_sec_eval & dmem_sec) ? 1'b1 : status_q.sec);

  tr_maj_edet_reg i_tr_maj_reg_status_sec (
      .clk     (clk_sys),
      .rst     (rst),
      .data_in (status_d.sec),
      .data_out(status_q.sec),
      .err_out (bit_flip_err_vect[4])
  );

  ////////////////////////////////////////////////////////////////////
  // PCR_RES register
  ////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys or posedge rst) begin : p_pcr_res
    if (rst) begin
      pcr_res_q.cmd_id <= '0;
      pcr_res_q.coi_id <= '0;
    end else if (status_pcr_ce) begin
      // updated only with STATUS[PCR] register
      pcr_res_q <= pcr_res_d;
    end
  end

  ////////////////////////////////////////////////////////////////////
  // Interupt generation and error detection
  ////////////////////////////////////////////////////////////////////

  assign int_cpb_pcd  = status_q.pcd & l2h_r_int_en_f_pcd_en_r;
  assign int_cpb_cna  = status_q.cna & l2h_r_int_en_f_cna_en_r;
  assign bit_flip_err = |bit_flip_err_vect;

  ////////////////////////////////////////////////////////////////////
  // Output assignment
  ////////////////////////////////////////////////////////////////////

  assign debug_enable = G_LOCK_KEY == lock_bus;
  assign pcr_res      = pcr_res_q;

endmodule



