/**************************************************************************************************
* EDB - REGMAP
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module edb_reg_map(
        input  logic                uclk,  
        input  logic                scan_mode,
        input  logic                reset,
        input  logic  [15:0]        h2l_id_code,
        input  logic  [3:0]         h2l_rev_code,
        input  logic                h2l_dbg_trf_pend_set,
        input  logic  [10:0]        h2l_rawcnt_out,
        input  logic  [31:0]        ahb_hwdata,
        input  logic                ahb_hsel,
        input  logic                ahb_hwrite,
        input  logic  [4:2]         ahb_haddr,
        input  logic  [2:0]         ahb_hsize,
        input  logic  [1:0]         ahb_htrans,
        input  logic                ahb_hready_in,

        output logic  [2:0]         l2h_edb_mode,
        output logic                l2h_debug_wait,
        output logic  [7:0]         l2h_rounds_num,
        output logic  [10:0]        l2h_max_transfers,
        output logic  [3:0]         l2h_enpy_rounds_num,        
        output logic  [3:0]         l2h_dmy_rounds_num,
        output logic                l2h_dbg_trf_pend,
        output logic                l2h_dbg_int_en,
        output logic  [31:0]        l2h_debug_val,
        output logic                ahb_hready,
        output logic  [31:0]        ahb_hrdata  
    );

    logic                           clk_sys_gated;
    logic                           gclk_en;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map clock gater
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE("BYPASS")
    ) i_reg_map_ck(
        .clk_in     (uclk),
        .clk_en     (gclk_en),
        .tst_en     (scan_mode),
        .clk_out    (clk_sys_gated)
    );

    edb_pio i_edb_pio (
      .uclk                             (uclk),
      .gclk                             (clk_sys_gated),
      .reset                            (reset),
      .h2l_r_block_id_f_id_code_w       (h2l_id_code),
      .h2l_r_block_id_f_rev_code_w      (h2l_rev_code),
      .h2l_r_status_f_dtrpnd_hwset      (h2l_dbg_trf_pend_set),
      .h2l_r_status_f_rawcnt_w          (h2l_rawcnt_out),
      .ahb_hwdata                       (ahb_hwdata),
      .ahb_hsel                         (ahb_hsel),
      .ahb_hwrite                       (ahb_hwrite),
      .ahb_haddr                        (ahb_haddr),
      .ahb_hsize                        (ahb_hsize),
      .ahb_htrans                       (ahb_htrans),
      .ahb_hready_in                    (ahb_hready_in),

      .gclk_en                          (gclk_en),
      .l2h_r_config_f_mode_r            (l2h_edb_mode),
      .l2h_r_config_f_dbgwt_r           (l2h_debug_wait),
      .l2h_r_config_f_kckrnds_r         (l2h_rounds_num),
      .l2h_r_config_f_trawth_r          (l2h_max_transfers),
      .l2h_r_config_f_enpyrnds_r        (l2h_enpy_rounds_num),
      .l2h_r_config_f_dmyrnds_r         (l2h_dmy_rounds_num),
      .l2h_r_status_f_dtrpnd_r          (l2h_dbg_trf_pend),
      .l2h_r_int_en_f_dtrpnd_int_en_r   (l2h_dbg_int_en),
      .l2h_r_debug_random_val_f_val_r   (l2h_debug_val),
      .ahb_hready                       (ahb_hready),
      .ahb_hrdata                       (ahb_hrdata)     
    );

endmodule