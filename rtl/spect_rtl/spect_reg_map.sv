/**************************************************************************************************
* SPECT - Register map
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module spect_reg_map (
        input   logic           clk_sys,
        input   logic           rst,
        input   logic           scan_mode,
        input   logic [15:0]    h2l_r_block_id_f_id_code_w,
        input   logic [3:0]     h2l_r_block_id_f_rev_code_w,
        input   logic           h2l_r_command_f_start_hwclr,
        input   logic           h2l_r_status_f_idle_w,
        input   logic           h2l_r_status_f_done_hwset,
        input   logic           h2l_r_status_f_err_hwset,
        input   logic           h2l_r_config_f_rf_scram_init_hwclr,
        input   logic [31:0]    ahb_hwdata,
        input   logic           ahb_hsel,
        input   logic           ahb_hwrite,
        input   logic [4:2]     ahb_haddr,
        input   logic [2:0]     ahb_hsize,
        input   logic [1:0]     ahb_htrans,
        input   logic           ahb_hready_in,

        //------- outputs
        output  logic           l2h_r_command_f_start_r,
        output  logic           l2h_r_command_f_soft_reset_r,
        output  logic           l2h_r_status_f_done_r,
        output  logic           l2h_r_status_f_err_r,
        output  logic           l2h_r_int_ena_f_int_done_en_r,
        output  logic           l2h_r_int_ena_f_int_err_en_r,
        output  logic           l2h_r_config_f_rf_scram_init_r,
        output  logic           l2h_r_config_f_rf_scram_en_r,
        output  logic           ahb_hready,
        output  logic [31:0]    ahb_hrdata
    );

    logic clk_sys_reg_map;
    logic gclk_en;

    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_inst(
        .clk_in     (clk_sys),
        .clk_en     (gclk_en),
        .tst_en     (scan_mode),
        .clk_out    (clk_sys_reg_map)
    );


    spect_pio  spect_pio_inst (
        .uclk       (clk_sys),
        .gclk       (clk_sys_reg_map),
        .gclk_en    (gclk_en),
        .reset      (rst),
        .*
        /*
        .h2l_r_block_id_f_id_code_w (h2l_r_block_id_f_id_code_w ),
        .h2l_r_block_id_f_rev_code_w (h2l_r_block_id_f_rev_code_w ),
        .h2l_r_command_f_start_hwclr (h2l_r_command_f_start_hwclr ),
        .h2l_r_status_f_idle_w (h2l_r_status_f_idle_w ),
        .h2l_r_status_f_done_hwset (h2l_r_status_f_done_hwset ),
        .h2l_r_status_f_err_hwset (h2l_r_status_f_err_hwset ),
        .ahb_hwdata (ahb_hwdata ),
        .ahb_hsel (ahb_hsel ),
        .ahb_hwrite (ahb_hwrite ),
        .ahb_haddr (ahb_haddr ),
        .ahb_hsize (ahb_hsize ),
        .ahb_htrans (ahb_htrans ),
        .ahb_hready_in (ahb_hready_in ),
        .l2h_r_command_f_start_r (l2h_r_command_f_start_r ),
        .l2h_r_command_f_soft_reset_r (l2h_r_command_f_soft_reset_r ),
        .l2h_r_status_f_done_r (l2h_r_status_f_done_r ),
        .l2h_r_status_f_err_r (l2h_r_status_f_err_r ),
        .l2h_r_int_ena_f_int_done_en_r (l2h_r_int_ena_f_int_done_en_r ),
        .l2h_r_int_ena_f_int_err_en_r (l2h_r_int_ena_f_int_err_en_r ),
        .ahb_hready (ahb_hready ),
        .ahb_hrdata  ( ahb_hrdata)
        */
    );
    
endmodule
