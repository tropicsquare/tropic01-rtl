/**************************************************************************************************
* SoC controller - Register map wrapper around generated register map
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module soc_ctrl_reg_map import soc_ctrl_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clocking and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys_bus,
        input  logic                            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB bus
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            ahb_hsel,
        input  logic                            ahb_hwrite,
        input  logic [15:0]                     ahb_haddr,
        input  logic [2:0]                      ahb_hsize,
        input  logic [31:0]                     ahb_hwdata,
        input  logic [1:0]                      ahb_htrans,
        input  logic                            ahb_hready,

        output logic                            ahb_hready_out,
        output logic [31:0]                     ahb_hrdata,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map inputs / outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock configuration
        output logic                            soctrl_cfg_osc_en,
        output logic                            soctrl_cfg_div_2,
        output logic                            soctrl_cfg_sck_nreq_en,
        output logic                            soctrl_cfg_grst,
        output logic [C_SCTRL_CLK_EN_BITS-1:0]  soctrl_cfg_clk_en,
        output logic [C_SCTRL_CLK_EN_BITS-1:0]  soctrl_cfg_clk_src,

        // PAD configuration (from Soc Controller)
        output logic                            pad_cfg_spi_pd,
        output logic [1:0]                      pad_cfg_spi_ds,
        output logic                            pad_cfg_spi_smt,
        output logic                            pad_cfg_spi_sdo_pd,
        output logic                            pad_cfg_tpdi_pd,
        output logic [1:0]                      pad_cfg_tpdi_ds,
        output logic [1:0]                      pad_cfg_gpo_ds,
        output logic                            pad_cfg_tpdi_smt,
        output logic [24:1]                     pad_cfg_iddq,
        output logic                            iddq_mode_en,

        // CPU / SPECT control stuff address
        output logic [3:0]                      cpuss_fetch_enable,
        output logic [31:0]                     cpuss_boot_addr,
        output logic [15:0]                     spect_start_addr,

        // GPO observation mux
        output logic [5:0]                      gpo_0_src,
        output logic                            gpo_0_div_en,
        output logic [1:0]                      gpo_0_div_fact,
        output logic                            gpo_0_val,
        output logic [5:0]                      gpo_1_src,
        output logic                            gpo_1_val,
        output logic [5:0]                      gpo_2_src,
        output logic                            gpo_2_val,
        output logic [5:0]                      gpo_3_src,
        output logic                            gpo_3_val,
        output logic                            gpo_4_val,
        output logic [4:0]                      gpo_int_index,
        output logic [7:0]                      gpo_puf_index,
        output logic [5:0]                      gpo_alarm_index,

        // Power management, Bedrock
        output logic [3:0]                      bd_debug_mode,
        output logic [3:0]                      bd_analog_out_sel,
        output logic [3:0]                      bd_digital_out_sel,
        output logic                            pm_bg_test,
        output logic                            pm_vdd_2v5_0_ena,
        output logic                            pm_vdd_1v7_0_ena,
        output logic                            pm_vdd_1v7_1_ena,
        output logic                            pm_vref_1v0_0_ena,
        output logic [1:0]                      pm_vdd_1v2_0_ctrl_imax,
        output logic                            pm_vdd_2v5_0_stby,
        output logic [3:0]                      pm_tr_vdd_ana_1,
        output logic [3:0]                      pm_tr_vdd_ana_2,
        output logic [3:0]                      pm_tr_vdd_1v2_int,
        output logic [3:0]                      pm_tr_vdd_1v2_0,
        output logic [3:0]                      pm_tr_vdd_2v5_0,
        output logic [3:0]                      pm_tr_vdd_1v7_0,
        output logic [3:0]                      pm_tr_vdd_1v7_1,
        output logic [3:0]                      pm_tr_vref_1v0_0,
        output logic                            pm_vdd_1v2_shift,
        output logic                            pm_vdd_1v7_shift,
        output logic                            pm_porlow_1v2,
        output logic                            pm_porlow_1v7,
        output logic [3:0]                      pm_rfu,
        output logic [3:0]                      pm_sl_vdd_1v2_0_ena,
        output logic [2:0]                      pm_sl_vdd_2v5_0_ena,
        output logic [2:0]                      pm_sl_vdd_1v7_0_ena,
        output logic [2:0]                      pm_sl_vdd_1v7_1_ena,
        output logic                            pm_on_clr,
        output logic                            wake_up_clr,
        input  logic                            wake_up,

        // User triggered reset
        output logic [C_SCTRL_UTRESET_BITS-1:0] utreset,

        // Manufacturing support
        input  logic                            flash_test_mode,
        input  logic                            scan_mode,

        // Revision code inputs/outputs
        input  logic [3:0]                      soctrl_rev_code,

        // Others
        output logic                            bit_flip_err
    );

    // Clock gating of register map
    logic                                   clk_sys_reg_map;
    logic                                   gclk_en;

    // GIT_HASH register
    logic [31:0]                            git_hash;

    // CLK_EN register
    logic [C_SCTRL_CLK_EN_BITS-1:0]         clk_en_q;
    logic [C_SCTRL_CLK_EN_BITS-1:0]         clk_en_d;
    logic                                   clk_en_we;

    logic [31:0]                            h2d_r_clk_en_r;
    logic [31:0]                            h2d_r_clk_src_r;
    logic [31:0]                            d2h_r_clk_en_w;
    logic [31:0]                            d2h_r_clk_src_w;

    // CLK_SRC register
    logic [C_SCTRL_CLK_EN_BITS-1:0]         clk_src_q;
    logic [C_SCTRL_CLK_EN_BITS-1:0]         clk_src_d;
    logic                                   clk_src_we;

    // CPU_CONTROL register
    logic [31:0]                            cpuss_control_w;
    logic                                   cpuss_control_we;

    // UTRESET
    logic [31:0]                            utreset_w;
    logic [C_SCTRL_UTRESET_BITS-1:0]        utreset_d;
    logic [C_SCTRL_UTRESET_BITS-1:0]        utreset_q;
    logic                                   utreset_we;
    logic                                   utreset_we_q;
    logic                                   utreset_ce;
    logic                                   clk_sys_utreset;

    // PWR_ENA
    logic [31:0]                            pwr_ena_w;
    logic [31:0]                            pwr_ena_r;
    logic                                   pwr_ena_we;
    logic [C_PWR_ENA_BITS-1:0]              pwr_ena_q;
    logic                                   clk_sys_pwr_ena;

    // Bit flip error detection
    logic                                   bit_flip_err_fetch_en;
    logic                                   bit_flip_err_pwr_ena;
    logic                                   bit_flip_err_utreset;
    logic [C_SCTRL_CLK_EN_BITS-1:0]         bit_flip_err_clk_src;
    logic                                   bit_flip_err_clk_en;

    genvar                                  i;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Generated register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    soc_ctrl_pio soc_ctrl_pio_inst (
        .uclk                                   (clk_sys_bus),
        .gclk                                   (clk_sys_reg_map),
        .gclk_en                                (gclk_en),
        .reset                                  (rst),

        // Register map inputs
        .h2l_r_block_id_f_id_code_w             (C_SCTRL_ID_CODE),
        .h2l_r_block_id_f_rev_code_w            (soctrl_rev_code),
        .h2l_r_git_hash_f_git_hash_val_w        (git_hash),
        .h2d_r_clk_en_r                         (h2d_r_clk_en_r),
        .r_clk_en_hready                        (1'b1),
        .h2d_r_clk_src_r                        (h2d_r_clk_src_r),

        .r_utreset_hready                       (1'b1),
        .h2d_r_pwr_ena_r                        (pwr_ena_r),
        .r_pwr_ena_hready                       (1'b1),
        .r_clk_src_hready                       (1'b1),
        .h2d_r_cpuss_control_r                  ({28'b0000000000000000000000000000, cpuss_fetch_enable}),
        .r_cpuss_control_hready                 (1'b1),

        .ahb_hwdata                             (ahb_hwdata),
        .ahb_hsel                               (ahb_hsel),
        .ahb_hwrite                             (ahb_hwrite),
        .ahb_haddr                              (ahb_haddr[7:2]),
        .ahb_hsize                              (ahb_hsize),
        .ahb_htrans                             (ahb_htrans),
        .ahb_hready_in                          (ahb_hready),

        // Register map output
        .l2h_r_clk_cfg_f_oscen_r                (soctrl_cfg_osc_en),
        .l2h_r_clk_cfg_f_clkdiv_r               (soctrl_cfg_div_2),
        .l2h_r_clk_cfg_f_sck_nreq_en_r          (soctrl_cfg_sck_nreq_en),
        .l2h_r_clk_cfg_f_grst_r                 (soctrl_cfg_grst),
        .l2h_r_clk_cfg_f_gpo0_div_en_r          (gpo_0_div_en),
        .l2h_r_clk_cfg_f_gpo0_div_fact_r        (gpo_0_div_fact),

        .d2h_r_clk_en_w                         (d2h_r_clk_en_w),
        .d2h_r_clk_en_we                        (clk_en_we),
        .d2h_r_clk_en_re                        (),
        .d2h_r_clk_src_w                        (d2h_r_clk_src_w),
        .d2h_r_clk_src_we                       (clk_src_we),
        .d2h_r_clk_src_re                       (),
        .d2h_r_utreset_w                        (utreset_w),
        .d2h_r_utreset_we                       (utreset_we),
        .d2h_r_pwr_ena_w                        (pwr_ena_w),
        .d2h_r_pwr_ena_we                       (pwr_ena_we),
        .d2h_r_pwr_ena_re                       (),
        .l2h_r_pwr_cfg_f_vdd_1v2_0_ctrl_imax_r  (pm_vdd_1v2_0_ctrl_imax),
        .l2h_r_pwr_cfg_f_vdd_2v5_0_stdby_r      (pm_vdd_2v5_0_stby),
        .l2h_r_pwr_cfg_f_sl_vdd_1v2_0_r         (pm_sl_vdd_1v2_0_ena),
        .l2h_r_pwr_cfg_f_sl_vdd_2v5_0_r         (pm_sl_vdd_2v5_0_ena),
        .l2h_r_pwr_cfg_f_sl_vdd_1v7_0_r         (pm_sl_vdd_1v7_0_ena),
        .l2h_r_pwr_cfg_f_sl_vdd_1v7_1_r         (pm_sl_vdd_1v7_1_ena),
        .l2h_r_pwr_cfg_f_porlow_1v2_r           (pm_porlow_1v2),
        .l2h_r_pwr_cfg_f_porlow_1v7_r           (pm_porlow_1v7),
        .l2h_r_pwr_cfg_f_pm_rfu_r               (pm_rfu),
        .l2h_r_pwr_trim_f_tr_vdd_ana_1_r        (pm_tr_vdd_ana_1),
        .l2h_r_pwr_trim_f_tr_vdd_ana_2_r        (pm_tr_vdd_ana_2),
        .l2h_r_pwr_trim_f_tr_vdd_1v2_0_r        (pm_tr_vdd_1v2_0),
        .l2h_r_pwr_trim_f_tr_vdd_1v2_int_r      (pm_tr_vdd_1v2_int),
        .l2h_r_pwr_trim_f_tr_vdd_1v7_0_r        (pm_tr_vdd_1v7_0),
        .l2h_r_pwr_trim_f_tr_vdd_1v7_1_r        (pm_tr_vdd_1v7_1),
        .l2h_r_pwr_trim_f_tr_vref_1v0_0_r       (pm_tr_vref_1v0_0),
        .l2h_r_pwr_trim_f_tr_vdd_2v5_0_r        (pm_tr_vdd_2v5_0),
        .l2h_r_pwr_test_f_vdd_1v2_shift_r       (pm_vdd_1v2_shift),
        .l2h_r_pwr_test_f_vdd_1v7_shift_r       (pm_vdd_1v7_shift),
        .l2h_r_pwr_test_f_bg_test_r             (pm_bg_test),
        .l2h_r_pwr_test_f_debug_mode_r          (bd_debug_mode),
        .l2h_r_pwr_test_f_analog_out_sel_r      (bd_analog_out_sel),
        .l2h_r_pwr_test_f_digital_out_sel_r     (bd_digital_out_sel),

        .l2h_r_pin_pd_f_spi_pd_r                (pad_cfg_spi_pd),
        .l2h_r_pin_pd_f_tpdi_pd_r               (pad_cfg_tpdi_pd),
        .l2h_r_pin_pd_f_spi_sdo_pd_r            (pad_cfg_spi_sdo_pd),
        .l2h_r_pin_smt_f_spi_smt_r              (pad_cfg_spi_smt),
        .l2h_r_pin_smt_f_tpdi_smt_r             (pad_cfg_tpdi_smt),
        .l2h_r_pin_ds_f_spi_ds_r                (pad_cfg_spi_ds),
        .l2h_r_pin_ds_f_tpdi_ds_r               (pad_cfg_tpdi_ds),
        .l2h_r_pin_ds_f_gpo_ds_r                (pad_cfg_gpo_ds),

        .l2h_r_pin_iddq_f_iddq_sel_r            (pad_cfg_iddq),
        .l2h_r_pin_iddq_f_iddq_mode_en_r        (iddq_mode_en),

        // Intentionally unconnected, RFU flops for ECO
        .l2h_r_rfu_0_f_rfu_0_r                  (),
        .l2h_r_rfu_1_f_rfu_1_r                  (),
        .l2h_r_rfu_2_f_rfu_2_r                  (),
        .l2h_r_rfu_3_f_rfu_3_r                  (),

        .d2h_r_cpuss_control_w                  (cpuss_control_w),
        .d2h_r_cpuss_control_we                 (cpuss_control_we),
        .d2h_r_cpuss_control_re                 (),
        .l2h_r_cpuss_boot_addr_f_cbaddr_r       (cpuss_boot_addr),
        .l2h_r_spect_boot_addr_f_sbaddr_r       (spect_start_addr),

        .l2h_r_gpo_ctrl_1_f_gpo0_src_r          (gpo_0_src),
        .l2h_r_gpo_ctrl_1_f_gpo0_val_r          (gpo_0_val),
        .l2h_r_gpo_ctrl_1_f_gpo1_src_r          (gpo_1_src),
        .l2h_r_gpo_ctrl_1_f_gpo1_val_r          (gpo_1_val),
        .l2h_r_gpo_ctrl_1_f_gpo2_src_r          (gpo_2_src),
        .l2h_r_gpo_ctrl_1_f_gpo2_val_r          (gpo_2_val),
        .l2h_r_gpo_ctrl_1_f_gpo3_src_r          (gpo_3_src),
        .l2h_r_gpo_ctrl_1_f_gpo3_val_r          (gpo_3_val),
        .l2h_r_gpo_ctrl_2_f_gpo4_val_r          (gpo_4_val),
        .l2h_r_gpo_ctrl_2_f_gpo_int_index_r     (gpo_int_index),
        .l2h_r_gpo_ctrl_2_f_gpo_puf_index_r     (gpo_puf_index),
        .l2h_r_gpo_ctrl_2_f_gpo_alarm_index_r   (gpo_alarm_index),

        .ahb_hready                             (ahb_hready_out),
        .ahb_hrdata                             (ahb_hrdata)
    );

    always_comb
    begin
        // CLK_EN bits are on C_SCTRL_CLK_EN_BITS-1:0
        h2d_r_clk_en_r = '0;
        h2d_r_clk_en_r[C_SCTRL_CLK_EN_BITS-1:0] = clk_en_q;
        clk_en_d = d2h_r_clk_en_w[C_SCTRL_CLK_EN_BITS-1:0];

        // CLK_EN bits are on C_SCTRL_CLK_EN_BITS-1:0, but only bits in C_SCTRL_CLK_SRC_MASK are present
        h2d_r_clk_src_r = '0;
        h2d_r_clk_src_r[C_SCTRL_CLK_EN_BITS-1:0] = clk_src_q;
        clk_src_d = d2h_r_clk_src_w[C_SCTRL_CLK_EN_BITS-1:0];
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock gating of register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_reg_map_inst(
        .clk_in     (clk_sys_bus),
        .clk_en     (gclk_en),
        .tst_en     (scan_mode),

        .clk_out    (clk_sys_reg_map)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // GIT_HASH register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    socctrl_git_hash socctrl_git_hash_inst(
        .git_hash   (git_hash)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Tripple majority registers for CLK_EN and CLK_SRC registers
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // CLK_EN
    tr_maj_edet_reg_ce_vect #(
        .G_RESET_VALUE      (C_SCTRL_CLK_EN_RST_VAL),
        .G_WIDTH            (C_SCTRL_CLK_EN_BITS)
    ) tr_maj_edet_reg_ce_vect_clk_en_inst (
        .clk                (clk_sys_bus),
        .rst                (rst),
        .clk_en             (clk_en_we),

        .data_in            (clk_en_d),
        .data_out           (clk_en_q),

        .err_out            (bit_flip_err_clk_en)
    );

    // CLK_SRC
    generate
        for (i=0; i<C_SCTRL_CLK_EN_BITS; i++) begin : g_clock_chn
            if (C_SCTRL_CLK_SRC_MASK[i] == 1'b1) begin : g_steal_enabled

                tr_maj_edet_reg_ce #(
                    .G_RESET_VALUE      (1'b1)
                ) tr_maj_edet_reg_ce_inst (
                    .clk                (clk_sys_bus),
                    .rst                (rst),
                    .clk_en             (clk_src_we),

                    .data_in            (clk_src_d[i]),
                    .data_out           (clk_src_q[i]),

                    .err_out            (bit_flip_err_clk_src[i])
                );

            end

            if (C_SCTRL_CLK_SRC_MASK[i] == 1'b0) begin : g_steal_disabled
                assign clk_src_q[i] = 1'b0;
                assign bit_flip_err_clk_src[i] = 1'b0;
            end
        end
    endgenerate;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Tripple majority register for user triggered reset
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (i=0; i<C_SCTRL_UTRESET_BITS; i++) begin
            assign utreset_d[i] = utreset_we & utreset_w[i];
        end
    endgenerate;

    tr_maj_edet_reg_vect #(
        .G_RESET_VALUE      ({C_SCTRL_UTRESET_BITS{1'b0}}),
        .G_WIDTH            (C_SCTRL_UTRESET_BITS)
    ) tr_maj_edet_reg_vect_utreset_inst (
        .clk                (clk_sys_utreset),
        .rst                (rst),

        .data_in            (utreset_d),
        .data_out           (utreset_q),

        .err_out            (bit_flip_err_utreset)
    );

    always_ff @(posedge clk_sys_bus or posedge rst)
    begin
        if (rst) begin
            utreset_we_q <= 1'b0;
        end else begin
            utreset_we_q <= utreset_we;
        end
    end

    // Enable clocks when writing the register and one cycle later to allow clearing it!
    assign utreset_ce = utreset_we_q | utreset_we;

    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("LOGIC")
    ) clk_gate_latch_and_dft_utreset_inst (
        .clk_in     (clk_sys_bus),
        .clk_en     (utreset_ce),
        .tst_en     (scan_mode),

        .clk_out    (clk_sys_utreset)
    );

    assign utreset = utreset_q;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Tripple majority registers for PWR_ENA register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tr_maj_edet_reg_ce_vect #(
        .G_RESET_VALUE      (C_PWR_ENA_RST_VAL),
        .G_WIDTH            (C_PWR_ENA_BITS)
    ) tr_maj_edet_reg_vect_pwr_ena_inst (
        .clk                (clk_sys_pwr_ena),
        .rst                (rst),
        .clk_en             (pwr_ena_we),

        .data_in            (pwr_ena_w[C_PWR_ENA_BITS-1:0]),
        .data_out           (pwr_ena_q),

        .err_out            (bit_flip_err_pwr_ena)
    );

    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_pwr_ena_inst (
        .clk_in     (clk_sys_bus),
        .clk_en     (pwr_ena_we),
        .tst_en     (scan_mode),

        .clk_out    (clk_sys_pwr_ena)
    );


    always_comb
    begin
        pwr_ena_r = '0;
        pwr_ena_r[C_PWR_ENA_BITS-1:0] = pwr_ena_q;
        pwr_ena_r[C_PWR_WAKE_UP_BIT] = wake_up;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Gating to 1 of Power supplies
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign pm_vdd_2v5_0_ena  =                            pwr_ena_q[C_PWR_ENA_VDD_2V5_BIT];
    assign pm_vdd_1v7_0_ena  = (flash_test_mode) ? 1'b1 : pwr_ena_q[C_PWR_ENA_VDD_1V7_0_BIT];
    assign pm_vdd_1v7_1_ena  = (flash_test_mode) ? 1'b1 : pwr_ena_q[C_PWR_ENA_VDD_1V7_1_BIT];
    assign pm_vref_1v0_0_ena = (flash_test_mode) ? 1'b1 : pwr_ena_q[C_PWR_ENA_VREF_1V0_BIT];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Power-management disable bit
    //
    // pm_on_clr goes directly to analog Wake-up detector where it clears enable bit of Power
    // management, and whole logic is powered off (Deep Sleep Mode). This signal MUST be 100%
    // glitch free to avoid spurious reset of the power-enable flip-flops in Wake-up detector!
    //
    // Therefore we register this signal by a simple flop. Thus by flipping this single flop we may
    // have a single point of failure (Flipping it will re-power up logic of the chip). However,
    // this trade-off is better than having tripple majority register whose output is combo-logic,
    // and it is not glitch free and thus may cause spurious disables!
    //
    // Similar situation applies also for wake_up_clr!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_bus or posedge rst)
    begin
        if (rst) begin
            pm_on_clr <= 1'b0;
            wake_up_clr <= 1'b0;
        end else begin

            // Writing this bit will cause immediate power-of of the logic. Next time logic
            // wakes-up there will be por_vdd_1v2, and "pm_on_clr" will be reset to 0.
            // Wake-up detector needs to have isolation inside to handle X on "pm_on_clr"
            // while vdd_1v2_0 is ramping up!
            if (pwr_ena_we & pwr_ena_w[C_PWR_PM_ON_CLR_BIT]) begin
                pm_on_clr <= 1'b1;
            end

            if (pwr_ena_we & pwr_ena_w[C_PWR_WAKE_UP_CLR_BIT]) begin
                wake_up_clr <= 1'b1;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Tripple majority registers for CPU_CONTROL register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tr_maj_edet_reg_ce_vect #(
        .G_WIDTH            (4),
        .G_RESET_VALUE      (4'b1010) // Fetch disabled
    ) tr_maj_edet_reg_ce_vect_inst (
        .clk                (clk_sys_bus),
        .rst                (rst),
        .clk_en             (cpuss_control_we),

        .data_in            (cpuss_control_w[3:0]),
        .data_out           (cpuss_fetch_enable),

        .err_out            (bit_flip_err_fetch_en)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Propagation to outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign soctrl_cfg_clk_en = clk_en_q;
    assign soctrl_cfg_clk_src = clk_src_q;

    assign bit_flip_err =
        bit_flip_err_fetch_en   |
        bit_flip_err_pwr_ena    |
        bit_flip_err_utreset    |
        (|bit_flip_err_clk_src) |
        bit_flip_err_clk_en;


endmodule