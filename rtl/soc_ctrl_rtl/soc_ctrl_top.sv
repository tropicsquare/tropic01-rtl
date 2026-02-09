/**************************************************************************************************
* SoC controller - TOP
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module soc_ctrl_top import soc_ctrl_pkg::*; #(
        parameter logic [3:0] G_CPUSS_IRQ_CTRL_REV_CODE,
        parameter logic [3:0] G_CPUSS_TIMERS_REV_CODE,
        parameter logic [3:0] G_SS_REV_CODE,
        parameter logic [3:0] G_SPECT_REV_CODE,
        parameter logic [3:0] G_MACANDD_REV_CODE,
        parameter logic [3:0] G_SOCTRL_REV_CODE,
        parameter logic [3:0] G_FSS_REV_CODE,
        parameter logic [3:0] G_CPB_REV_CODE,
        parameter logic [3:0] G_OTP_REV_CODE,
        parameter logic [3:0] G_SECCNTR_REV_CODE,
        parameter logic [3:0] G_MBIST_REV_CODE,
        parameter logic [3:0] G_SCB_REV_CODE,
        parameter logic [3:0] G_EDB_REV_CODE,
        parameter logic [3:0] G_KDB_REV_CODE
    )(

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
        // Bedrock interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        // POR - We must use POR, NOT synced reset, since we are creating clocks for reset sync
        //       here!
        input  logic                            por_n_vdd_1v2,

        // Analog oscillator output (undivided)
        input  logic                            bd_osc_out,

        // Clock input (muxed with external / scan clock)
        output logic                            bd_clk_in,

        // Stealed clock
        input  logic                            bd_clk_stealed,

        // RNG Clocks
        input  logic                            bd_rng_clk_ref_out_1,
        input  logic                            bd_rng_clk_ref_out_2,
        output logic                            bd_rng_clk_ref_in_1,
        output logic                            bd_rng_clk_ref_in_2,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // External clock signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            sel_ext_clk,
        input  logic                            ext_clk,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Enabling oscillator
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            sck_reqq_nreq,
        output logic                            bd_osc_en,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Manufacturing and test support
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Scan mode
        input  logic                            scan_clk_slow,
        input  logic                            scan_mode,
        input  logic                            scan_rst,

        // Flash test mode
        input  logic                            flash_test_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Output clocks for TASSIC system
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            clk_sys_bus,
        output logic                            clk_sys_cpu,
        output logic                            clk_sys_mem,
        output logic                            clk_sys_per,
        output logic                            clk_sys_tpdi,
        output logic                            clk_sys_ss,
        output logic                            clk_sys_mad_stealed,
        output logic                            clk_sys_mad,
        output logic                            clk_sys_spect_stealed,
        output logic                            clk_sys_spect,
        output logic                            clk_sys_cpb_stealed,
        output logic                            clk_sys_cpb,
        output logic                            clk_sys_scb_stealed,
        output logic                            clk_sys_scb,
        output logic                            clk_sys_scnt,
        output logic                            clk_sys_mbist,
        output logic                            clk_sys_fss_stealed,
        output logic                            clk_sys_fss,
        output logic                            clk_sys_otp,
        output logic                            clk_sys_kdb_stealed,
        output logic                            clk_sys_kdb,
        output logic                            clk_sys_edb_stealed,
        output logic                            clk_sys_edb,
        output logic                            clk_sys_shield,
        output logic                            clk_sys_puf,
        output logic                            clk_sys_trng_1,
        output logic                            clk_sys_trng_2,
        output logic                            clk_sys_scs,
        output logic                            clk_sys_em,

        output logic                            clk_sys,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Security Center interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input logic [C_SCTRL_UTRESET_BITS-1:0]  periph_rst_by_alarm,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Output reset for rest of the platform
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            rst,
        output logic                            rst_n,

        output logic                            rst_cpuss,
        output logic                            rst_mbist,
        output logic                            rst_tpdi,
        output logic                            rst_ss,
        output logic                            rst_mad,
        output logic                            rst_spect,
        output logic                            rst_fss,
        output logic                            rst_seccntr,
        output logic                            rst_otp,
        output logic                            rst_edb,
        output logic                            rst_kdb,
        output logic                            rst_scb,
        output logic                            rst_cpb,
        output logic                            rst_n_shld,
        output logic                            rst_n_puf,
        output logic                            rst_n_trng_1,
        output logic                            rst_n_trng_2,
        output logic                            rst_n_scs,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // PAD configuration
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            pad_cfg_spi_pd,
        output logic [1:0]                      pad_cfg_spi_ds,
        output logic                            pad_cfg_spi_smt,
        output logic                            pad_cfg_spi_sdo_pd,
        output logic                            pad_cfg_tpdi_pd,
        output logic [1:0]                      pad_cfg_tpdi_ds,
        output logic                            pad_cfg_tpdi_smt,
        output logic [1:0]                      pad_cfg_gpo_ds,
        output logic [24:1]                     pad_cfg_iddq,

        output logic                            iddq_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // CPU subsystem control
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [3:0]                      cpuss_fetch_enable,
        output logic [31:0]                     cpuss_boot_addr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // SPECT control
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [15:0]                     spect_start_addr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // GPO observation mux
        ///////////////////////////////////////////////////////////////////////////////////////////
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

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Power management control
        ///////////////////////////////////////////////////////////////////////////////////////////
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

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Revision code trimming
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [3:0]                      cpuss_irq_ctrl_rev_code,
        output logic [3:0]                      cpuss_timers_rev_code,
        output logic [3:0]                      ss_rev_code,
        output logic [3:0]                      spect_rev_code,
        output logic [3:0]                      macandd_rev_code,
        output logic [3:0]                      fss_rev_code,
        output logic [3:0]                      cpb_rev_code,
        output logic [3:0]                      otp_rev_code,
        output logic [3:0]                      sec_cntr_rev_code,
        output logic [3:0]                      mbist_rev_code,
        output logic [3:0]                      scb_rev_code,
        output logic [3:0]                      edb_rev_code,
        output logic [3:0]                      kdb_rev_code,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Bit flips
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            bit_flip_err
    );

    logic                                       soctrl_cfg_osc_en;
    logic                                       soctrl_cfg_div_2;
    logic                                       soctrl_cfg_sck_nreq_en;
    logic [C_SCTRL_CLK_EN_BITS-1:0]             soctrl_cfg_clk_en;
    logic [C_SCTRL_CLK_EN_BITS-1:0]             soctrl_cfg_clk_src;
    logic                                       soctrl_cfg_grst;

    logic [C_SCTRL_UTRESET_BITS-1:0]            utreset;

    // Revision code of SoC controller
    logic [3:0]                                 soctrl_rev_code;

    logic                                       iddq_mode_en;

    logic                                       rst_spect_q;
    logic                                       rst_clk_ctrl;
    logic                                       rst_ext_clk;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    soc_ctrl_reg_map soc_ctrl_reg_map_inst (
        // Clocking and reset
        .clk_sys_bus                (clk_sys_bus),
        .rst                        (rst),

        // AHB bus
        .ahb_hsel                   (ahb_hsel),
        .ahb_hwrite                 (ahb_hwrite),
        .ahb_haddr                  (ahb_haddr),
        .ahb_hsize                  (ahb_hsize),
        .ahb_hwdata                 (ahb_hwdata),
        .ahb_htrans                 (ahb_htrans),
        .ahb_hready                 (ahb_hready),

        .ahb_hready_out             (ahb_hready_out),
        .ahb_hrdata                 (ahb_hrdata),

        // Register map inputs / outputs
        .soctrl_cfg_osc_en          (soctrl_cfg_osc_en),
        .soctrl_cfg_div_2           (soctrl_cfg_div_2),
        .soctrl_cfg_sck_nreq_en     (soctrl_cfg_sck_nreq_en),
        .soctrl_cfg_clk_en          (soctrl_cfg_clk_en),
        .soctrl_cfg_clk_src         (soctrl_cfg_clk_src),
        .soctrl_cfg_grst            (soctrl_cfg_grst),

        .pad_cfg_spi_pd             (pad_cfg_spi_pd),
        .pad_cfg_spi_ds             (pad_cfg_spi_ds),
        .pad_cfg_spi_smt            (pad_cfg_spi_smt),
        .pad_cfg_spi_sdo_pd         (pad_cfg_spi_sdo_pd),
        .pad_cfg_tpdi_pd            (pad_cfg_tpdi_pd),
        .pad_cfg_tpdi_ds            (pad_cfg_tpdi_ds),
        .pad_cfg_tpdi_smt           (pad_cfg_tpdi_smt),
        .pad_cfg_gpo_ds             (pad_cfg_gpo_ds),
        .pad_cfg_iddq               (pad_cfg_iddq),
        .iddq_mode_en               (iddq_mode_en),

        .cpuss_fetch_enable         (cpuss_fetch_enable),
        .cpuss_boot_addr            (cpuss_boot_addr),
        .spect_start_addr           (spect_start_addr),

        // GPO control signals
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

        // Power management
        .bd_debug_mode              (bd_debug_mode),
        .bd_analog_out_sel          (bd_analog_out_sel),
        .bd_digital_out_sel         (bd_digital_out_sel),
        .pm_bg_test                 (pm_bg_test),
        .pm_vdd_2v5_0_ena           (pm_vdd_2v5_0_ena),
        .pm_vdd_1v7_0_ena           (pm_vdd_1v7_0_ena),
        .pm_vdd_1v7_1_ena           (pm_vdd_1v7_1_ena),
        .pm_vref_1v0_0_ena          (pm_vref_1v0_0_ena),
        .pm_vdd_1v2_0_ctrl_imax     (pm_vdd_1v2_0_ctrl_imax),
        .pm_vdd_2v5_0_stby          (pm_vdd_2v5_0_stby),
        .pm_tr_vdd_ana_1            (pm_tr_vdd_ana_1),
        .pm_tr_vdd_ana_2            (pm_tr_vdd_ana_2),
        .pm_tr_vdd_1v2_int          (pm_tr_vdd_1v2_int),
        .pm_tr_vdd_1v2_0            (pm_tr_vdd_1v2_0),
        .pm_tr_vdd_2v5_0            (pm_tr_vdd_2v5_0),
        .pm_tr_vdd_1v7_0            (pm_tr_vdd_1v7_0),
        .pm_tr_vdd_1v7_1            (pm_tr_vdd_1v7_1),
        .pm_tr_vref_1v0_0           (pm_tr_vref_1v0_0),
        .pm_vdd_1v2_shift           (pm_vdd_1v2_shift),
        .pm_vdd_1v7_shift           (pm_vdd_1v7_shift),
        .pm_porlow_1v2              (pm_porlow_1v2),
        .pm_porlow_1v7              (pm_porlow_1v7),
        .pm_rfu                     (pm_rfu),
        .pm_sl_vdd_1v2_0_ena        (pm_sl_vdd_1v2_0_ena),
        .pm_sl_vdd_2v5_0_ena        (pm_sl_vdd_2v5_0_ena),
        .pm_sl_vdd_1v7_0_ena        (pm_sl_vdd_1v7_0_ena),
        .pm_sl_vdd_1v7_1_ena        (pm_sl_vdd_1v7_1_ena),
        .pm_on_clr                  (pm_on_clr),
        .wake_up_clr                (wake_up_clr),
        .wake_up                    (wake_up),

        // User triggered reset
        .utreset                    (utreset),

        // Manufacturing support
        .scan_mode                  (scan_mode),
        .flash_test_mode            (flash_test_mode),

        // Revision code inputs/outputs
        .soctrl_rev_code            (soctrl_rev_code),

        // Others
        .bit_flip_err               (bit_flip_err)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Revision code metal options
    ///////////////////////////////////////////////////////////////////////////////////////////////
    soc_ctrl_mopts #(
        .G_CPUSS_IRQ_CTRL_REV_CODE  (G_CPUSS_IRQ_CTRL_REV_CODE),
        .G_CPUSS_TIMERS_REV_CODE    (G_CPUSS_TIMERS_REV_CODE),
        .G_SS_REV_CODE              (G_SS_REV_CODE),
        .G_SPECT_REV_CODE           (G_SPECT_REV_CODE),
        .G_MACANDD_REV_CODE         (G_MACANDD_REV_CODE),
        .G_SOCTRL_REV_CODE          (G_SOCTRL_REV_CODE),
        .G_FSS_REV_CODE             (G_FSS_REV_CODE),
        .G_CPB_REV_CODE             (G_CPB_REV_CODE),
        .G_OTP_REV_CODE             (G_OTP_REV_CODE),
        .G_SECCNTR_REV_CODE         (G_SECCNTR_REV_CODE),
        .G_MBIST_REV_CODE           (G_MBIST_REV_CODE),
        .G_SCB_REV_CODE             (G_SCB_REV_CODE),
        .G_EDB_REV_CODE             (G_EDB_REV_CODE),
        .G_KDB_REV_CODE             (G_KDB_REV_CODE)
    ) soc_ctrl_mopts_inst (
        .cpuss_irq_ctrl_rev_code    (cpuss_irq_ctrl_rev_code),
        .cpuss_timers_rev_code      (cpuss_timers_rev_code),
        .ss_rev_code                (ss_rev_code),
        .spect_rev_code             (spect_rev_code),
        .macandd_rev_code           (macandd_rev_code),
        .soctrl_rev_code            (soctrl_rev_code),
        .fss_rev_code               (fss_rev_code),
        .cpb_rev_code               (cpb_rev_code),
        .otp_rev_code               (otp_rev_code),
        .sec_cntr_rev_code          (sec_cntr_rev_code),
        .mbist_rev_code             (mbist_rev_code),
        .scb_rev_code               (scb_rev_code),
        .edb_rev_code               (edb_rev_code),
        .kdb_rev_code               (kdb_rev_code)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    soc_ctrl_clk_ctrl soc_ctrl_clk_ctrl_inst (

        // Bedrock interface
        .rst                        (rst),
        .rst_n                      (rst_n),
        .rst_ext_clk                (rst_ext_clk),

        .bd_osc_out                 (bd_osc_out),
        .bd_clk_in                  (bd_clk_in),
        .bd_clk_stealed             (bd_clk_stealed),

        .bd_rng_clk_ref_out_1       (bd_rng_clk_ref_out_1),
        .bd_rng_clk_ref_out_2       (bd_rng_clk_ref_out_2),
        .bd_rng_clk_ref_in_1        (bd_rng_clk_ref_in_1),
        .bd_rng_clk_ref_in_2        (bd_rng_clk_ref_in_2),

        // External clock signals (from outside of chip)
        .ext_clk                    (ext_clk),
        .scan_clk_slow              (scan_clk_slow),

        // Enabling Oscillaotr
        .sck_reqq_nreq              (sck_reqq_nreq),
        .bd_osc_en                  (bd_osc_en),

        // Test modes
        .sel_ext_clk                (sel_ext_clk),
        .scan_mode                  (scan_mode),

        // Register map configuration
        .soctrl_cfg_osc_en          (soctrl_cfg_osc_en),
        .soctrl_cfg_div_2           (soctrl_cfg_div_2),
        .soctrl_cfg_sck_nreq_en     (soctrl_cfg_sck_nreq_en),
        .soctrl_cfg_clk_en          (soctrl_cfg_clk_en),
        .soctrl_cfg_clk_src         (soctrl_cfg_clk_src),

        // Resets (per peripheral)
        .rst_cpuss                  (rst_cpuss),
        .rst_mbist                  (rst_mbist),
        .rst_tpdi                   (rst_tpdi),
        .rst_ss                     (rst_ss),
        .rst_mad                    (rst_mad),
        .rst_spect                  (rst_spect),
        .rst_spect_q                (rst_spect_q),
        .rst_fss                    (rst_fss),
        .rst_seccntr                (rst_seccntr),
        .rst_otp                    (rst_otp),
        .rst_edb                    (rst_edb),
        .rst_kdb                    (rst_kdb),
        .rst_scb                    (rst_scb),
        .rst_cpb                    (rst_cpb),
        .rst_n_shld                 (rst_n_shld),
        .rst_n_puf                  (rst_n_puf),
        .rst_n_trng_1               (rst_n_trng_1),
        .rst_n_trng_2               (rst_n_trng_2),
        .rst_n_scs                  (rst_n_scs),

        .rst_clk_ctrl               (rst_clk_ctrl),

        // Output clocks (per peripheral)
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

        .clk_sys                    (clk_sys)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Reset controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    soc_ctrl_rst_ctrl soc_ctrl_rst_ctrl_inst(
        .por_n_vdd_1v2              (por_n_vdd_1v2),
        .scan_mode                  (scan_mode),
        .scan_rst                   (scan_rst),
        .bd_osc_out                 (bd_osc_out),
        .ext_clk                    (ext_clk),
        .clk_sys                    (clk_sys),

        .rst                        (rst),
        .rst_n                      (rst_n),

        .rst_clk_ctrl               (rst_clk_ctrl),

        .soctrl_cfg_grst            (soctrl_cfg_grst),
        .utreset                    (utreset),
        .periph_rst_by_alarm        (periph_rst_by_alarm),

        // Per peripheral resets
        .rst_cpuss                  (rst_cpuss),
        .rst_mbist                  (rst_mbist),
        .rst_tpdi                   (rst_tpdi),
        .rst_ss                     (rst_ss),
        .rst_mad                    (rst_mad),
        .rst_spect                  (rst_spect),
        .rst_spect_q                (rst_spect_q),
        .rst_fss                    (rst_fss),
        .rst_seccntr                (rst_seccntr),
        .rst_otp                    (rst_otp),
        .rst_edb                    (rst_edb),
        .rst_kdb                    (rst_kdb),
        .rst_scb                    (rst_scb),
        .rst_cpb                    (rst_cpb),
        .rst_n_shld                 (rst_n_shld),
        .rst_n_puf                  (rst_n_puf),
        .rst_n_trng_1               (rst_n_trng_1),
        .rst_n_trng_2               (rst_n_trng_2),
        .rst_n_scs                  (rst_n_scs),

        .rst_ext_clk                (rst_ext_clk)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // IDDQ mode controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    soc_ctrl_iddq_ctrl soc_ctrl_iddq_ctrl_no_scan_inst (

        // Input
        .por_n_vdd_1v2              (por_n_vdd_1v2),
        .bd_osc_out                 (bd_osc_out),
        .iddq_mode_en               (iddq_mode_en),
        .scan_mode                  (scan_mode),

        // Output
        .iddq_mode                  (iddq_mode)
    );

endmodule