/**************************************************************************************************
* TSMBIST - Top
*
*   -   Contains:
*           . Register Map
*           . MBIST Core
*           . Interrupt Handler
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_top import mbist_pkg::*; #(
        parameter   int                                         G_NUM_CHANNELS,
        parameter   int                                         G_MEM_WIDTHS [G_NUM_CHANNELS],
        parameter   int                                         G_MEM_DEPTHS [G_NUM_CHANNELS],
        parameter   int                                         G_MEM_WIDTH_MAX,
        parameter   int                                         G_MEM_DEPTH_MAX,
        parameter   int                                         G_MEM_WIDTH_SUM
    )(
        input       logic                                       clk_sys,
        input       logic                                       rst,
        // MBIST Signals
        output      logic [G_NUM_CHANNELS-1 : 0]                mbist_cs,
        output      logic [G_NUM_CHANNELS-1 : 0]                mbist_clk,
        output      logic                                       mbist_write,
        output      logic [G_MEM_WIDTH_MAX-1 : 0]               mbist_wdata,
        output      logic [$clog2(G_MEM_DEPTH_MAX)-1 : 0]       mbist_addr,
        input       logic [G_MEM_WIDTH_SUM-1 : 0]               mbist_rdata,
        // AHB Bus
        input       logic                                       ahb_hsel,
        input       logic                                       ahb_hwrite,
        input       logic [15 : 0]                              ahb_haddr,
        input       logic [31 : 0]                              ahb_hwdata,
        input       logic [2 : 0]                               ahb_hsize,
        input       logic                                       ahb_hready_in,
        output      logic                                       ahb_hready,
        output      logic [31 : 0]                              ahb_hrdata,
        // Memory Clear Trigger
        input       logic                                       mem_clr_req,
        input       logic [G_NUM_CHANNELS-1 : 0]                mem_clr_chnls,
        output      logic                                       mem_clr_gnt,
        // Others
        input       logic [3 : 0]                               mbist_rev_code,
        output      logic [G_NUM_CHANNELS-1 : 0]                mbist_en,
        input       logic                                       mbist_scan_mode,
        output      logic                                       int_mbist,
        input       logic [7 : 0]                               rubbish
    );
    ////////////////////////////////////////////////////////////////////////////////////////////////
    //  Internal Signals
    ////////////////////////////////////////////////////////////////////////////////////////////////

    /***********************************************************************************************
    *   Core -> Reg. Map
    ***********************************************************************************************/
    logic [15:0]                            block_id_f_id_code_w;
    logic [3:0]                             block_id_f_rev_code_w;
    logic                                   status_f_done_hwset;
    logic                                   status_f_done_hwclr;
    logic                                   status_f_paused_hwset;
    logic                                   status_f_paused_hwclr;
    logic                                   command_f_prepare_hwclr;
    logic                                   command_f_start_hwclr;
    logic                                   command_f_continue_hwclr;
    logic [31:0]                            test_progress_f_test_progress_value_w;
    logic [31:0]                            test_result_f_test_result_value_w;
    logic [31:0]                            test_error_f_test_error_value_w;
    logic [31:0]                            test_error_addr_f_test_error_addr_value_w;
    logic [31:0]                            test_expected_f_test_expected_value_w;
    logic [31:0]                            test_observed_f_test_observed_value_w;
    logic [31:0]                            crc_result_f_crc_result_val_w;

    /***********************************************************************************************
    *   Reg. Map -> Core
    ***********************************************************************************************/
    logic                                   config_f_mbist_en_r;
    logic                                   config_f_mode_r;
    logic [2:0]                             config_f_test_type_r;
    logic [7:0]                             config_f_data_index_r;
    logic                                   status_f_done_r;
    logic                                   status_f_paused_r;
    logic                                   command_f_prepare_r;
    logic                                   command_f_start_r;
    logic                                   command_f_continue_r;
    logic                                   command_f_rst_r;
    logic                                   int_en_f_done_en_r;
    logic                                   int_en_f_paused_en_r;
    logic [31:0]                            mem_sel_f_enabled_r;
    logic [7:0]                             pattern_f_a_r;
    logic [7:0]                             pattern_f_b_r;
    logic [31:0]                            retention_1_f_retention_1_val_r;
    logic [31:0]                            retention_2_f_retention_2_val_r;

    /***********************************************************************************************
    *   Others
    ***********************************************************************************************/
    logic [1:0]                             ahb_htrans_dummy;
    logic                                   d_ahb_addr_valid;
    logic                                   r_ahb_addr_valid;
    logic [31:0]                            pio_rdata;
    logic                                   internal_rst;
    logic                                   running_clr;

    logic                                   clk_sys_reg_map;
    logic                                   gclk_en;

    ////////////////////////////////////////////////////////////////////////////////////////////////
    //  Module Instantiation
    ////////////////////////////////////////////////////////////////////////////////////////////////

    /***********************************************************************************************
    * Reset Register
    ***********************************************************************************************/
    rst_reg rst_reg_inst (
        .rst    (rst),
        .clk    (clk_sys),
        .tst_en (mbist_scan_mode),
        .d      (command_f_rst_r),
        .q      (internal_rst)
    );

    /***********************************************************************************************
    * Config. Registers
    ***********************************************************************************************/
    assign block_id_f_id_code_w = C_ID_CODE;
    assign block_id_f_rev_code_w = mbist_rev_code;
    assign ahb_htrans_dummy = 2'b00;
    assign d_ahb_addr_valid = ahb_haddr[15:6] == 0 && ahb_haddr[1:0] == 0;

    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_ahb_addr_valid <= 1'b0;
        end else begin
            r_ahb_addr_valid <= d_ahb_addr_valid;
        end
    end

    mbist_pio mbist_pio_inst (
        .uclk                                               (clk_sys),
        .gclk                                               (clk_sys_reg_map),
        .gclk_en                                            (gclk_en),
        .reset                                              (internal_rst),

        // HW -> Cfg. Regs
        .h2l_r_block_id_f_id_code_w                         (block_id_f_id_code_w),
        .h2l_r_block_id_f_rev_code_w                        (block_id_f_rev_code_w),
        .h2l_r_status_f_done_hwset                          (status_f_done_hwset),
        .h2l_r_status_f_done_hwclr                          (status_f_done_hwclr),
        .h2l_r_status_f_paused_hwset                        (status_f_paused_hwset),
        .h2l_r_status_f_paused_hwclr                        (status_f_paused_hwclr),
        .h2l_r_command_f_prepare_hwclr                      (command_f_prepare_hwclr),
        .h2l_r_command_f_start_hwclr                        (command_f_start_hwclr),
        .h2l_r_command_f_continue_hwclr                     (command_f_continue_hwclr),
        .h2l_r_test_progress_f_test_progress_value_w        (test_progress_f_test_progress_value_w),
        .h2l_r_test_result_f_test_result_value_w            (test_result_f_test_result_value_w),
        .h2l_r_test_error_f_test_error_value_w              (test_error_f_test_error_value_w),
        .h2l_r_test_error_addr_f_test_error_addr_value_w    (test_error_addr_f_test_error_addr_value_w),
        .h2l_r_test_expected_f_test_expected_value_w        (test_expected_f_test_expected_value_w),
        .h2l_r_test_observed_f_test_observed_value_w        (test_observed_f_test_observed_value_w),
        .h2l_r_crc_result_f_crc_result_val_w                (crc_result_f_crc_result_val_w),

        // Cfg. Regs -> HW
        .l2h_r_config_f_mbist_en_r                          (config_f_mbist_en_r),
        .l2h_r_config_f_mode_r                              (config_f_mode_r),
        .l2h_r_config_f_test_type_r                         (config_f_test_type_r),
        .l2h_r_config_f_data_index_r                        (config_f_data_index_r),
        .l2h_r_status_f_done_r                              (status_f_done_r),
        .l2h_r_status_f_paused_r                            (status_f_paused_r),
        .l2h_r_command_f_prepare_r                          (command_f_prepare_r),
        .l2h_r_command_f_start_r                            (command_f_start_r),
        .l2h_r_command_f_continue_r                         (command_f_continue_r),
        .l2h_r_command_f_rst_r                              (command_f_rst_r),
        .l2h_r_int_en_f_done_en_r                           (int_en_f_done_en_r),
        .l2h_r_int_en_f_paused_en_r                         (int_en_f_paused_en_r),
        .l2h_r_mem_sel_f_enabled_r                          (mem_sel_f_enabled_r),
        .l2h_r_pattern_f_a_r                                (pattern_f_a_r),
        .l2h_r_pattern_f_b_r                                (pattern_f_b_r),
        .l2h_r_retention_1_f_retention_1_val_r              (retention_1_f_retention_1_val_r),
        .l2h_r_retention_2_f_retention_2_val_r              (retention_2_f_retention_2_val_r),

        // AHB Bus
        .ahb_hsel                                           (ahb_hsel),
        .ahb_hwrite                                         (ahb_hwrite),
        .ahb_haddr                                          (ahb_haddr[5:2]),
        .ahb_hwdata                                         (ahb_hwdata),
        .ahb_hsize                                          (ahb_hsize),
        .ahb_hready_in                                      (ahb_hready_in),
        .ahb_hready                                         (ahb_hready),
        .ahb_hrdata                                         (pio_rdata),
        .ahb_htrans                                         (ahb_htrans_dummy)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock gating for register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_inst(
        .clk_in     (clk_sys),
        .clk_en     (gclk_en),

        .tst_en     (mbist_scan_mode),

        .clk_out    (clk_sys_reg_map)
    );

    assign ahb_hrdata = r_ahb_addr_valid ? pio_rdata : '0;

    /***********************************************************************************************
    *   Core
    ***********************************************************************************************/
    mbist_core #(
        .G_NUM_CHANNELS                                     (G_NUM_CHANNELS),
        .G_MEM_WIDTHS                                       (G_MEM_WIDTHS),
        .G_MEM_DEPTHS                                       (G_MEM_DEPTHS),
        .G_MEM_WIDTH_MAX                                    (G_MEM_WIDTH_MAX),
        .G_MEM_DEPTH_MAX                                    (G_MEM_DEPTH_MAX),
        .G_MEM_WIDTH_SUM                                    (G_MEM_WIDTH_SUM)
    ) mbist_core_inst (
        .clk_sys                                            (clk_sys),
        .rst                                                (internal_rst),
        // MBIST Signals
        .mbist_cs                                           (mbist_cs),
        .mbist_clk                                          (mbist_clk),
        .mbist_write                                        (mbist_write),
        .mbist_wdata                                        (mbist_wdata),
        .mbist_addr                                         (mbist_addr),
        .mbist_rdata                                        (mbist_rdata),
        // Config Register Read
        .config_mbist_en                                    (config_f_mbist_en_r),
        .config_mode                                        (config_f_mode_r),
        .config_test_type                                   (config_f_test_type_r),
        .config_data_index                                  (config_f_data_index_r),
        // Status Register Set/Clear
        .status_done_r                                      (status_f_done_r),
        .status_done_hwset                                  (status_f_done_hwset),
        .status_done_hwclr                                  (status_f_done_hwclr),
        .status_paused_r                                    (status_f_paused_r),
        .status_paused_hwset                                (status_f_paused_hwset),
        .status_paused_hwclr                                (status_f_paused_hwclr),
        // Command Register Read/Clear
        .command_prepare                                    (command_f_prepare_r),
        .command_prepare_hwclr                              (command_f_prepare_hwclr),
        .command_start                                      (command_f_start_r),
        .command_start_hwclr                                (command_f_start_hwclr),
        .command_continue                                   (command_f_continue_r),
        .command_continue_hwclr                             (command_f_continue_hwclr),
        // Mem Sel Register Read
        .mem_sel_enabled                                    (mem_sel_f_enabled_r[G_NUM_CHANNELS-1:0]),
        // Pattern Register Read
        .pattern_a                                          (pattern_f_a_r),
        .pattern_b                                          (pattern_f_b_r),
        // Rettention Register Read
        .rettention_1                                       (retention_1_f_retention_1_val_r),
        .rettention_2                                       (retention_2_f_retention_2_val_r),
        // Results and Error Vectors
        .test_error_value                                   (test_error_f_test_error_value_w),
        .test_result_value                                  (test_result_f_test_result_value_w),
        .test_error_address                                 (test_error_addr_f_test_error_addr_value_w),
        .test_progress_value                                (test_progress_f_test_progress_value_w),
        .test_expected_value                                (test_expected_f_test_expected_value_w),
        .test_observed_value                                (test_observed_f_test_observed_value_w),
        .crc_result                                         (crc_result_f_crc_result_val_w),
        // Memory Clear Trigger
        .mem_clr_req                                        (mem_clr_req),
        .mem_clr_chnls                                      (mem_clr_chnls),
        .mem_clr_gnt                                        (mem_clr_gnt),
        .running_clr                                        (running_clr),
        // Rubbish
        .rubbish                                            (rubbish)
    );

    /***********************************************************************************************
    *   Interrupt Handler
    ***********************************************************************************************/
    mbist_interrupt_handler mbist_interrupt_hadler_inst (
        .i_done                                             (status_f_done_r),
        .i_done_en                                          (int_en_f_done_en_r),
        .i_paused                                           (status_f_paused_r),
        .i_paused_en                                        (int_en_f_paused_en_r),
        .o_int                                              (int_mbist)
    );

    assign mbist_en = (mem_clr_req & running_clr) ? mem_clr_chnls :
                      config_f_mbist_en_r         ? mem_sel_f_enabled_r[G_NUM_CHANNELS-1 : 0] : '0;

    ////////////////////////////////////////////////////////////////////////////////////////////////
    //  Assertions
    ////////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on

    ////////////////////////////////////////////////////////////////////////////////////////////////

endmodule
