/**************************************************************************************************
* GPIO matrix
*   - Control of pads 1 - 24
*   - Muxing observation signals
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_gpio_matrix import tassic_pkg::*; #(
        parameter G_TPDI_WIDTH        = 4
    )(
        input   logic                           rst,
        input   logic                           iddq_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Pads Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input   logic                           pad1_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad1_cfg,
        input   logic                           pad2_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad2_cfg,
        input   logic                           pad3_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad3_cfg,
        input   logic                           pad4_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad4_cfg,
        input   logic                           pad5_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad5_cfg,
        input   logic                           pad6_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad6_cfg,
        input   logic                           pad7_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad7_cfg,
        input   logic                           pad8_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad8_cfg,
        input   logic                           pad12_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad12_cfg,
        input   logic                           pad13_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad13_cfg,
        input   logic                           pad14_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad14_cfg,
        input   logic                           pad15_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad15_cfg,
        input   logic                           pad16_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad16_cfg,
        input   logic                           pad17_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad17_cfg,
        input   logic                           pad18_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad18_cfg,
        input   logic                           pad19_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad19_cfg,
        input   logic                           pad20_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad20_cfg,
        input   logic                           pad21_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad21_cfg,
        input   logic                           pad22_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad22_cfg,
        input   logic                           pad23_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad23_cfg,
        input   logic                           pad24_di,
        output  logic [C_PAD_CFG_BITS-1:0]      pad24_cfg,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // PAD configuration (from Soc Controller)
        ///////////////////////////////////////////////////////////////////////////////////////////
        // SPI PADs configuration
        input  logic                            pad_cfg_spi_pd,
        input  logic [1:0]                      pad_cfg_spi_ds,
        input  logic                            pad_cfg_spi_smt,
        input  logic                            pad_cfg_spi_sdo_pd,

        // TPDI PADs configuration
        input  logic                            pad_cfg_tpdi_pd,
        input  logic [1:0]                      pad_cfg_tpdi_ds,
        input  logic                            pad_cfg_tpdi_smt,

        // GPO pads configuration
        input  logic [1:0]                      pad_cfg_gpo_ds,

        // IDDQ mode
        input  logic [24:1]                     pad_cfg_iddq,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Serial subsystem interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            ss_csn,
        output logic                            ss_sck,
        output logic                            ss_sdi,
        input  logic                            ss_sdo,
        input  logic                            ss_sdo_oe,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // TPDI Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            tpdi_clk,
        output logic                            tpdi_csn,
        output logic [G_TPDI_WIDTH-1:0]         tpdi_din,

        input  logic [G_TPDI_WIDTH-1:0]         tpdi_dout,
        input  logic [3:0]                      tpdi_doen,

        input  logic                            tpdi_rdy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Flash SPI Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            flash_test_mode,

        output logic                            fss_spi_clk,
        output logic                            fss_spi_cs,
        output logic                            fss_spi_sdi,

        input  logic                            fss_spi_sdo,
        input  logic                            fss_spi_sdo_flag,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Test mode signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            test_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Scan mode signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Global scan mode (from pad and to the design)
        input  logic                            scan_mode,
        output logic                            scan_mode_from_pad,

        // Scan mode locking of each scan-chain input / output
        input  logic                            scan_mode_scan_en,
        input  logic                            scan_mode_scan_clk_slow,
        input  logic                            scan_mode_scan_clk_fast,
        input  logic                            scan_mode_scan_rst,
        input  logic                            scan_mode_scan_spc,
        input  logic                            scan_mode_scan_edt,

        input  logic                            scan_mode_scan_in_0,
        input  logic                            scan_mode_scan_out_0,

        input  logic                            scan_mode_scan_in_1,
        input  logic                            scan_mode_scan_out_1,

        input  logic                            scan_mode_scan_in_2,
        input  logic                            scan_mode_scan_out_2,

        input  logic                            scan_mode_scan_in_3,
        input  logic                            scan_mode_scan_out_3,

        input  logic                            scan_mode_scan_in_4,
        input  logic                            scan_mode_scan_out_4,

        input  logic                            scan_mode_scan_in_5,
        input  logic                            scan_mode_scan_out_5,

        // Locking of GPO observation
        input  logic                            gpo_0_en,
        input  logic                            gpo_1_en,
        input  logic                            gpo_2_en,
        input  logic                            gpo_3_en,

        // Scan-chain input/output itself
        output logic                            scan_en,
        output logic                            scan_rst,
        output logic                            scan_clk_slow,
        output logic                            scan_spc,
        output logic                            scan_edt,
        output logic                            scan_clk_fast,

        output logic                            scan_in_0,
        input  logic                            scan_out_0,
        output logic                            scan_in_1,
        input  logic                            scan_out_1,
        output logic                            scan_in_2,
        input  logic                            scan_out_2,
        output logic                            scan_in_3,
        input  logic                            scan_out_3,
        output logic                            scan_in_4,
        input  logic                            scan_out_4,
        output logic                            scan_in_5,
        input  logic                            scan_out_5,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control of GPO observation
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [5:0]                      gpo_0_src,
        input  logic                            gpo_0_div_en,
        input  logic [1:0]                      gpo_0_div_fact,
        input  logic                            gpo_0_val,
        input  logic [5:0]                      gpo_1_src,
        input  logic                            gpo_1_val,
        input  logic [5:0]                      gpo_2_src,
        input  logic                            gpo_2_val,
        input  logic [5:0]                      gpo_3_src,
        input  logic                            gpo_3_val,
        input  logic                            gpo_4_val,
        input  logic [4:0]                      gpo_int_index,
        input  logic [7:0]                      gpo_puf_index,
        input  logic [5:0]                      gpo_alarm_index,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Signals for GPO observation
        ///////////////////////////////////////////////////////////////////////////////////////////

        // GPO0
        input  logic                            clk_sys_bus,
        input  logic                            clk_sys_cpu,
        input  logic                            clk_sys_mem,
        input  logic                            clk_sys_per,
        input  logic                            clk_sys_tpdi,
        input  logic                            clk_sys_ss,
        input  logic                            clk_sys_mad_stealed,
        input  logic                            clk_sys_mad,
        input  logic                            clk_sys_spect_stealed,
        input  logic                            clk_sys_spect,
        input  logic                            clk_sys_cpb_stealed,
        input  logic                            clk_sys_cpb,
        input  logic                            clk_sys_scb_stealed,
        input  logic                            clk_sys_scb,
        input  logic                            clk_sys_scnt,
        input  logic                            clk_sys_mbist,
        input  logic                            clk_sys_fss_stealed,
        input  logic                            clk_sys_fss,
        input  logic                            clk_sys_otp,
        input  logic                            clk_sys_kdb_stealed,
        input  logic                            clk_sys_kdb,
        input  logic                            clk_sys_edb_stealed,
        input  logic                            clk_sys_edb,
        input  logic                            clk_sys_shield,
        input  logic                            clk_sys_puf,
        input  logic                            clk_sys_trng_1,
        input  logic                            clk_sys_trng_2,
        input  logic                            clk_sys_scs,
        input  logic                            clk_sys_em,

        input  logic                            bd_osc_out,
        input  logic                            bd_clk_in,
        input  logic                            bd_clk_stealed,
        input  logic                            rng_clk_ref_out_1,
        input  logic                            rng_clk_ref_out_2,

        // GPO1
        input  logic                            por_n_vdd_1v2_0,
        input  logic                            cpuss_alert_minor,
        input  logic                            cpuss_alert_major_internal,
        input  logic                            cpuss_alert_major_bus,
        input  logic                            ld_alm,
        input  logic                            empd_alarm,
        input  logic                            cpuss_double_fault_seen,
        input  logic                            macandd_bit_flip,
        input  logic                            ptrng0_alarm_red,
        input  logic                            ptrng0_alarm,
        input  logic                            ptrng1_alarm_red,
        input  logic                            ptrng1_alarm,
        input  logic                            shield_alarm,
        input  logic                            shield_alarm_red,
        input  logic                            sc_alarm_fm,
        input  logic                            scb_bit_flip_err,
        input  logic                            cpb_bit_flip_err,
        input  logic                            spect_bit_flip_err,
        input  logic                            fss_bit_flip_err,
        input  logic                            edb_bit_flip_err,
        input  logic                            kdb_bit_flip_err,
        input  logic                            otp_bit_flip_err,
        input  logic                            socctrl_bit_flip_err,

        // GPO2
        input  logic                            macandd_rbus_req,
        input  logic                            macandd_kbus_req,
        input  logic                            macandd_flash_req,
        input  logic                            macandd_cpb_req,
        input  logic                            mon_vcc_low_flag,
        input  logic                            mon_vcc_high_flag_not,
        input  logic                            gd_vcc_flag_neg,
        input  logic                            gd_vcc_flag_pos_not,
        input  logic                            ts_flag_high,
        input  logic                            ts_flag_low_not,
        input  logic                            rng_arbiter_out_1,
        input  logic                            rng_arbiter_out_2,
        input  logic                            puf_req,
        input  logic                            ptrng_req,
        input  logic                            scb_kbus_req,
        input  logic                            spect_kbus_req,
        input  logic                            fss_kbus_req,
        input  logic                            scb_rbus_req,
        input  logic                            spect_rbus_req,
        input  logic                            fss_rbus_req,
        input  logic                            otp_dmi_req[2],
        input  logic                            scb_ci_req,
        input  logic                            spect_coi_req,
        input  logic                            macandd_coi_data_req,

        // GPO3
        input  logic                            macandd_rbus_gnt,
        input  logic                            macandd_kbus_gnt,
        input  logic                            macandd_flash_gnt,
        input  logic                            macandd_cpb_gnt,
        input  logic                            mon_vcc_low_flag_not,
        input  logic                            mon_vcc_high_flag,
        input  logic                            gd_vcc_flag_neg_not,
        input  logic                            gd_vcc_flag_pos,
        input  logic                            ts_flag_high_not,
        input  logic                            ts_flag_low,
        input  logic                            ptrng0_arb_output,
        input  logic                            ptrng1_arb_output,
        input  logic                            puf_gnt,
        input  logic                            ptrng_gnt,
        input  logic                            scb_kbus_gnt,
        input  logic                            spect_kbus_gnt,
        input  logic                            fss_kbus_gnt,
        input  logic                            scb_rbus_gnt,
        input  logic                            spect_rbus_gnt,
        input  logic                            fss_rbus_gnt,
        input  logic                            otp_dmi_gnt[2],
        input  logic                            scb_ci_gnt,
        input  logic                            spect_coi_gnt,
        input  logic                            macandd_coi_data_gnt,

        // GPO4
        input  logic                            ptrng0_dns_output,
        input  logic                            ptrng1_dns_output,
        input  logic [255:0]                    puf_data,
        input  logic [31:0]                     cpuss_int,
        input  logic                            bd_pm_dig_out,
        input  logic [34:0]                     alarm_status,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reserved for future use
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            test_flash_rfu,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // External clock input
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            sel_ext_clk,
        output logic                            ext_clk
    );

    logic [4:0] test_gpo;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Pad Control
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tassic_pad_control #(
        .G_TPDI_WIDTH               (G_TPDI_WIDTH)
    ) tassic_pad_control_inst (
        // Pads Interface
        .pad1_di                    (pad1_di),
        .pad1_cfg                   (pad1_cfg),
        .pad2_di                    (pad2_di),
        .pad2_cfg                   (pad2_cfg),
        .pad3_di                    (pad3_di),
        .pad3_cfg                   (pad3_cfg),
        .pad4_di                    (pad4_di),
        .pad4_cfg                   (pad4_cfg),
        .pad5_di                    (pad5_di),
        .pad5_cfg                   (pad5_cfg),
        .pad6_di                    (pad6_di),
        .pad6_cfg                   (pad6_cfg),
        .pad7_di                    (pad7_di),
        .pad7_cfg                   (pad7_cfg),
        .pad8_di                    (pad8_di),
        .pad8_cfg                   (pad8_cfg),
        .pad12_di                   (pad12_di),
        .pad12_cfg                  (pad12_cfg),
        .pad13_di                   (pad13_di),
        .pad13_cfg                  (pad13_cfg),
        .pad14_di                   (pad14_di),
        .pad14_cfg                  (pad14_cfg),
        .pad15_di                   (pad15_di),
        .pad15_cfg                  (pad15_cfg),
        .pad16_di                   (pad16_di),
        .pad16_cfg                  (pad16_cfg),
        .pad17_di                   (pad17_di),
        .pad17_cfg                  (pad17_cfg),
        .pad18_di                   (pad18_di),
        .pad18_cfg                  (pad18_cfg),
        .pad19_di                   (pad19_di),
        .pad19_cfg                  (pad19_cfg),
        .pad20_di                   (pad20_di),
        .pad20_cfg                  (pad20_cfg),
        .pad21_di                   (pad21_di),
        .pad21_cfg                  (pad21_cfg),
        .pad22_di                   (pad22_di),
        .pad22_cfg                  (pad22_cfg),
        .pad23_di                   (pad23_di),
        .pad23_cfg                  (pad23_cfg),
        .pad24_di                   (pad24_di),
        .pad24_cfg                  (pad24_cfg),

        // PAD configuration (from Soc Controller)
        .pad_cfg_spi_pd             (pad_cfg_spi_pd),
        .pad_cfg_spi_ds             (pad_cfg_spi_ds),
        .pad_cfg_spi_smt            (pad_cfg_spi_smt),
        .pad_cfg_spi_sdo_pd         (pad_cfg_spi_sdo_pd),
        .pad_cfg_tpdi_pd            (pad_cfg_tpdi_pd),
        .pad_cfg_tpdi_ds            (pad_cfg_tpdi_ds),
        .pad_cfg_tpdi_smt           (pad_cfg_tpdi_smt),
        .pad_cfg_gpo_ds             (pad_cfg_gpo_ds),
        .pad_cfg_iddq               (pad_cfg_iddq),

        .iddq_mode                  (iddq_mode),

        // Serial subsystem interface
        .ss_csn                     (ss_csn),
        .ss_sck                     (ss_sck),
        .ss_sdi                     (ss_sdi),
        .ss_sdo                     (ss_sdo),
        .ss_sdo_oe                  (ss_sdo_oe),

        // TPDI Interface
        .tpdi_clk                   (tpdi_clk),
        .tpdi_csn                   (tpdi_csn),
        .tpdi_din                   (tpdi_din),

        .tpdi_dout                  (tpdi_dout),
        .tpdi_doen                  (tpdi_doen),

        .tpdi_rdy                   (tpdi_rdy),

        // Flash SPI Interface
        .flash_test_mode            (flash_test_mode),

        .fss_spi_clk                (fss_spi_clk),
        .fss_spi_cs                 (fss_spi_cs),
        .fss_spi_sdi                (fss_spi_sdi),

        .fss_spi_sdo                (fss_spi_sdo),
        .fss_spi_sdo_flag           (fss_spi_sdo_flag),

        // Test mode signals
        .test_mode                  (test_mode),

        // Scan mode signals
        .scan_mode_from_pad         (scan_mode_from_pad),
        .scan_mode                  (scan_mode),

        .scan_mode_scan_en          (scan_mode_scan_en),
        .scan_mode_scan_clk_slow    (scan_mode_scan_clk_slow),
        .scan_mode_scan_clk_fast    (scan_mode_scan_clk_fast),
        .scan_mode_scan_rst         (scan_mode_scan_rst),
        .scan_mode_scan_spc         (scan_mode_scan_spc),
        .scan_mode_scan_edt         (scan_mode_scan_edt),
        .scan_mode_scan_in_0        (scan_mode_scan_in_0),
        .scan_mode_scan_out_0       (scan_mode_scan_out_0),
        .scan_mode_scan_in_1        (scan_mode_scan_in_1),
        .scan_mode_scan_out_1       (scan_mode_scan_out_1),
        .scan_mode_scan_in_2        (scan_mode_scan_in_2),
        .scan_mode_scan_out_2       (scan_mode_scan_out_2),
        .scan_mode_scan_in_3        (scan_mode_scan_in_3),
        .scan_mode_scan_out_3       (scan_mode_scan_out_3),
        .scan_mode_scan_in_4        (scan_mode_scan_in_4),
        .scan_mode_scan_out_4       (scan_mode_scan_out_4),
        .scan_mode_scan_in_5        (scan_mode_scan_in_5),
        .scan_mode_scan_out_5       (scan_mode_scan_out_5),

        .gpo_0_en                   (gpo_0_en),
        .gpo_1_en                   (gpo_1_en),
        .gpo_2_en                   (gpo_2_en),
        .gpo_3_en                   (gpo_3_en),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Scan chain IOs are brought out to avoid lint warnings.
        // PD & DFT insertion will bind to output of GPIO matrix.
        ///////////////////////////////////////////////////////////////////////////////////////////
        .scan_en                    (scan_en),
        .scan_rst                   (scan_rst),
        .scan_clk_slow              (scan_clk_slow),
        .scan_spc                   (scan_spc),
        .scan_edt                   (scan_edt),
        .scan_clk_fast              (scan_clk_fast),

        .scan_in_0                  (scan_in_0),
        .scan_out_0                 (scan_out_0),
        .scan_in_1                  (scan_in_1),
        .scan_out_1                 (scan_out_1),
        .scan_in_2                  (scan_in_2),
        .scan_out_2                 (scan_out_2),
        .scan_in_3                  (scan_in_3),
        .scan_out_3                 (scan_out_3),
        .scan_in_4                  (scan_in_4),
        .scan_out_4                 (scan_out_4),
        .scan_in_5                  (scan_in_5),
        .scan_out_5                 (scan_out_5),

        // GPO pads (in TEST_MODE)
        .test_gpo                   (test_gpo),

        // Reserved for future use
        .test_flash_rfu             (test_flash_rfu),

        // External clock input
        .sel_ext_clk                (sel_ext_clk),
        .ext_clk                    (ext_clk)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // GPO Multiplexor
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tassic_gpo_mux tassic_gpo_mux_inst (
        .rst                        (rst),

        // Control of GPO observation
        .gpo_0_src                  (gpo_0_src),
        .gpo_0_div_en               (gpo_0_div_en),
        .gpo_0_div_fact             (gpo_0_div_fact),
        .gpo_0_val                  (gpo_0_val),
        .gpo_1_src                  (gpo_1_src),
        .gpo_1_val                  (gpo_1_val),
        .gpo_2_src                  (gpo_2_src),
        .gpo_2_val                  (gpo_2_val),
        .gpo_3_src                  (gpo_3_src),
        .gpo_3_val                  (gpo_3_val),
        .gpo_4_val                  (gpo_4_val),
        .gpo_int_index              (gpo_int_index),
        .gpo_puf_index              (gpo_puf_index),
        .gpo_alarm_index            (gpo_alarm_index),

        // Signals for GPO observation
        .clk_sys_bus                (clk_sys_bus),
        .clk_sys_cpu                (clk_sys_cpu),
        .clk_sys_mem                (clk_sys_mem),
        .clk_sys_per                (clk_sys_per),
        .clk_sys_tpdi               (clk_sys_tpdi),
        .clk_sys_ss                 (clk_sys_ss),
        .clk_sys_mad_stealed        (clk_sys_mad_stealed),
        .clk_sys_mad                (clk_sys_mad),
        .clk_sys_spect_stealed      (clk_sys_spect_stealed),
        .clk_sys_spect              (clk_sys_spect),
        .clk_sys_cpb_stealed        (clk_sys_cpb_stealed),
        .clk_sys_cpb                (clk_sys_cpb),
        .clk_sys_scb_stealed        (clk_sys_scb_stealed),
        .clk_sys_scb                (clk_sys_scb),
        .clk_sys_scnt               (clk_sys_scnt),
        .clk_sys_mbist              (clk_sys_mbist),
        .clk_sys_fss_stealed        (clk_sys_fss_stealed),
        .clk_sys_fss                (clk_sys_fss),
        .clk_sys_otp                (clk_sys_otp),
        .clk_sys_kdb_stealed        (clk_sys_kdb_stealed),
        .clk_sys_kdb                (clk_sys_kdb),
        .clk_sys_edb_stealed        (clk_sys_edb_stealed),
        .clk_sys_edb                (clk_sys_edb),
        .clk_sys_shield             (clk_sys_shield),
        .clk_sys_puf                (clk_sys_puf),
        .clk_sys_trng_1             (clk_sys_trng_1),
        .clk_sys_trng_2             (clk_sys_trng_2),
        .clk_sys_scs                (clk_sys_scs),
        .clk_sys_em                 (clk_sys_em),

        .bd_osc_out                 (bd_osc_out),
        .bd_clk_in                  (bd_clk_in),
        .bd_clk_stealed             (bd_clk_stealed),
        .rng_clk_ref_out_1          (rng_clk_ref_out_1),
        .rng_clk_ref_out_2          (rng_clk_ref_out_2),

        .por_n_vdd_1v2_0            (por_n_vdd_1v2_0),
        .cpuss_alert_minor          (cpuss_alert_minor),
        .cpuss_alert_major_internal (cpuss_alert_major_internal),
        .cpuss_alert_major_bus      (cpuss_alert_major_bus),
        .ld_alm                     (ld_alm),
        .empd_alarm                 (empd_alarm),
        .cpuss_double_fault_seen    (cpuss_double_fault_seen),
        .macandd_bit_flip           (macandd_bit_flip),
        .ptrng0_alarm_red           (ptrng0_alarm_red),
        .ptrng0_alarm               (ptrng0_alarm),
        .ptrng1_alarm_red           (ptrng1_alarm_red),
        .ptrng1_alarm               (ptrng1_alarm),
        .shield_alarm               (shield_alarm),
        .shield_alarm_red           (shield_alarm_red),
        .sc_alarm_fm                (sc_alarm_fm),
        .scb_bit_flip_err           (scb_bit_flip_err),
        .cpb_bit_flip_err           (cpb_bit_flip_err),
        .spect_bit_flip_err         (spect_bit_flip_err),
        .fss_bit_flip_err           (fss_bit_flip_err),
        .edb_bit_flip_err           (edb_bit_flip_err),
        .kdb_bit_flip_err           (kdb_bit_flip_err),
        .otp_bit_flip_err           (otp_bit_flip_err),
        .socctrl_bit_flip_err       (socctrl_bit_flip_err),

        .macandd_rbus_req           (macandd_rbus_req),
        .macandd_kbus_req           (macandd_kbus_req),
        .macandd_flash_req          (macandd_flash_req),
        .macandd_cpb_req            (macandd_cpb_req),
        .mon_vcc_low_flag           (mon_vcc_low_flag),
        .mon_vcc_high_flag_not      (mon_vcc_high_flag_not),
        .gd_vcc_flag_neg            (gd_vcc_flag_neg),
        .gd_vcc_flag_pos_not        (gd_vcc_flag_pos_not),
        .ts_flag_high               (ts_flag_high),
        .ts_flag_low_not            (ts_flag_low_not),
        .rng_arbiter_out_1          (rng_arbiter_out_1),
        .rng_arbiter_out_2          (rng_arbiter_out_2),
        .puf_req                    (puf_req),
        .ptrng_req                  (ptrng_req),
        .scb_kbus_req               (scb_kbus_req),
        .spect_kbus_req             (spect_kbus_req),
        .fss_kbus_req               (fss_kbus_req),
        .scb_rbus_req               (scb_rbus_req),
        .spect_rbus_req             (spect_rbus_req),
        .fss_rbus_req               (fss_rbus_req),
        .otp_dmi_req                (otp_dmi_req),
        .scb_ci_req                 (scb_ci_req),
        .spect_coi_req              (spect_coi_req),
        .macandd_coi_data_req       (macandd_coi_data_req),

        .macandd_rbus_gnt           (macandd_rbus_gnt),
        .macandd_kbus_gnt           (macandd_kbus_gnt),
        .macandd_flash_gnt          (macandd_flash_gnt),
        .macandd_cpb_gnt            (macandd_cpb_gnt),
        .mon_vcc_low_flag_not       (mon_vcc_low_flag_not),
        .mon_vcc_high_flag          (mon_vcc_high_flag),
        .gd_vcc_flag_neg_not        (gd_vcc_flag_neg_not),
        .gd_vcc_flag_pos            (gd_vcc_flag_pos),
        .ts_flag_high_not           (ts_flag_high_not),
        .ts_flag_low                (ts_flag_low),
        .ptrng0_arb_output          (ptrng0_arb_output),
        .ptrng1_arb_output          (ptrng1_arb_output),
        .puf_gnt                    (puf_gnt),
        .ptrng_gnt                  (ptrng_gnt),
        .scb_kbus_gnt               (scb_kbus_gnt),
        .spect_kbus_gnt             (spect_kbus_gnt),
        .fss_kbus_gnt               (fss_kbus_gnt),
        .scb_rbus_gnt               (scb_rbus_gnt),
        .spect_rbus_gnt             (spect_rbus_gnt),
        .fss_rbus_gnt               (fss_rbus_gnt),
        .otp_dmi_gnt                (otp_dmi_gnt),
        .scb_ci_gnt                 (scb_ci_gnt),
        .spect_coi_gnt              (spect_coi_gnt),
        .macandd_coi_data_gnt       (macandd_coi_data_gnt),

        .ptrng0_dns_output          (ptrng0_dns_output),
        .ptrng1_dns_output          (ptrng1_dns_output),
        .puf_data                   (puf_data),
        .cpuss_int                  (cpuss_int),
        .bd_pm_dig_out              (bd_pm_dig_out),
        .alarm_status               (alarm_status),

        // Observed outputs
        .test_gpo                   (test_gpo)
    );

endmodule

