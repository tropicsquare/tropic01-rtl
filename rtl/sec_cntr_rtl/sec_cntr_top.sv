/**************************************************************************************************
* Security Center - TOP
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_top import sec_cntr_pkg::*; import soc_ctrl_pkg::*; #(
        parameter logic [31:0]                  G_LOCK_KEY
    )(

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys,
        input  logic                            sys_rst_seccntr,
        input  logic                            sys_rst,

        // Generate reset from Security Center Alarm
        output logic [C_SCTRL_UTRESET_BITS-1:0] periph_rst_by_alarm,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Revision code
        ///////////////////////////////////////////////////////////////////////////////////////////
        input logic [3:0]                       sec_cntr_rev_code,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB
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
        // Life-cycle eFuse
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            efuse0_dout,
        output logic                            efuse0_enb,
        output logic                            efuse0_read,
        output logic                            efuse0_program,
        output logic [2:0]                      efuse0_addr,

        input  logic                            efuse1_dout,
        output logic                            efuse1_enb,
        output logic                            efuse1_read,
        output logic                            efuse1_program,
        output logic [2:0]                      efuse1_addr,

        input  logic                            efuse2_dout,
        output logic                            efuse2_enb,
        output logic                            efuse2_read,
        output logic                            efuse2_program,
        output logic [2:0]                      efuse2_addr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI interface to OTP
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            dmi_req,
        input  logic                            dmi_gnt,
        output logic [31:0]                     dmi_wdata,
        input  logic [31:0]                     dmi_rdata,
        output logic [12:0]                     dmi_address,
        output logic [3:0]                      dmi_opcode,
        input  logic                            dmi_error,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // MBIST interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            mbist_clr_req,
        input  logic                            mbist_clr_gnt,
        output logic [14:0]                     mbist_clr_channels,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // PUF Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            puf_rnd,
        output logic [3:0]                      puf_secure_dft,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // PTRNG0 Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            ptrng0_red_enable,
        input  logic                            ptrng0_arb_output,
        input  logic                            ptrng0_dns_output,
        input  logic                            ptrng0_alarm_red,
        input  logic                            ptrng0_alarm,
        output logic                            ptrng0_cfg_lock,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // PTRNG1 Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            ptrng1_red_enable,
        input  logic                            ptrng1_arb_output,
        input  logic                            ptrng1_dns_output,
        input  logic                            ptrng1_alarm_red,
        input  logic                            ptrng1_alarm,
        output logic                            ptrng1_cfg_lock,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Secure Clock Source Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            sc_alea,
        input  logic                            sc_alarm_fm,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Shield Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            shield_cfg_lock,
        output logic                            shield_red_enable,
        input  logic                            shield_alarm_red,
        input  logic                            shield_alarm,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Voltage monitor Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            mon_vcc_ena,
        input  logic                            mon_vcc_low_flag,
        input  logic                            mon_vcc_low_flag_not,
        input  logic                            mon_vcc_high_flag,
        input  logic                            mon_vcc_high_flag_not,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Glitch detector Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            gd_vcc_clear,
        output logic                            gd_vcc_test,
        input  logic                            gd_vcc_flag_neg,
        input  logic                            gd_vcc_flag_neg_not,
        input  logic                            gd_vcc_flag_pos,
        input  logic                            gd_vcc_flag_pos_not,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Temperature sensor
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            ts_clear_high,
        output logic                            ts_clear_low,
        output logic                            ts_ena,
        output logic                            ts_test,
        input  logic                            ts_flag_high,
        input  logic                            ts_flag_high_not,
        input  logic                            ts_flag_low,
        input  logic                            ts_flag_low_not,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Laser detector interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            ld_reset_n,
        output logic                            ld_set_n,

        input  logic                            ld_alm,
        input  logic                            ld_dft,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // EM Pulse Detector interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            empd_alarm,

        output logic                            empd_bad_init_data,
        output logic                            empd_init_ena,
        output logic                            empd_set_n,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // CPU Subsystem Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            cpuss_alert_minor,
        input  logic                            cpuss_alert_major_internal,
        input  logic                            cpuss_alert_major_bus,
        input  logic                            cpuss_double_fault_seen,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Bit-flips from TROPIC digital IP-cores
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            macandd_bit_flip,
        input  logic                            scb_bit_flip_err,
        input  logic                            cpb_bit_flip_err,
        input  logic                            spect_bit_flip_err,
        input  logic                            fss_bit_flip_err,
        input  logic                            edb_bit_flip_err,
        input  logic                            kdb_bit_flip_err,
        input  logic                            otp_bit_flip_err,
        input  logic                            socctrl_bit_flip_err,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Active alarms
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [C_NUM_ALARM_CHANNELS-1:0] alarm_status,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Dynamic power randomization
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Entropy source - Directly from analog
        input  logic                            bd_rng_arbiter_out_1,
        input  logic                            bd_rng_arbiter_out_2,

        // Rubbish data for pre-charge to individual IP Cores
        output logic [31:0]                     rubbish_scb,
        output logic [31:0]                     rubbish_cpb,
        output logic [31:0]                     rubbish_macandd,
        output logic [31:0]                     rubbish_spect,
        output logic [31:0]                     rubbish_kdb,
        output logic [31:0]                     rubbish_fss,
        output logic [31:0]                     rubbish_otp,
        output logic [7:0]                      rubbish_mbist,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interrupt
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            int_scnt_a,
        output logic                            int_scnt_b,
        output logic                            int_scnt_c,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Manufacturing testability and security locking - Gating signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Scan mode input from outside of TASSIC
        input  logic                            scan_mode_from_pad,
        input  logic                            flash_test_mode,
        input  logic                            test_mode,

        // Scan mode for logic
        output logic                            scan_mode,

        // Scan mode for scan chain inputs/outputs
        output logic                            scan_mode_scan_en,
        output logic                            scan_mode_scan_clk_slow,
        output logic                            scan_mode_scan_clk_fast,
        output logic                            scan_mode_scan_rst,
        output logic                            scan_mode_scan_spc,
        output logic                            scan_mode_scan_edt,

        output logic                            scan_mode_scan_in_0,
        output logic                            scan_mode_scan_out_0,

        output logic                            scan_mode_scan_in_1,
        output logic                            scan_mode_scan_out_1,

        output logic                            scan_mode_scan_in_2,
        output logic                            scan_mode_scan_out_2,

        output logic                            scan_mode_scan_in_3,
        output logic                            scan_mode_scan_out_3,

        output logic                            scan_mode_scan_in_4,
        output logic                            scan_mode_scan_out_4,

        output logic                            scan_mode_scan_in_5,
        output logic                            scan_mode_scan_out_5,

        // Locking of GPO observation
        output logic                            gpo_0_en,
        output logic                            gpo_1_en,
        output logic                            gpo_2_en,
        output logic                            gpo_3_en,

        // Lock bus for access to testability features
        output logic [31:0]                     lock_bus,

        // CPU launch infrastructure
        input  logic [3:0]                      cpuss_fetch_enable_soc_ctrl,
        output logic [3:0]                      cpuss_fetch_enable_gated,

        // TPDI bus
        input  logic                            tpdi_lsu_req,
        input  logic [31:0]                     tpdi_lsu_addr,
        input  logic                            tpdi_lsu_we,
        input  logic [31:0]                     tpdi_lsu_wdata,
        input  logic [3:0]                      tpdi_lsu_be,
        output logic                            tpdi_lsu_gnt,
        output logic                            tpdi_lsu_rvalid,
        output logic [31:0]                     tpdi_lsu_rdata,

        output logic                            tpdi_lsu_gated_req,
        output logic [31:0]                     tpdi_lsu_gated_addr,
        output logic                            tpdi_lsu_gated_we,
        output logic [31:0]                     tpdi_lsu_gated_wdata,
        output logic [3:0]                      tpdi_lsu_gated_be,
        input  logic                            tpdi_lsu_gated_gnt,
        input  logic                            tpdi_lsu_gated_rvalid,
        input  logic [31:0]                     tpdi_lsu_gated_rdata,

        // Flash Test mode signals
        input  logic                            fss_spi_ungated_clk,
        input  logic                            fss_spi_ungated_cs,
        input  logic                            fss_spi_ungated_sdi,
        output logic                            fss_spi_ungated_sdo,
        output logic                            fss_spi_ungated_sdo_flag,

        output logic                            fss_spi_clk,
        output logic                            fss_spi_cs,
        output logic                            fss_spi_sdi,
        input  logic                            fss_spi_sdo,
        input  logic                            fss_spi_sdo_flag,

        // EXT_CLK selection
        input  logic                            sel_ext_clk,
        output logic                            sel_ext_clk_gated
    );

    // Register map clock gating
    logic                               clk_sys_reg_map;
    logic                               gclk_en;

    // Configuration registers for precharge
    logic [1:0]                         config_pes;
    logic                               config_gpen;

    logic                               precharge_en_scb;
    logic                               precharge_en_cpb;
    logic                               precharge_en_macandd;
    logic                               precharge_en_spect;
    logic                               precharge_en_kdb;
    logic                               precharge_en_fss;
    logic                               precharge_en_otp;
    logic                               precharge_en_mbist;

    logic [15:0]                        precharge_prescaler;

    // Configuration and status registers for alarm logic
    logic [C_NUM_ALARM_CHANNELS-1:0]    alarm_status_hwset;
    logic [C_NUM_ALARM_CHANNELS-1:0]    alarm_rst_en;
    logic [C_NUM_ALARM_CHANNELS-1:0]    alarm_mbist_en;
    logic [C_NUM_ALARM_CHANNELS-1:0]    alarm_set;
    logic [C_NUM_ALARM_CHANNELS-1:0]    alarm_unmask;

    logic                               alarm_set_1_we;
    logic                               alarm_set_2_we;
    logic [31:0]                        alarm_set_1_w;
    logic [31:0]                        alarm_set_2_w;

    logic [C_NUM_ALARM_CHANNELS-1:0]    int_ena_a;
    logic [C_NUM_ALARM_CHANNELS-1:0]    int_ena_b;
    logic [C_NUM_ALARM_CHANNELS-1:0]    int_ena_c;

    logic [C_SCTRL_UTRESET_BITS-1:0]    alarm_rst_mask;

    // Configuration and status registers for life-cycle controller
    logic [31:0]                        provision_ctrl_w;
    logic                               provision_ctrl_we;

    logic [31:0]                        provision_val;

    logic [13:0]                        t_ppw;

    logic                               status_waiting;
    logic                               status_rdinpr;
    logic                               status_prinpr;
    logic [7:0]                         status_lcstate;

    logic [31:0]                        refresh_wait_time;
    logic [31:0]                        refresh_cnt;

    logic                               lc_ctrl_alarm;

    logic                               ld_dft_gated;
    logic                               ld_dft_en;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Generated register map
    ///////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_pio sec_cntr_pio_inst (
        .uclk                                           (clk_sys),
        .gclk                                           (clk_sys_reg_map),
        .gclk_en                                        (gclk_en),
        .reset                                          (sys_rst_seccntr),

        .h2l_r_block_id_f_id_code_w                     (16'h0410),
        .h2l_r_block_id_f_rev_code_w                    (sec_cntr_rev_code),

        .h2l_r_status_f_waiting_w                       (status_waiting),
        .h2l_r_status_f_rdinpr_w                        (status_rdinpr),
        .h2l_r_status_f_prinpr_w                        (status_prinpr),
        .h2l_r_status_f_ld_dft_w                        (ld_dft_gated),
        .h2l_r_status_f_lcstate_w                       (status_lcstate),

        .h2l_r_alarm_status_1_f_st_chn_0_hwset          (alarm_status_hwset[0]),
        .h2l_r_alarm_status_1_f_st_chn_1_hwset          (alarm_status_hwset[1]),
        .h2l_r_alarm_status_1_f_st_chn_2_hwset          (alarm_status_hwset[2]),
        .h2l_r_alarm_status_1_f_st_chn_3_hwset          (alarm_status_hwset[3]),
        .h2l_r_alarm_status_1_f_st_chn_4_hwset          (alarm_status_hwset[4]),
        .h2l_r_alarm_status_1_f_st_chn_5_hwset          (alarm_status_hwset[5]),
        .h2l_r_alarm_status_1_f_st_chn_6_hwset          (alarm_status_hwset[6]),
        .h2l_r_alarm_status_1_f_st_chn_7_hwset          (alarm_status_hwset[7]),
        .h2l_r_alarm_status_1_f_st_chn_8_hwset          (alarm_status_hwset[8]),
        .h2l_r_alarm_status_1_f_st_chn_9_hwset          (alarm_status_hwset[9]),
        .h2l_r_alarm_status_1_f_st_chn_10_hwset         (alarm_status_hwset[10]),
        .h2l_r_alarm_status_1_f_st_chn_11_hwset         (alarm_status_hwset[11]),
        .h2l_r_alarm_status_1_f_st_chn_12_hwset         (alarm_status_hwset[12]),
        .h2l_r_alarm_status_1_f_st_chn_13_hwset         (alarm_status_hwset[13]),
        .h2l_r_alarm_status_1_f_st_chn_14_hwset         (alarm_status_hwset[14]),
        .h2l_r_alarm_status_1_f_st_chn_15_hwset         (alarm_status_hwset[15]),
        .h2l_r_alarm_status_1_f_st_chn_16_hwset         (alarm_status_hwset[16]),
        .h2l_r_alarm_status_1_f_st_chn_17_hwset         (alarm_status_hwset[17]),
        .h2l_r_alarm_status_1_f_st_chn_18_hwset         (alarm_status_hwset[18]),
        .h2l_r_alarm_status_1_f_st_chn_19_hwset         (alarm_status_hwset[19]),
        .h2l_r_alarm_status_1_f_st_chn_20_hwset         (alarm_status_hwset[20]),
        .h2l_r_alarm_status_1_f_st_chn_21_hwset         (alarm_status_hwset[21]),
        .h2l_r_alarm_status_1_f_st_chn_22_hwset         (alarm_status_hwset[22]),
        .h2l_r_alarm_status_1_f_st_chn_23_hwset         (alarm_status_hwset[23]),
        .h2l_r_alarm_status_1_f_st_chn_24_hwset         (alarm_status_hwset[24]),
        .h2l_r_alarm_status_1_f_st_chn_25_hwset         (alarm_status_hwset[25]),
        .h2l_r_alarm_status_1_f_st_chn_26_hwset         (alarm_status_hwset[26]),
        .h2l_r_alarm_status_1_f_st_chn_27_hwset         (alarm_status_hwset[27]),
        .h2l_r_alarm_status_1_f_st_chn_28_hwset         (alarm_status_hwset[28]),
        .h2l_r_alarm_status_1_f_st_chn_29_hwset         (alarm_status_hwset[29]),
        .h2l_r_alarm_status_1_f_st_chn_30_hwset         (alarm_status_hwset[30]),
        .h2l_r_alarm_status_1_f_st_chn_31_hwset         (alarm_status_hwset[31]),
        .h2l_r_alarm_status_2_f_st_chn_32_hwset         (alarm_status_hwset[32]),
        .h2l_r_alarm_status_2_f_st_chn_33_hwset         (alarm_status_hwset[33]),
        .h2l_r_alarm_status_2_f_st_chn_34_hwset         (alarm_status_hwset[34]),
        .r_alarm_sw_set_1_hready                        (1'b1),
        .r_alarm_sw_set_2_hready                        (1'b1),

        .r_provision_ctrl_hready                        (1'b1),
        .h2l_r_refresh_cnt_f_refresh_cnt_w              (refresh_cnt),

        .ahb_hwdata                                     (ahb_hwdata),
        .ahb_hsel                                       (ahb_hsel),
        .ahb_hwrite                                     (ahb_hwrite),
        .ahb_haddr                                      (ahb_haddr[7:2]),
        .ahb_hsize                                      (ahb_hsize),
        .ahb_htrans                                     (ahb_htrans),
        .ahb_hready_in                                  (ahb_hready),

        .l2h_r_config_f_pes_r                           (config_pes),
        .l2h_r_config_f_gpen_r                          (config_gpen),

        .l2h_r_config_f_mon_vcc_ena_r                   (mon_vcc_ena),
        .l2h_r_config_f_ts_ena_r                        (ts_ena),
        .l2h_r_config_f_gd_vcc_clear_r                  (gd_vcc_clear),
        .l2h_r_config_f_gd_vcc_test_r                   (gd_vcc_test),
        .l2h_r_config_f_ts_clear_high_r                 (ts_clear_high),
        .l2h_r_config_f_ts_clear_low_r                  (ts_clear_low),
        .l2h_r_config_f_ts_test_r                       (ts_test),
        .l2h_r_config_f_ld_reset_n_r                    (ld_reset_n),
        .l2h_r_config_f_ld_set_n_r                      (ld_set_n),
        .l2h_r_config_f_empd_bad_init_data_r            (empd_bad_init_data),
        .l2h_r_config_f_empd_init_ena_r                 (empd_init_ena),
        .l2h_r_config_f_empd_set_n_r                    (empd_set_n),

        .l2h_r_config_f_ptrng0_red_en_r                 (ptrng0_red_enable),
        .l2h_r_config_f_ptrng0_cfg_lock_r               (ptrng0_cfg_lock),
        .l2h_r_config_f_ptrng1_red_en_r                 (ptrng1_red_enable),
        .l2h_r_config_f_ptrng1_cfg_lock_r               (ptrng1_cfg_lock),
        .l2h_r_config_f_shield_red_en_r                 (shield_red_enable),
        .l2h_r_config_f_shield_cfg_lock_r               (shield_cfg_lock),
.        l2h_r_config_f_ld_dft_en_r                     (ld_dft_en),

        .l2h_r_precharge_en_f_scb_en_r                  (precharge_en_scb),
        .l2h_r_precharge_en_f_cpb_en_r                  (precharge_en_cpb),
        .l2h_r_precharge_en_f_macandd_en_r              (precharge_en_macandd),
        .l2h_r_precharge_en_f_spect_en_r                (precharge_en_spect),
        .l2h_r_precharge_en_f_kdb_en_r                  (precharge_en_kdb),
        .l2h_r_precharge_en_f_fss_en_r                  (precharge_en_fss),
        .l2h_r_precharge_en_f_otp_en_r                  (precharge_en_otp),
        .l2h_r_precharge_en_f_mbist_en_r                (precharge_en_mbist),

        .l2h_r_precharge_prescaler_f_prescaler_val_r    (precharge_prescaler),

        .l2h_r_alarm_status_1_f_st_chn_0_r              (alarm_status[0]),
        .l2h_r_alarm_status_1_f_st_chn_1_r              (alarm_status[1]),
        .l2h_r_alarm_status_1_f_st_chn_2_r              (alarm_status[2]),
        .l2h_r_alarm_status_1_f_st_chn_3_r              (alarm_status[3]),
        .l2h_r_alarm_status_1_f_st_chn_4_r              (alarm_status[4]),
        .l2h_r_alarm_status_1_f_st_chn_5_r              (alarm_status[5]),
        .l2h_r_alarm_status_1_f_st_chn_6_r              (alarm_status[6]),
        .l2h_r_alarm_status_1_f_st_chn_7_r              (alarm_status[7]),
        .l2h_r_alarm_status_1_f_st_chn_8_r              (alarm_status[8]),
        .l2h_r_alarm_status_1_f_st_chn_9_r              (alarm_status[9]),
        .l2h_r_alarm_status_1_f_st_chn_10_r             (alarm_status[10]),
        .l2h_r_alarm_status_1_f_st_chn_11_r             (alarm_status[11]),
        .l2h_r_alarm_status_1_f_st_chn_12_r             (alarm_status[12]),
        .l2h_r_alarm_status_1_f_st_chn_13_r             (alarm_status[13]),
        .l2h_r_alarm_status_1_f_st_chn_14_r             (alarm_status[14]),
        .l2h_r_alarm_status_1_f_st_chn_15_r             (alarm_status[15]),
        .l2h_r_alarm_status_1_f_st_chn_16_r             (alarm_status[16]),
        .l2h_r_alarm_status_1_f_st_chn_17_r             (alarm_status[17]),
        .l2h_r_alarm_status_1_f_st_chn_18_r             (alarm_status[18]),
        .l2h_r_alarm_status_1_f_st_chn_19_r             (alarm_status[19]),
        .l2h_r_alarm_status_1_f_st_chn_20_r             (alarm_status[20]),
        .l2h_r_alarm_status_1_f_st_chn_21_r             (alarm_status[21]),
        .l2h_r_alarm_status_1_f_st_chn_22_r             (alarm_status[22]),
        .l2h_r_alarm_status_1_f_st_chn_23_r             (alarm_status[23]),
        .l2h_r_alarm_status_1_f_st_chn_24_r             (alarm_status[24]),
        .l2h_r_alarm_status_1_f_st_chn_25_r             (alarm_status[25]),
        .l2h_r_alarm_status_1_f_st_chn_26_r             (alarm_status[26]),
        .l2h_r_alarm_status_1_f_st_chn_27_r             (alarm_status[27]),
        .l2h_r_alarm_status_1_f_st_chn_28_r             (alarm_status[28]),
        .l2h_r_alarm_status_1_f_st_chn_29_r             (alarm_status[29]),
        .l2h_r_alarm_status_1_f_st_chn_30_r             (alarm_status[30]),
        .l2h_r_alarm_status_1_f_st_chn_31_r             (alarm_status[31]),
        .l2h_r_alarm_status_2_f_st_chn_32_r             (alarm_status[32]),
        .l2h_r_alarm_status_2_f_st_chn_33_r             (alarm_status[33]),
        .l2h_r_alarm_status_2_f_st_chn_34_r             (alarm_status[34]),

        .l2h_r_int_ena_a_1_f_int_ena_a_1_r              (int_ena_a[31:0]),
        .l2h_r_int_ena_a_2_f_int_ena_a_2_r              (int_ena_a[34:32]),

        .l2h_r_int_ena_b_1_f_int_ena_b_1_r              (int_ena_b[31:0]),
        .l2h_r_int_ena_b_2_f_int_ena_b_2_r              (int_ena_b[34:32]),

        .l2h_r_int_ena_c_1_f_int_ena_c_1_r              (int_ena_c[31:0]),
        .l2h_r_int_ena_c_2_f_int_ena_c_2_r              (int_ena_c[34:32]),

        .l2h_r_alarm_rst_en_1_f_alarm_rst_en_1_r        (alarm_rst_en[31:0]),
        .l2h_r_alarm_rst_en_2_f_alarm_rst_en_2_r        (alarm_rst_en[34:32]),

        .l2h_r_alarm_rst_mask_f_alarm_rst_mask_r        (alarm_rst_mask),

        .l2h_r_alarm_mbist_en_1_f_alarm_mbist_en_1_r    (alarm_mbist_en[31:0]),
        .l2h_r_alarm_mbist_en_2_f_alarm_mbist_en_2_r    (alarm_mbist_en[34:32]),

        .l2h_r_alarm_mbist_channels_f_alarm_mbist_channels_r (mbist_clr_channels),

        .d2h_r_alarm_sw_set_1_w                         (alarm_set_1_w),
        .d2h_r_alarm_sw_set_1_we                        (alarm_set_1_we),
        .d2h_r_alarm_sw_set_2_w                         (alarm_set_2_w),
        .d2h_r_alarm_sw_set_2_we                        (alarm_set_2_we),

        .l2h_r_alarm_unmask_1_f_alarm_unmask_1_r        (alarm_unmask[31:0]),
        .l2h_r_alarm_unmask_2_f_alarm_unmask_2_r        (alarm_unmask[34:32]),

        .l2h_r_provision_val_f_provision_val_r          (provision_val),

        .l2h_r_provision_cfg_f_t_ppw_r                  (t_ppw),

        .d2h_r_provision_ctrl_w                         (provision_ctrl_w),
        .d2h_r_provision_ctrl_we                        (provision_ctrl_we),
        .l2h_r_refresh_wait_time_f_refresh_wait_time_r  (refresh_wait_time),

        .ahb_hready                                     (ahb_hready_out),
        .ahb_hrdata                                     (ahb_hrdata)
    );

    assign alarm_set[34:32] = (alarm_set_2_we) ? alarm_set_2_w[2:0] : 3'b000;
    assign alarm_set[31:0]  = (alarm_set_1_we) ? alarm_set_1_w      : 32'h0;

    // Gate laser detector DFT input
    gate_and_2 gate_and_2_ld_dft_inst (
        .a          (ld_dft_en),
        .b          (ld_dft),

        .y          (ld_dft_gated)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock gating register for register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_inst(
        .clk_in                         (clk_sys),
        .clk_en                         (gclk_en),
        .tst_en                         (scan_mode),

        .clk_out                        (clk_sys_reg_map)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Precharge rubbish signal generator
    ///////////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_rubbish_generator sec_cntr_rubbish_generator_inst (

        // Clock and reset
        .clk_sys                        (clk_sys),
        .rst                            (sys_rst_seccntr),

        // Register map configuration
        .config_pes                     (config_pes),
        .config_gpen                    (config_gpen),

        .precharge_en_scb               (precharge_en_scb),
        .precharge_en_cpb               (precharge_en_cpb),
        .precharge_en_macandd           (precharge_en_macandd),
        .precharge_en_spect             (precharge_en_spect),
        .precharge_en_kdb               (precharge_en_kdb),
        .precharge_en_fss               (precharge_en_fss),
        .precharge_en_otp               (precharge_en_otp),
        .precharge_en_mbist             (precharge_en_mbist),

        .precharge_prescaler            (precharge_prescaler),

        // Analog arbiter outputs
        .bd_rng_arbiter_out_1           (bd_rng_arbiter_out_1),
        .bd_rng_arbiter_out_2           (bd_rng_arbiter_out_2),

        // Remaining parts of precharge
        .puf_rnd                        (puf_rnd),
        .sc_alea                        (sc_alea),

        // Digital Noise source
        .ptrng0_dns_output              (ptrng0_dns_output),
        .ptrng1_dns_output              (ptrng1_dns_output),

        // Analog arbiter outputs
        .rubbish_scb                    (rubbish_scb),
        .rubbish_cpb                    (rubbish_cpb),
        .rubbish_macandd                (rubbish_macandd),
        .rubbish_spect                  (rubbish_spect),
        .rubbish_kdb                    (rubbish_kdb),
        .rubbish_fss                    (rubbish_fss),
        .rubbish_otp                    (rubbish_otp),
        .rubbish_mbist                  (rubbish_mbist)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Alarm logic
    ///////////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_alarm_logic sec_cntr_alarm_logic_inst (

        // Clock and reset
        .clk_sys                        (clk_sys),
        .rst                            (sys_rst_seccntr),

        // Register map interface
        .alarm_status_hwset             (alarm_status_hwset),
        .alarm_status                   (alarm_status),
        .alarm_rst_en                   (alarm_rst_en),
        .alarm_mbist_en                 (alarm_mbist_en),
        .alarm_set                      (alarm_set),
        .alarm_set_we                   (alarm_set_1_we | alarm_set_2_we),
        .alarm_unmask                   (alarm_unmask),
        .int_ena_a                      (int_ena_a),
        .int_ena_b                      (int_ena_b),
        .int_ena_c                      (int_ena_c),
        .alarm_rst_mask                 (alarm_rst_mask),

        // Alarm inputs
        .ptrng1_alarm_red               (ptrng1_alarm_red),
        .ptrng1_alarm                   (ptrng1_alarm),
        .ptrng0_alarm_red               (ptrng0_alarm_red),
        .ptrng0_alarm                   (ptrng0_alarm),
        .sc_alarm_fm                    (sc_alarm_fm),
        .shield_alarm_red               (shield_alarm_red),
        .shield_alarm                   (shield_alarm),
        .mon_vcc_low_flag               (mon_vcc_low_flag),
        .mon_vcc_low_flag_not           (mon_vcc_low_flag_not),
        .mon_vcc_high_flag              (mon_vcc_high_flag),
        .mon_vcc_high_flag_not          (mon_vcc_high_flag_not),
        .gd_vcc_flag_neg                (gd_vcc_flag_neg),
        .gd_vcc_flag_neg_not            (gd_vcc_flag_neg_not),
        .gd_vcc_flag_pos                (gd_vcc_flag_pos),
        .gd_vcc_flag_pos_not            (gd_vcc_flag_pos_not),
        .ts_flag_high                   (ts_flag_high),
        .ts_flag_high_not               (ts_flag_high_not),
        .ts_flag_low                    (ts_flag_low),
        .ts_flag_low_not                (ts_flag_low_not),
        .ld_alm                         (ld_alm),
        .empd_alarm                     (empd_alarm),
        .cpuss_alert_minor              (cpuss_alert_minor),
        .cpuss_alert_major_internal     (cpuss_alert_major_internal),
        .cpuss_alert_major_bus          (cpuss_alert_major_bus),
        .cpuss_double_fault_seen        (cpuss_double_fault_seen),
        .macandd_bit_flip               (macandd_bit_flip),
        .scb_bit_flip_err               (scb_bit_flip_err),
        .cpb_bit_flip_err               (cpb_bit_flip_err),
        .spect_bit_flip_err             (spect_bit_flip_err),
        .fss_bit_flip_err               (fss_bit_flip_err),
        .edb_bit_flip_err               (edb_bit_flip_err),
        .kdb_bit_flip_err               (kdb_bit_flip_err),
        .otp_bit_flip_err               (otp_bit_flip_err),
        .socctrl_bit_flip_err           (socctrl_bit_flip_err),
        .lc_ctrl_alarm                  (lc_ctrl_alarm),

        // Interrupt outputs
        .int_scnt_a                     (int_scnt_a),
        .int_scnt_b                     (int_scnt_b),
        .int_scnt_c                     (int_scnt_c),

        // MBIST trigger
        .mbist_clr_req                  (mbist_clr_req),
        .mbist_clr_gnt                  (mbist_clr_gnt),

        // Peripheral resets
        .periph_rst_by_alarm            (periph_rst_by_alarm)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Life-cycle controller
    ///////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_lc_ctrl_top #(
        .G_LOCK_KEY                     (G_LOCK_KEY)
    ) sec_cntr_lc_ctrl_top_inst (

        // Clock and reset
        .clk_sys                        (clk_sys),
        .rst                            (sys_rst),

        // Register map interface
        .provision_ctrl_w               (provision_ctrl_w),
        .provision_ctrl_we              (provision_ctrl_we),
        .status_waiting                 (status_waiting),
        .status_rdinpr                  (status_rdinpr),
        .status_prinpr                  (status_prinpr),
        .status_lcstate                 (status_lcstate),
        .refresh_wait_time              (refresh_wait_time),
        .refresh_cnt                    (refresh_cnt),
        .provision_val                  (provision_val),
        .t_ppw                          (t_ppw),

        // eFuse interfaces
        .efuse0_dout                    (efuse0_dout),
        .efuse0_enb                     (efuse0_enb),
        .efuse0_read                    (efuse0_read),
        .efuse0_program                 (efuse0_program),
        .efuse0_addr                    (efuse0_addr),

        .efuse1_dout                    (efuse1_dout),
        .efuse1_enb                     (efuse1_enb),
        .efuse1_read                    (efuse1_read),
        .efuse1_program                 (efuse1_program),
        .efuse1_addr                    (efuse1_addr),

        .efuse2_dout                    (efuse2_dout),
        .efuse2_enb                     (efuse2_enb),
        .efuse2_read                    (efuse2_read),
        .efuse2_program                 (efuse2_program),
        .efuse2_addr                    (efuse2_addr),

        // DMI interface to OTP
        .dmi_req                        (dmi_req),
        .dmi_gnt                        (dmi_gnt),
        .dmi_wdata                      (dmi_wdata),
        .dmi_rdata                      (dmi_rdata),
        .dmi_address                    (dmi_address),
        .dmi_opcode                     (dmi_opcode),
        .dmi_error                      (dmi_error),

        // Inputs from pads
        .scan_mode_from_pad             (scan_mode_from_pad),
        .flash_test_mode                (flash_test_mode),
        .test_mode                      (test_mode),

        // Lock signals for the system
        .scan_mode                      (scan_mode),
        .scan_mode_scan_en              (scan_mode_scan_en),
        .scan_mode_scan_clk_slow        (scan_mode_scan_clk_slow),
        .scan_mode_scan_clk_fast        (scan_mode_scan_clk_fast),
        .scan_mode_scan_rst             (scan_mode_scan_rst),
        .scan_mode_scan_spc             (scan_mode_scan_spc),
        .scan_mode_scan_edt             (scan_mode_scan_edt),
        .scan_mode_scan_in_0            (scan_mode_scan_in_0),
        .scan_mode_scan_out_0           (scan_mode_scan_out_0),
        .scan_mode_scan_in_1            (scan_mode_scan_in_1),
        .scan_mode_scan_out_1           (scan_mode_scan_out_1),
        .scan_mode_scan_in_2            (scan_mode_scan_in_2),
        .scan_mode_scan_out_2           (scan_mode_scan_out_2),
        .scan_mode_scan_in_3            (scan_mode_scan_in_3),
        .scan_mode_scan_out_3           (scan_mode_scan_out_3),
        .scan_mode_scan_in_4            (scan_mode_scan_in_4),
        .scan_mode_scan_out_4           (scan_mode_scan_out_4),
        .scan_mode_scan_in_5            (scan_mode_scan_in_5),
        .scan_mode_scan_out_5           (scan_mode_scan_out_5),

        // Locking of GPO observation
        .gpo_0_en                       (gpo_0_en),
        .gpo_1_en                       (gpo_1_en),
        .gpo_2_en                       (gpo_2_en),
        .gpo_3_en                       (gpo_3_en),

        // Locking of test features within the system
        .lock_bus                       (lock_bus),

        // Locking of PUF DFT features
        .puf_secure_dft                 (puf_secure_dft),

        // Launching of CPU
        .cpuss_fetch_enable_soc_ctrl    (cpuss_fetch_enable_soc_ctrl),
        .cpuss_fetch_enable_gated       (cpuss_fetch_enable_gated),

        // TPDI bus
        .tpdi_lsu_req                   (tpdi_lsu_req),
        .tpdi_lsu_addr                  (tpdi_lsu_addr),
        .tpdi_lsu_we                    (tpdi_lsu_we),
        .tpdi_lsu_wdata                 (tpdi_lsu_wdata),
        .tpdi_lsu_be                    (tpdi_lsu_be),
        .tpdi_lsu_gnt                   (tpdi_lsu_gnt),
        .tpdi_lsu_rvalid                (tpdi_lsu_rvalid),
        .tpdi_lsu_rdata                 (tpdi_lsu_rdata),

        .tpdi_lsu_gated_req             (tpdi_lsu_gated_req),
        .tpdi_lsu_gated_addr            (tpdi_lsu_gated_addr),
        .tpdi_lsu_gated_we              (tpdi_lsu_gated_we),
        .tpdi_lsu_gated_wdata           (tpdi_lsu_gated_wdata),
        .tpdi_lsu_gated_be              (tpdi_lsu_gated_be),
        .tpdi_lsu_gated_gnt             (tpdi_lsu_gated_gnt),
        .tpdi_lsu_gated_rvalid          (tpdi_lsu_gated_rvalid),
        .tpdi_lsu_gated_rdata           (tpdi_lsu_gated_rdata),

        // Flash Test mode signals
        .fss_spi_ungated_clk            (fss_spi_ungated_clk),
        .fss_spi_ungated_cs             (fss_spi_ungated_cs),
        .fss_spi_ungated_sdi            (fss_spi_ungated_sdi),
        .fss_spi_ungated_sdo            (fss_spi_ungated_sdo),
        .fss_spi_ungated_sdo_flag       (fss_spi_ungated_sdo_flag),

        .fss_spi_clk                    (fss_spi_clk),
        .fss_spi_cs                     (fss_spi_cs),
        .fss_spi_sdi                    (fss_spi_sdi),
        .fss_spi_sdo                    (fss_spi_sdo),
        .fss_spi_sdo_flag               (fss_spi_sdo_flag),

        .sel_ext_clk                    (sel_ext_clk),
        .sel_ext_clk_gated              (sel_ext_clk_gated),

        // Others
        .lc_ctrl_alarm                  (lc_ctrl_alarm)
    );

endmodule