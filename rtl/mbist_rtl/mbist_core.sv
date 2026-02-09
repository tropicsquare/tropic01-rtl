/**************************************************************************************************
* TSMBIST - Core
*
*   -   Connects all mbist modules.
*   -   Contains:
*           . Controller
*           . Address Counter
*           . Data Wider (one for wdata, second for expected data)
*           . Output Signals Registers (mbist_wdata/cs/write)
*           . Read Data Reoreder
*           . Singel Channel Read Data Select
*           . Data Register for Read Data
*           . Data Checker
*           . Clock Controller
*           . Channel Controller
*           . CRC Core
*           . Final Assignments of:
*               + mbist_addr
*               + test_error_value
*               + test_error_address
*               + test_progress_value
*               + test_observed_value
*               + test_expected_value
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

`include "mbist_macros.svh"

module mbist_core import mbist_pkg::*; #(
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
        // Config Register Read
        input       logic                                       config_mbist_en,
        input       logic                                       config_mode,
        input       logic [2 : 0]                               config_test_type,
        input       logic [7 : 0]                               config_data_index,
        // Status Register Set/Clear
        input       logic                                       status_done_r,
        output      logic                                       status_done_hwset,
        output      logic                                       status_done_hwclr,
        input       logic                                       status_paused_r,
        output      logic                                       status_paused_hwset,
        output      logic                                       status_paused_hwclr,
        // Command Register Read/Clear
        input       logic                                       command_prepare,
        output      logic                                       command_prepare_hwclr,
        input       logic                                       command_start,
        output      logic                                       command_start_hwclr,
        input       logic                                       command_continue,
        output      logic                                       command_continue_hwclr,
        // Mem Sel Register Read
        input       logic [G_NUM_CHANNELS-1 : 0]                mem_sel_enabled,
        // Pattern Register Read
        input       logic [7 : 0]                               pattern_a,
        input       logic [7 : 0]                               pattern_b,
        // Rettention Register Read
        input       logic [31 : 0]                              rettention_1,
        input       logic [31 : 0]                              rettention_2,
        // Results and Error Vectors
        output      logic [31 : 0]                              test_error_value,
        output      logic [31 : 0]                              test_error_address,
        output      logic [31 : 0]                              test_result_value,
        output      logic [31 : 0]                              test_progress_value,
        output      logic [31 : 0]                              test_expected_value,
        output      logic [31 : 0]                              test_observed_value,
        output      logic [31 : 0]                              crc_result,
        // Memory Clear Trigger
        input       logic                                       mem_clr_req,
        input       logic [G_NUM_CHANNELS-1 : 0]                mem_clr_chnls,
        output      logic                                       mem_clr_gnt,
        output      logic                                       running_clr,

        // Rubbish
        input       logic [7 : 0]                               rubbish
    );

    logic[G_MEM_WIDTH_MAX-1 : 0] expdata_chnl_masks [G_NUM_CHANNELS];

    genvar chnl;
    generate
        for ( chnl = 0; chnl < G_NUM_CHANNELS; chnl++ ) begin
            always_comb begin
                expdata_chnl_masks[chnl] = '0;
                expdata_chnl_masks[chnl][G_MEM_WIDTHS[chnl]-1:0] = '1;
            end
        end
    endgenerate

    ////////////////////////////////////////////////////////////////////////////////////////////////
    //  Internal Signals
    ////////////////////////////////////////////////////////////////////////////////////////////////

    /***********************************************************************************************
    *   Address Counter Control and Data
    ***********************************************************************************************/
    logic [$clog2(G_MEM_DEPTH_MAX) : 0]         addrcnt_preset;
    logic                                       addrcnt_preset_en;
    logic                                       addrcnt_en;
    logic                                       ctrl_addrcnt_en;
    logic                                       crc_addrcnt_en;
    logic                                       addrcnt_dir;
    logic [$clog2(G_MEM_DEPTH_MAX) : 0]         addrcnt;
    logic                                       addrcnt_atmin;
    logic                                       addr_sel;

    /***********************************************************************************************
    *   Expected Data
    ***********************************************************************************************/
    logic [7:0]                                     expdata_byte;
    logic [G_MEM_WIDTH_MAX-1 : 0]                   expdata_wide;
    logic [`high_multiple32(G_MEM_WIDTH_MAX)-1 : 0] expdata_wide32;

    /***********************************************************************************************
    *   Enables and Chip Selects
    ***********************************************************************************************/
    logic [G_NUM_CHANNELS-1 : 0]                channel_en;
    logic                                       clk_en;
    logic                                       cs_en_ctrl;
    logic                                       cs_en_crc;
    logic                                       ctrl_sel;
    logic                                       cs_en;
    logic [G_NUM_CHANNELS-1 : 0]                cs;
    logic                                       osig_reg_en;
    logic                                       no_channel_enable;
    logic                                       result_reg_en;
    logic                                       error_reg_en;
    logic                                       regs_prepare;
    logic                                       one_hot_en;
    logic [G_NUM_CHANNELS-1 : 0]                mem_sel_enabled_intern;
    logic                                       mem_sel_enabled_src;

    /***********************************************************************************************
    *   Error Vectors and Results
    ***********************************************************************************************/
    logic [G_NUM_CHANNELS-1 : 0]                err_vec;
    logic                                       err;
    logic                                       err_update;
    logic                                       err_clr;

    /***********************************************************************************************
    *   Write Data
    ***********************************************************************************************/
    logic [7:0]                                 wdata_byte;
    logic [G_MEM_WIDTH_MAX-1 : 0]               wdata_wide;
    logic                                       write;

    /***********************************************************************************************
    *   Read Data
    ***********************************************************************************************/
    logic [G_MEM_WIDTH_MAX-1 : 0]                   single_channel_rdata;
    logic [`high_multiple32(G_MEM_WIDTH_MAX)-1:0]   rdata_word;
    logic                                           ctrl_rdata_reg_en;
    logic                                           crc_rdata_reg_en;
    logic                                           rdata_reg_en;
    logic                                           crc_rdata_reg_shr8;
    logic [G_MEM_WIDTH_MAX-1 : 0]                   rdata_reordered [G_NUM_CHANNELS-1 : 0];
    logic [$clog2(G_NUM_CHANNELS)-1 : 0]            mem_sel_bin;

    /***********************************************************************************************
    *   CRC Control and Data
    ***********************************************************************************************/
    logic                                       crc_req;
    logic                                       crc_gnt;
    logic [$clog2(G_MEM_WIDTH_MAX):0]           single_channel_word_width;

    /***********************************************************************************************
    *   Progress
    ***********************************************************************************************/
    logic                                       running;

    logic                                       data_index_in_range;

    ////////////////////////////////////////////////////////////////////////////////////////////////
    //  Module Instantiation
    ////////////////////////////////////////////////////////////////////////////////////////////////

    /***********************************************************************************************
    *   Controller
    ***********************************************************************************************/
    mbist_controller #(
        .G_MEM_DEPTH_MAX            (G_MEM_DEPTH_MAX)
    ) controller_inst (
        .clk_sys                    (clk_sys),
        .rst                        (rst),
        // Config Register Read
        .i_config_mbist_en          (config_mbist_en),
        .i_config_mode              (config_mode),
        .i_config_test_type         (config_test_type),
        // Status Register Set/Clear
        .o_status_done_hwset        (status_done_hwset),
        .o_status_done_hwclr        (status_done_hwclr),
        .o_status_paused_hwset      (status_paused_hwset),
        .o_status_paused_hwclr      (status_paused_hwclr),
        // Command Register Read/Clear
        .i_command_prepare          (command_prepare),
        .o_command_prepare_hwclr    (command_prepare_hwclr),
        .i_command_start            (command_start),
        .o_command_start_hwclr      (command_start_hwclr),
        .i_command_continue         (command_continue),
        .o_command_continue_hwclr   (command_continue_hwclr),
        // Pattern Register Read
        .i_pattern_a                (pattern_a),
        .i_pattern_b                (pattern_b),
        // Rettention Register Read
        .i_rettention_1             (rettention_1),
        .i_rettention_2             (rettention_2),
        // Write Data
        .o_wdata_byte               (wdata_byte),
        .o_write                    (write),
        // Expected Data
        .o_expdata_byte             (expdata_byte),
        // Enables
        .o_cs_en                    (cs_en_ctrl),
        .o_ctrl_sel                 (ctrl_sel),
        .o_rdata_reg_en             (ctrl_rdata_reg_en),
        .o_clk_en                   (clk_en),
        .o_osig_reg_en              (osig_reg_en),
        // Error Vectors
        .i_err                      (err),
        .o_err_update               (err_update),
        .o_err_clr                  (err_clr),
        .o_result_reg_en            (result_reg_en),
        .o_error_reg_en             (error_reg_en),
        .o_regs_prepare             (regs_prepare),
        // Address Counter Control and Data
        .o_addrcnt_preset           (addrcnt_preset),
        .o_addrcnt_preset_en        (addrcnt_preset_en),
        .o_addrcnt_en               (ctrl_addrcnt_en),
        .o_addrcnt_dir              (addrcnt_dir),
        .o_addr_sel                 (addr_sel),
        .i_addrcnt                  (addrcnt),
        .i_addrcnt_atmin            (addrcnt_atmin),
        .i_no_channel_enable        (no_channel_enable),
        // CRC Handshake
        .o_crc_req                  (crc_req),
        .i_crc_gnt                  (crc_gnt),
        // Progress
        .o_running                  (running),
        .o_running_clr              (running_clr),
        // Memory Clear Trigger
        .i_mem_clr_req              (mem_clr_req),
        .o_mem_sel_enabled_src      (mem_sel_enabled_src),
        .o_mem_clr_gnt              (mem_clr_gnt),
        // Rubbish
        .i_rubbish                  (rubbish)
    );

    /***********************************************************************************************
    *   Addres Counter
    ***********************************************************************************************/
    assign addrcnt_en = (ctrl_sel == C_SEL_CTRL) ? ctrl_addrcnt_en : crc_addrcnt_en;

    mbist_addr_cnt #(
        .G_MEM_DEPTH_MAX        (G_MEM_DEPTH_MAX)
    ) addr_cnt_inst (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        // Preset
        .i_addrcnt_preset       (addrcnt_preset),
        .i_addrcnt_preset_en    (addrcnt_preset_en),
        // Enable and Direction
        .i_addrcnt_en           (addrcnt_en),
        .i_addrcnt_dir          (addrcnt_dir),
        // Address
        .o_addrcnt              (addrcnt),
        .o_addrcnt_atmin        (addrcnt_atmin)
    );

    /***********************************************************************************************
    *   Data Wider - 1 byte (A/B) is widen to gmax(G_MEM_WIDTHS) for wdata
    ***********************************************************************************************/
    mbist_data_wider #(
        .G_WIDTH                (G_MEM_WIDTH_MAX)
    ) wdata_wider_inst (
        .i_data_byte            (wdata_byte),
        .o_data_wide            (wdata_wide)
    );

    /***********************************************************************************************
    *   Output Signal Register (wdata, chip-select, write)
    ***********************************************************************************************/
    mbist_osig_reg #(
        .G_WDATA_WIDTH          (G_MEM_WIDTH_MAX),
        .G_NUM_CHANNELS         (G_NUM_CHANNELS)
    ) osig_reg_inst (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        // Enable
        .i_en                   (osig_reg_en),
        // Write Data
        .i_mbist_wdata          (wdata_wide),
        .o_mbist_wdata          (mbist_wdata),
        // Chip Select
        .i_mbist_cs             (cs),
        .o_mbist_cs             (mbist_cs),
        // Write Enable
        .i_mbist_write          (write),
        .o_mbist_write          (mbist_write)
    );

    /***********************************************************************************************
    *   Read Data Reorder
    ***********************************************************************************************/
    mbist_rdata_reorder #(
        .G_NUM_CHANNELS         (G_NUM_CHANNELS),
        .G_MEM_WIDTHS           (G_MEM_WIDTHS),
        .G_MEM_WIDTH_SUM        (G_MEM_WIDTH_SUM),
        .G_MEM_WIDTH_MAX        (G_MEM_WIDTH_MAX)
    ) rdata_reorder_inst (
        .i_rdata                (mbist_rdata),
        .o_rdata_reordered      (rdata_reordered)
    );

    /***********************************************************************************************
    *   MemSel One-Hot to MemSel Bin Controller
    ***********************************************************************************************/
    assign mem_sel_enabled_intern = mem_sel_enabled_src == C_MSES_SW
        ? mem_sel_enabled
        : mem_clr_chnls;

    assign one_hot_en = ( ( config_mode == C_FA_MODE ) | ( config_test_type == C_TST_CRC ) && running );
    one_hot_to_bin #(
        .G_WIDTH_IN             (G_NUM_CHANNELS),
        .G_WIDTH_OUT            ($clog2(G_NUM_CHANNELS))
    ) oh2b_inst (
        .data_in                (mem_sel_enabled_intern),
        .en                     (one_hot_en),
        .data_out               (mem_sel_bin)
    );

    /***********************************************************************************************
    *   Data Register for Read Data, used in FA and CRC mode.
    ***********************************************************************************************/
    assign rdata_reg_en = (ctrl_sel == C_SEL_CTRL) ? ctrl_rdata_reg_en : crc_rdata_reg_en;
    assign single_channel_rdata = rdata_reordered[mem_sel_bin];

    mbist_data_reg #(
        .G_WIDTH                (G_MEM_WIDTH_MAX)
    ) rdata_reg_inst (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .i_en                   (rdata_reg_en),
        .i_shr8                 (crc_rdata_reg_shr8),
        .i_data                 (single_channel_rdata),
        .o_data                 (rdata_word)
    );

    /***********************************************************************************************
    *   Data Wider - 1 byte (A/B) is widen to G_MEM_WIDTHS_MAX for expected rdata.
    ***********************************************************************************************/
    mbist_data_wider #(
        .G_WIDTH                (G_MEM_WIDTH_MAX)
    ) expdata_wider_inst (
        .i_data_byte            (expdata_byte),
        .o_data_wide            (expdata_wide)
    );

    /***********************************************************************************************
    *   Data Checker
    ***********************************************************************************************/
    mbist_data_checker #(
        .G_NUM_CHANNELS         (G_NUM_CHANNELS),
        .G_MEM_WIDTHS           (G_MEM_WIDTHS),
        .G_MEM_WIDTH_MAX        (G_MEM_WIDTH_MAX),
        .G_MEM_WIDTH_SUM        (G_MEM_WIDTH_SUM)
    ) data_checker_inst (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        // Data to Check
        .i_dtch_expdata_wide    (expdata_wide),
        .i_dtch_rdata_reordered (rdata_reordered),
        .i_dtch_channel_en      (channel_en),
        // Error Vectors
        .i_dtch_update          (err_update),
        .i_dtch_clr             (err_clr),
        .o_dtch_err_vec         (err_vec),
        .o_dtch_err             (err)
    );

    /***********************************************************************************************
    *   Clock Controller
    ***********************************************************************************************/
    mbist_clock_ctrl #(
        .G_NUM_CHANNELS         (G_NUM_CHANNELS)
    ) clock_ctrl_inst (
        .clk_sys                (clk_sys),
        .i_channel_sel          (mem_sel_enabled_intern),
        .i_en                   (clk_en),
        .o_clk                  (mbist_clk)
    );

    /***********************************************************************************************
    *   Channel Controller
    ***********************************************************************************************/
    assign cs_en = (ctrl_sel == C_SEL_CTRL) ? cs_en_ctrl : cs_en_crc;

    mbist_channel_ctrl #(
        .G_NUM_CHANNELS         (G_NUM_CHANNELS),
        .G_MEM_DEPTHS           (G_MEM_DEPTHS),
        .G_ADDR_WIDTH           ($clog2(G_MEM_DEPTH_MAX))
    ) channel_ctrl (
        .i_addr                 (addrcnt),
        .i_en                   (cs_en),
        .i_channel_sel          (mem_sel_enabled_intern),
        .o_cs                   (cs),
        .o_channel_en           (channel_en)
    );

    assign no_channel_enable = (channel_en == 0);

    /***********************************************************************************************
    *   CRC Core
    ***********************************************************************************************/
    assign single_channel_word_width = $unsigned(G_MEM_WIDTHS[mem_sel_bin]);

    mbist_crc #(
        .G_MEM_WIDTH_MAX        (G_MEM_WIDTH_MAX),
        .G_MEM_DEPTH_MAX        (G_MEM_DEPTH_MAX)
    ) crc_inst (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        // Handshake
        .i_crc_req              (crc_req),
        .o_crc_gnt              (crc_gnt),
        // Memory Dimensions
        .i_crc_word_width       (single_channel_word_width),
        .i_addrcnt_atmax        (no_channel_enable),
        // Address and Data
        .i_crc_byte             (rdata_word[7:0]),
        .o_addrcnt_en           (crc_addrcnt_en),
        .o_rdata_reg_en         (crc_rdata_reg_en),
        .o_rdata_reg_shr8       (crc_rdata_reg_shr8),
        .o_crc_cs               (cs_en_crc),
        .o_crc_result           (crc_result)
    );

    /***********************************************************************************************
    *   Result and Error Register
    ***********************************************************************************************/
    mbist_result_reg #(
        .G_WIDTH                (G_NUM_CHANNELS)
    ) result_reg_inst (
        .clk_sys                (clk_sys),
        .rst                    (rst),

        .i_en                   (result_reg_en),
        .i_prepare              (regs_prepare),
        .i_mem_sel_enabled      (mem_sel_enabled),
        .i_err_vec              (err_vec),
        .o_result               (test_result_value)
    );

    mbist_error_reg #(
        .G_WIDTH                (G_NUM_CHANNELS)
    ) error_reg_inst (
        .clk_sys                (clk_sys),
        .rst                    (rst),

        .i_en                   (error_reg_en),
        .i_prepare              (regs_prepare),
        .i_mem_sel_enabled      (mem_sel_enabled),
        .i_err_vec              (err_vec),
        .o_error                (test_error_value)
    );

    /***********************************************************************************************
    *   Final Assignments
    ***********************************************************************************************/

    assign mbist_addr = addrcnt;

    always_comb begin
        test_error_address = '0;
        if ( running & status_paused_r ) begin
            test_error_address[$clog2(G_MEM_DEPTH_MAX)-1:0] = addrcnt;
        end
    end

    always_comb begin
        if ( running && mem_sel_enabled_src == C_MSES_SW) begin
            test_progress_value = '0;
            test_progress_value[G_NUM_CHANNELS-1:0] = mem_sel_enabled;
        end else begin
            test_progress_value = '0;
        end
    end

    assign data_index_in_range = (int'(config_data_index) * 32) < (`high_multiple32(G_MEM_WIDTH_MAX));

    always_comb begin
        test_observed_value  = '0;
        if ( running & status_paused_r & data_index_in_range) begin
            test_observed_value  = rdata_word[int'(config_data_index)*32 +: 32];
        end
    end

    always_comb begin
        expdata_wide32 = '0;
        expdata_wide32[G_MEM_WIDTH_MAX-1 : 0] = expdata_wide & expdata_chnl_masks[mem_sel_bin];
        if ( running & status_paused_r & data_index_in_range)  begin
            test_expected_value = expdata_wide32[int'(config_data_index)*32 +: 32];
        end else begin
            test_expected_value = '0;
        end
    end

endmodule