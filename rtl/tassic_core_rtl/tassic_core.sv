/**************************************************************************************************
* tassic_core - transparent and auditable digital part
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_core import tassic_pkg::*; import tassic_core_pkg::*; #(
        parameter G_CPUSS_ROM_CODE_PATH         = "",
        parameter G_SPECT_CONST_ROM_CODE_PATH   = ""
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Pads interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        pad1_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad1_cfg,
        input  logic                        pad2_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad2_cfg,
        input  logic                        pad3_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad3_cfg,
        input  logic                        pad4_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad4_cfg,
        input  logic                        pad5_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad5_cfg,
        input  logic                        pad6_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad6_cfg,
        input  logic                        pad7_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad7_cfg,
        input  logic                        pad8_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad8_cfg,
        input  logic                        pad12_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad12_cfg,
        input  logic                        pad13_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad13_cfg,
        input  logic                        pad14_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad14_cfg,
        input  logic                        pad15_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad15_cfg,
        input  logic                        pad16_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad16_cfg,
        input  logic                        pad17_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad17_cfg,
        input  logic                        pad18_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad18_cfg,
        input  logic                        pad19_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad19_cfg,
        input  logic                        pad20_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad20_cfg,
        input  logic                        pad21_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad21_cfg,
        input  logic                        pad22_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad22_cfg,
        input  logic                        pad23_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad23_cfg,
        input  logic                        pad24_di,
        output logic [C_PAD_CFG_BITS-1:0]   pad24_cfg,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Bedrock interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        bd_rst_n,
        output logic                        bd_scan_mode,
        output logic                        bd_clk_sys_shield,
        output logic                        bd_clk_sys_puf,
        output logic                        bd_clk_sys_trng_1,
        output logic                        bd_clk_sys_trng_2,
        output logic                        bd_clk_sys_scs,
        output logic                        bd_clk_sys_em,
        input  logic                        bd_osc_out,
        output logic                        bd_osc_en,
        input  logic                        bd_rng_clk_ref_out_1,
        input  logic                        bd_rng_clk_ref_out_2,
        output logic                        bd_clk_in,
        output logic                        bd_rng_clk_ref_in_1,
        output logic                        bd_rng_clk_ref_in_2,
        input  logic                        bd_clk_stealed,
        input  logic                        bd_rng_arbiter_out_1,
        input  logic                        bd_rng_arbiter_out_2,

        output logic                        bd_sys_rst_n_shld,
        output logic                        bd_sys_rst_n_puf,
        output logic                        bd_sys_rst_n_trng_1,
        output logic                        bd_sys_rst_n_trng_2,
        output logic                        bd_sys_rst_n_scs,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // PUF IP
        ///////////////////////////////////////////////////////////////////////////////////////////

        // APB bus
        output logic                        puf_penable,
        output logic                        puf_psel,
        output logic                        puf_pwrite,
        output logic [4:0]                  puf_paddr,
        output logic [31:0]                 puf_pwdata,
        input  logic                        puf_pready,
        input  logic [31:0]                 puf_prdata,

        // Direct control interface
        output logic                        puf_rnd,
        output logic [3:0]                  puf_secure_dft,
        input  logic                        puf_int,

        output logic                        puf_req,
        input  logic                        puf_gnt,
        input  logic [255:0]                puf_data,
        output logic [31:0]                 puf_challenge,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // PTRNG 0
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        ptrng0_penable,
        output logic                        ptrng0_psel,
        output logic                        ptrng0_pwrite,
        output logic [3:0]                  ptrng0_paddr,
        output logic [31:0]                 ptrng0_pwdata,
        input  logic                        ptrng0_pready,
        input  logic [31:0]                 ptrng0_prdata,
        output logic                        ptrng0_red_enable,
        input  logic                        ptrng0_arb_output,
        input  logic                        ptrng0_dns_output,
        input  logic                        ptrng0_int,
        input  logic                        ptrng0_alarm_red,
        input  logic                        ptrng0_alarm,
        output logic                        ptrng0_cfg_lock,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // PTRNG 1
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        ptrng1_penable,
        output logic                        ptrng1_psel,
        output logic                        ptrng1_pwrite,
        output logic [3:0]                  ptrng1_paddr,
        output logic [31:0]                 ptrng1_pwdata,
        input  logic                        ptrng1_pready,
        input  logic [31:0]                 ptrng1_prdata,
        output logic                        ptrng1_red_enable,
        input  logic                        ptrng1_arb_output,
        input  logic                        ptrng1_dns_output,
        input  logic                        ptrng1_int,
        input  logic                        ptrng1_alarm_red,
        input  logic                        ptrng1_alarm,
        output logic                        ptrng1_cfg_lock,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // PTRNGs direct entropy access
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        bd_ptrng_req,
        input  logic                        bd_ptrng_gnt,
        input  logic [31:0]                 bd_ptrng_data,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // SECURE CLOCK SOURCE
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        sc_penable,
        output logic                        sc_psel,
        output logic                        sc_pwrite,
        output logic [1:0]                  sc_paddr,
        output logic [31:0]                 sc_pwdata,
        input  logic                        sc_pready,
        input  logic [31:0]                 sc_prdata,

        output logic                        sc_alea,
        input  logic                        sc_alarm_fm,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // SHIELD IP and SHIELD 2 IP
        ///////////////////////////////////////////////////////////////////////////////////////////

        output logic                        shield_penable,
        output logic                        shield_psel,
        output logic                        shield_pwrite,
        output logic [1:0]                  shield_paddr,
        output logic [31:0]                 shield_pwdata,
        input  logic                        shield_pready,
        input  logic [31:0]                 shield_prdata,

        output logic                        shield_2_penable,
        output logic                        shield_2_psel,
        output logic                        shield_2_pwrite,
        output logic [1:0]                  shield_2_paddr,
        output logic [31:0]                 shield_2_pwdata,
        input  logic                        shield_2_pready,
        input  logic [31:0]                 shield_2_prdata,

        output logic                        shield_cfg_lock,
        output logic                        shield_red_enable,
        input  logic                        shield_alarm_red,
        input  logic                        shield_alarm,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Power manager
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        pm_bg_test,
        output logic                        pm_vdd_2v5_0_ena,
        output logic                        pm_vdd_1v7_0_ena,
        output logic                        pm_vdd_1v7_1_ena,
        output logic                        pm_vref_1v0_0_ena,
        output logic  [1:0]                 pm_vdd_1v2_0_ctrl_imax,
        output logic                        pm_vdd_2v5_0_stby,
        output logic  [3:0]                 pm_tr_vdd_ana_1,
        output logic  [3:0]                 pm_tr_vdd_ana_2,
        output logic  [3:0]                 pm_tr_vdd_1v2_int,
        output logic  [3:0]                 pm_tr_vdd_1v2_0,
        output logic  [3:0]                 pm_tr_vdd_2v5_0,
        output logic  [3:0]                 pm_tr_vdd_1v7_0,
        output logic  [3:0]                 pm_tr_vdd_1v7_1,
        output logic  [3:0]                 pm_tr_vref_1v0_0,
        output logic                        pm_vdd_1v2_shift,
        output logic                        pm_vdd_1v7_shift,
        output logic                        pm_porlow_1v2,
        output logic                        pm_porlow_1v7,
        output logic  [3:0]                 pm_rfu,
        output logic  [3:0]                 pm_sl_vdd_1v2_0_ena,
        output logic  [2:0]                 pm_sl_vdd_2v5_0_ena,
        output logic  [2:0]                 pm_sl_vdd_1v7_0_ena,
        output logic  [2:0]                 pm_sl_vdd_1v7_1_ena,

        input  logic                        por_n_vdd_1v2_0,
        input  logic                        por_n_vdd_2v5_0,
        input  logic                        por_n_vdd_1v7_0,
        input  logic                        por_n_vdd_1v7_1,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Laser detector interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        ld_reset_n,
        output logic                        ld_set_n,

        input  logic                        ld_alm,
        input  logic                        ld_dft,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // EM Pulse Detector interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        empd_alarm,

        output logic                        empd_bad_init_data,
        output logic                        empd_init_ena,
        output logic                        empd_set_n,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Wake-up detector
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        pm_on_clr,
        output logic                        wake_up_clr,
        input  logic                        wake_up,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Voltage monitor
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        mon_vcc_ena,
        input  logic                        mon_vcc_low_flag,
        input  logic                        mon_vcc_low_flag_not,
        input  logic                        mon_vcc_high_flag,
        input  logic                        mon_vcc_high_flag_not,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Glitch detector
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        gd_vcc_clear,
        output logic                        gd_vcc_test,
        input  logic                        gd_vcc_flag_neg,
        input  logic                        gd_vcc_flag_neg_not,
        input  logic                        gd_vcc_flag_pos,
        input  logic                        gd_vcc_flag_pos_not,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Temperature sensor
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        ts_clear_high,
        output logic                        ts_clear_low,
        output logic                        ts_ena,
        output logic                        ts_test,
        input  logic                        ts_flag_high,
        input  logic                        ts_flag_high_not,
        input  logic                        ts_flag_low,
        input  logic                        ts_flag_low_not,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Test interface and control
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [3:0]                  bd_debug_mode,
        output logic [3:0]                  bd_ctrl_pm_analog_out,
        output logic [3:0]                  bd_ctrl_pm_dig_out,
        input  logic                        bd_pm_dig_out,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Flash subsystem
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Clock, reset and power
        output logic                        clk_sys_fss,
        output logic                        clk_sys_fss_stealed,
        output logic                        sys_rst_fss,
        output logic [2:0]                  fss_power_state,

        // AHB Slave interface
        output logic                        fss_ahb_hsel,
        output logic                        fss_ahb_hwrite,
        output logic [2:0]                  fss_ahb_hsize,
        output logic [1:0]                  fss_ahb_htrans,
        output logic [19:0]                 fss_ahb_haddr,
        output logic [31:0]                 fss_ahb_hwdata,
        output logic                        fss_ahb_hready_in,
        input  logic [31:0]                 fss_ahb_hrdata,
        input  logic                        fss_ahb_hready,

        // Interrupt(s)
        input logic                         int_fss,

        // DMI Interfaces
        output logic                        fss_dmi_req             [C_FSS_NUM_DMIS],
        input  logic                        fss_dmi_gnt             [C_FSS_NUM_DMIS],
        output logic [31:0]                 fss_dmi_wdata           [C_FSS_NUM_DMIS],
        input  logic [31:0]                 fss_dmi_rdata           [C_FSS_NUM_DMIS],
        output logic [31:0]                 fss_dmi_address         [C_FSS_NUM_DMIS],
        output logic [3:0]                  fss_dmi_opcode          [C_FSS_NUM_DMIS],
        input  logic                        fss_dmi_error           [C_FSS_NUM_DMIS],

        // KBUS master interface
        input  logic                        fss_kbus_req,
        output logic                        fss_kbus_gnt,
        input  logic [31:0]                 fss_kbus_wdata,
        output logic [31:0]                 fss_kbus_rdata,
        input  logic [3:0]                  fss_kbus_opcode,
        input  logic [7:0]                  fss_kbus_type,
        input  logic [7:0]                  fss_kbus_slot,
        input  logic [7:0]                  fss_kbus_offset,
        output logic                        fss_kbus_error,

        // RBUS master interface
        output logic                        fss_rbus_gnt,
        input  logic                        fss_rbus_req,
        input  logic                        fss_rbus_fresh,
        output logic [31:0]                 fss_rbus_rdata,

        // Flash Memory Macro SPI interface
        output logic                        fss_spi_clk,
        output logic                        fss_spi_cs,
        output logic                        fss_spi_sdi,
        input  logic                        fss_spi_sdo,
        input  logic                        fss_spi_sdo_flag,

        // MBIST interface
        output logic                        fss_mbist_en,
        output logic                        fss_mbist_clk,
        output logic                        fss_mbist_cs,
        output logic                        fss_mbist_write,
        output logic [6:0]                  fss_mbist_addr,
        output logic [38:0]                 fss_mbist_wdata,
        input  logic [38:0]                 fss_mbist_rdata,

        // Others
        output logic                        fss_scan_mode,
        output logic                        flash_test_mode,
        output logic [3:0]                  fss_rev_code,
        output logic [31:0]                 fss_rubbish,
        output logic [31:0]                 fss_lock_bus,
        input  logic                        fss_bit_flip_err,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Life-cycle eFuse interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        efuse0_dout,
        output logic                        efuse0_enb,
        output logic                        efuse0_read,
        output logic                        efuse0_program,
        output logic [2:0]                  efuse0_addr,

        input  logic                        efuse1_dout,
        output logic                        efuse1_enb,
        output logic                        efuse1_read,
        output logic                        efuse1_program,
        output logic [2:0]                  efuse1_addr,

        input  logic                        efuse2_dout,
        output logic                        efuse2_enb,
        output logic                        efuse2_read,
        output logic                        efuse2_program,
        output logic [2:0]                  efuse2_addr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OTP memory + OTP controller interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        output logic                        clk_sys_otp,
        output logic                        rst_otp,

        // Revision code trimming
        output logic [3:0]                  otp_rev_code,

        // AHB slave interface
        output logic                        otp_ahb_hsel,
        output logic                        otp_ahb_hwrite,
        output logic [2:0]                  otp_ahb_hsize,
        output logic [1:0]                  otp_ahb_htrans,
        output logic [13:0]                 otp_ahb_haddr,
        output logic [31:0]                 otp_ahb_hwdata,
        output logic                        otp_ahb_hready_in,
        input  logic [31:0]                 otp_ahb_hrdata,
        input  logic                        otp_ahb_hready,

        // OTP DMI interfaces
        output logic                        otp_dmi_req      [C_OTP_NUM_DMIS],
        input  logic                        otp_dmi_gnt      [C_OTP_NUM_DMIS],
        output logic [31:0]                 otp_dmi_wdata    [C_OTP_NUM_DMIS],
        input  logic [31:0]                 otp_dmi_rdata    [C_OTP_NUM_DMIS],
        output logic [31:0]                 otp_dmi_address  [C_OTP_NUM_DMIS],
        output logic [3:0]                  otp_dmi_opcode   [C_OTP_NUM_DMIS],
        input  logic                        otp_dmi_error    [C_OTP_NUM_DMIS],

        // Others
        input  logic                        int_otp,
        input  logic                        otp_bit_flip_err,
        output logic [31:0]                 otp_rubbish,

        output logic                        otp_scan_mode,
        output logic [31:0]                 otp_lock_bus
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Internal signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Local signals / Soc specific stuff
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Test mode signals
    logic                               test_mode;

    // Scan mode signals

    // Scan_mode input from pad, ungated by security center!
    logic                               scan_mode_from_pad;

    // "Real" scan_mode gating signals after life-cycle control.
    // Controls whether the device is in scan mode!
    // Each scan chain input gated separately
    logic                               scan_mode;

    // Scan mode for scan chain inputs/outputs
    logic                               scan_mode_scan_en;
    logic                               scan_mode_scan_clk_slow;
    logic                               scan_mode_scan_clk_fast;
    logic                               scan_mode_scan_rst;
    logic                               scan_mode_scan_spc;
    logic                               scan_mode_scan_edt;

    logic                               scan_mode_scan_in_0;
    logic                               scan_mode_scan_out_0;

    logic                               scan_mode_scan_in_1;
    logic                               scan_mode_scan_out_1;

    logic                               scan_mode_scan_in_2;
    logic                               scan_mode_scan_out_2;

    logic                               scan_mode_scan_in_3;
    logic                               scan_mode_scan_out_3;

    logic                               scan_mode_scan_in_4;
    logic                               scan_mode_scan_out_4;

    logic                               scan_mode_scan_in_5;
    logic                               scan_mode_scan_out_5;

    // Locking of GPO observation
    logic                               gpo_0_en;
    logic                               gpo_1_en;
    logic                               gpo_2_en;
    logic                               gpo_3_en;

    logic                               scan_rst;
    logic                               scan_clk_slow;

    // Flash Memory Macro SPI interface
    logic                               fss_spi_ungated_clk;
    logic                               fss_spi_ungated_cs;
    logic                               fss_spi_ungated_sdi;
    logic                               fss_spi_ungated_sdo;
    logic                               fss_spi_ungated_sdo_flag;

    // IDDQ mode
    logic                               iddq_mode;

    // External clock input
    logic                               sel_ext_clk;
    logic                               sel_ext_clk_gated;
    logic                               ext_clk;

    // Oscillator enable from serial subsystem
    logic                               sck_reqq_nreq;

    // Clocks for IPs
    logic                               clk_sys_bus;
    logic                               clk_sys_cpu;
    logic                               clk_sys_mem;
    logic                               clk_sys_per;
    logic                               clk_sys_tpdi;
    logic                               clk_sys_ss;
    logic                               clk_sys_mad_stealed;
    logic                               clk_sys_mad;
    logic                               clk_sys_spect_stealed;
    logic                               clk_sys_spect;
    logic                               clk_sys_cpb_stealed;
    logic                               clk_sys_cpb;
    logic                               clk_sys_scb_stealed;
    logic                               clk_sys_scb;
    logic                               clk_sys_scnt;
    logic                               clk_sys_mbist;
    logic                               clk_sys_kdb_stealed;
    logic                               clk_sys_kdb;
    logic                               clk_sys_edb_stealed;
    logic                               clk_sys_edb;
    logic                               clk_sys_shield;
    logic                               clk_sys_puf;
    logic                               clk_sys_trng_1;
    logic                               clk_sys_trng_2;
    logic                               clk_sys_scs;
    logic                               clk_sys_em;

    logic                               clk_sys;

    // Resets, synchronized to clk_sys domain
    logic                               sys_rst;
    logic                               sys_rst_n;

    logic                               sys_rst_cpuss;
    logic                               sys_rst_mbist;
    logic                               sys_rst_tpdi;
    logic                               sys_rst_ss;
    logic                               sys_rst_mad;
    logic                               sys_rst_spect;
    logic                               sys_rst_seccntr;
    logic                               sys_rst_otp;
    logic                               sys_rst_edb;
    logic                               sys_rst_kdb;
    logic                               sys_rst_scb;
    logic                               sys_rst_cpb;
    logic                               sys_rst_n_shld;
    logic                               sys_rst_n_puf;
    logic                               sys_rst_n_trng_1;
    logic                               sys_rst_n_trng_2;
    logic                               sys_rst_n_scs;

    // Generated reset from Security Center Alarm
    // C_SCTRL_UTRESET_BITS purposefully hardcoded to avoid dependency
    logic [17:0]                        periph_rst_by_alarm;

    // CPU subsystem configuration
    logic [3:0]                         cpuss_fetch_enable_soc_ctrl;
    logic [3:0]                         cpuss_fetch_enable_gated;
    logic [31:0]                        cpuss_boot_addr;

    // Revision code trimming
    logic [3:0]                         cpuss_irq_ctrl_rev_code;
    logic [3:0]                         cpuss_timers_rev_code;
    logic [3:0]                         ss_rev_code;
    logic [3:0]                         spect_rev_code;
    logic [3:0]                         cpb_rev_code;
    logic [3:0]                         macandd_rev_code;
    logic [3:0]                         sec_cntr_rev_code;
    logic [3:0]                         mbist_rev_code;
    logic [3:0]                         scb_rev_code;
    logic [3:0]                         edb_rev_code;
    logic [3:0]                         kdb_rev_code;

    // SPECT
    logic [15:0]                        spect_start_addr;

    // Pad config (drive strength, pull down, Smitt trigger)
    // Soc Controller -> GPIO matrix
    logic                               pad_cfg_spi_pd;
    logic [1:0]                         pad_cfg_spi_ds;
    logic                               pad_cfg_spi_smt;
    logic                               pad_cfg_spi_sdo_pd;
    logic                               pad_cfg_tpdi_pd;
    logic [1:0]                         pad_cfg_tpdi_ds;
    logic [1:0]                         pad_cfg_gpo_ds;
    logic                               pad_cfg_tpdi_smt;
    logic [24:1]                        pad_cfg_iddq;

    // GPO observation mux
    logic [5:0]                         gpo_0_src;
    logic                               gpo_0_div_en;
    logic [1:0]                         gpo_0_div_fact;
    logic                               gpo_0_val;
    logic [5:0]                         gpo_1_src;
    logic                               gpo_1_val;
    logic [5:0]                         gpo_2_src;
    logic                               gpo_2_val;
    logic [5:0]                         gpo_3_src;
    logic                               gpo_3_val;
    logic                               gpo_4_val;
    logic [4:0]                         gpo_int_index;
    logic [7:0]                         gpo_puf_index;
    logic [5:0]                         gpo_alarm_index;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Security related signals / alarms
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Security related signals
    logic [31:0]                        lock_bus;

    // Random data for pre-charge for individual IP Cores
    logic [31:0]                        rubbish_scb;
    logic [31:0]                        rubbish_cpb;
    logic [31:0]                        rubbish_macandd;
    logic [31:0]                        rubbish_spect;
    logic [31:0]                        rubbish_kdb;
    logic [31:0]                        rubbish_fss;
    logic [7:0]                         rubbish_mbist;
    logic [31:0]                        rubbish_otp;

    // CPU Subsystem alerts
    logic                               cpuss_alert_minor;
    logic                               cpuss_alert_major_internal;
    logic                               cpuss_alert_major_bus;
    logic                               cpuss_double_fault_seen;

    // Bit flip errors from all over the design
    logic                               macandd_bit_flip;
    logic                               scb_bit_flip_err;
    logic                               cpb_bit_flip_err;
    logic                               spect_bit_flip_err;
    logic                               edb_bit_flip_err;
    logic                               kdb_bit_flip_err;
    logic                               socctrl_bit_flip_err;

    // Active alamrs
    logic [34:0]                        alarm_status;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupts
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Serial subsystem
    logic                               int_reqq_nety;
    logic                               int_reqq_wmlvl;
    logic                               int_rspq_full;
    logic                               int_rspq_wmlvl;

    // SPECT
    logic                               int_spect_done;
    logic                               int_spect_err;

    // MAC and Destroy
    logic                               int_macandd_done;
    logic                               int_macandd_flash_read_err;
    logic                               int_macandd_bit_flip_err;

    // Command Processing block
    logic                               int_cpb_pcd;
    logic                               int_cpb_cna;

    // Key Distribution Block
    logic                               int_kdb;

    // Entropy Distribution Block
    logic                               int_edb;

    // MBIST
    logic                               int_mbist;

    // Secure Channel Block
    logic                               int_scb;

    // Security Center
    logic                               int_scnt_a;
    logic                               int_scnt_b;
    logic                               int_scnt_c;

    // CPU Subsystem Interrupt input
    logic [31:0]                        cpuss_int;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Communication buses / Cryptography pipeline buses
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // SPI (from outside of TASSIC)
    //  GPIO Matrix <-> Serial subsystem
    logic                               ss_csn;
    logic                               ss_sck;
    logic                               ss_sdi;
    logic                               ss_sdo;
    logic                               ss_sdo_oe;

    // Delayed chip select by 10-20 ns
    logic                               ss_csn_delayed;

    // TPDI (from outside of TASSIC)
    //  GPIO Matrix <-> TPDI/LSU Bridge
    logic                               tpdi_clk;
    logic                               tpdi_csn;
    logic [3:0]                         tpdi_din;
    logic [3:0]                         tpdi_dout;
    logic [3:0]                         tpdi_doen;
    logic                               tpdi_rdy;

    // LSU Interface
    //  TPDI LSU Bridge <-> Security Center
    logic                               tpdi_lsu_req;
    logic [31:0]                        tpdi_lsu_addr;
    logic                               tpdi_lsu_we;
    logic [31:0]                        tpdi_lsu_wdata;
    logic [3:0]                         tpdi_lsu_be;
    logic                               tpdi_lsu_gnt;
    logic                               tpdi_lsu_rvalid;
    logic [31:0]                        tpdi_lsu_rdata;

    // LSU Interface
    //  Security Center <-> CPU SUbsystem
    logic                               tpdi_lsu_gated_req;
    logic [31:0]                        tpdi_lsu_gated_addr;
    logic                               tpdi_lsu_gated_we;
    logic [31:0]                        tpdi_lsu_gated_wdata;
    logic [3:0]                         tpdi_lsu_gated_be;
    logic                               tpdi_lsu_gated_gnt;
    logic                               tpdi_lsu_gated_rvalid;
    logic [31:0]                        tpdi_lsu_gated_rdata;

    // MAC-and-Destroy Flash Subsystem (FSS) interface
    //  MAC-and-Destroy <-> Bedrock TASSIC Proxy
    logic                               macandd_flash_req;
    logic                               macandd_flash_gnt;
    logic                               macandd_flash_err;
    logic [3:0]                         macandd_flash_opcode;

    logic [7:0]                         macandd_flash_sector;
    logic [31:0]                        macandd_flash_write_data;
    logic [6:0]                         macandd_flash_address;
    logic [31:0]                        macandd_flash_read_data;

    logic [31:0]                        macandd_fss_dmi_addr;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB Buses
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // CPU Subsystem (M) -> Crossbar (S)
    logic                               ahb_hsel;
    logic                               ahb_hwrite;
    logic [2:0]                         ahb_hsize;
    logic [1:0]                         ahb_htrans;
    logic [31:0]                        ahb_haddr;
    logic [31:0]                        ahb_hwdata;
    logic [31:0]                        ahb_hrdata;
    logic                               ahb_hready;

    // Crossbar (M) -> SoC Controller (S)
    logic                               socctrl_ahb_hsel;
    logic                               socctrl_ahb_hwrite;
    logic [C_SOCCTRL_ADDR_WIDTH-1:0]    socctrl_ahb_haddr;
    logic [2:0]                         socctrl_ahb_hsize;
    logic [31:0]                        socctrl_ahb_hwdata;
    logic [1:0]                         socctrl_ahb_htrans;
    logic                               socctrl_ahb_hready;

    logic                               socctrl_ahb_hready_out;
    logic [31:0]                        socctrl_ahb_hrdata;

    // Crossbar (M) -> Security Monitor (S)
    logic                               seccntr_ahb_hsel;
    logic                               seccntr_ahb_hwrite;
    logic [C_SECCNTR_ADDR_WIDTH-1:0]    seccntr_ahb_haddr;
    logic [2:0]                         seccntr_ahb_hsize;
    logic [31:0]                        seccntr_ahb_hwdata;
    logic [1:0]                         seccntr_ahb_htrans;
    logic                               seccntr_ahb_hready;

    logic                               seccntr_ahb_hready_out;
    logic [31:0]                        seccntr_ahb_hrdata;

    // Crossbar (M) -> Serial subsystem (S)
    logic                               ss_ahb_hsel;
    logic                               ss_ahb_hwrite;
    logic [C_SS_ADDR_WIDTH-1:0]         ss_ahb_haddr;
    logic [2:0]                         ss_ahb_hsize;
    logic [31:0]                        ss_ahb_hwdata;
    logic [1:0]                         ss_ahb_htrans;
    logic                               ss_ahb_hready;

    logic                               ss_ahb_hready_out;
    logic [31:0]                        ss_ahb_hrdata;

    // Crossbar (M) -> Secure Channel Block (S)
    logic                               scb_ahb_hsel;
    logic [C_SCB_ADDR_WIDTH-1:0]        scb_ahb_haddr;
    logic                               scb_ahb_hwrite;
    logic [2:0]                         scb_ahb_hsize;
    logic [1:0]                         scb_ahb_htrans;
    logic [31:0]                        scb_ahb_hwdata;
    logic [31:0]                        scb_ahb_hrdata;
    logic                               scb_ahb_hready_in;
    logic                               scb_ahb_hready;

    // Crossbar (M) -> Command Processing Block (S)
    logic                               cpb_ahb_hsel;
    logic                               cpb_ahb_hwrite;
    logic [C_CPB_ADDR_WIDTH-1:0]        cpb_ahb_haddr;
    logic [2:0]                         cpb_ahb_hsize;
    logic [31:0]                        cpb_ahb_hwdata;
    logic [1:0]                         cpb_ahb_htrans;
    logic                               cpb_ahb_hready;

    logic                               cpb_ahb_hready_out;
    logic [31:0]                        cpb_ahb_hrdata;

    // Crossbar (M) -> MAC and Destroy (S)
    logic                               macandd_ahb_hsel;
    logic                               macandd_ahb_hwrite;
    logic [C_MAD_ADDR_WIDTH-1:0]        macandd_ahb_haddr;
    logic [2:0]                         macandd_ahb_hsize;
    logic [31:0]                        macandd_ahb_hwdata;
    logic [1:0]                         macandd_ahb_htrans;
    logic                               macandd_ahb_hready;

    logic                               macandd_ahb_hready_out;
    logic [31:0]                        macandd_ahb_hrdata;

    // Crossbar (M) -> SPECT (S)
    logic                               spect_ahb_hsel;
    logic                               spect_ahb_hwrite;
    logic [C_SPECT_ADDR_WIDTH-1:0]      spect_ahb_haddr;
    logic [2:0]                         spect_ahb_hsize;
    logic [31:0]                        spect_ahb_hwdata;
    logic [1:0]                         spect_ahb_htrans;
    logic                               spect_ahb_hready;

    logic                               spect_ahb_hready_out;
    logic [31:0]                        spect_ahb_hrdata;

    // Crossbar (M) -> Entropy Distribution Block (S)
    logic                               edb_ahb_hsel;
    logic                               edb_ahb_hwrite;
    logic [C_EDB_ADDR_WIDTH-1:0]        edb_ahb_haddr;
    logic [2:0]                         edb_ahb_hsize;
    logic [31:0]                        edb_ahb_hwdata;
    logic [1:0]                         edb_ahb_htrans;
    logic                               edb_ahb_hready;

    logic                               edb_ahb_hready_out;
    logic [31:0]                        edb_ahb_hrdata;

    // Crossbar (M) -> Key Distribution Block (S)
    logic                               kdb_ahb_hsel;
    logic                               kdb_ahb_hwrite;
    logic [C_KDB_ADDR_WIDTH-1:0]        kdb_ahb_haddr;
    logic [2:0]                         kdb_ahb_hsize;
    logic [31:0]                        kdb_ahb_hwdata;
    logic [1:0]                         kdb_ahb_htrans;
    logic                               kdb_ahb_hready;

    logic                               kdb_ahb_hready_out;
    logic [31:0]                        kdb_ahb_hrdata;

    // Crossbar (M) -> AHB/APB bridge to Bedrock (S)
    logic                               bd_ahb_hsel;
    logic                               bd_ahb_hwrite;
    logic [C_BD_ADDR_WIDTH-1:0]         bd_ahb_haddr;
    logic [2:0]                         bd_ahb_hsize;
    logic [31:0]                        bd_ahb_hwdata;
    logic [1:0]                         bd_ahb_htrans;

    logic                               bd_ahb_hready_out;
    logic [31:0]                        bd_ahb_hrdata;

    // Crossbar (M) -> MBIST (S)
    logic                               mbist_ahb_hsel;
    logic                               mbist_ahb_hwrite;
    logic [C_MBIST_ADDR_WIDTH-1:0]      mbist_ahb_haddr;
    logic [2:0]                         mbist_ahb_hsize;
    logic [31:0]                        mbist_ahb_hwdata;
    logic                               mbist_ahb_hready_in;

    logic                               mbist_ahb_hready;
    logic [31:0]                        mbist_ahb_hrdata;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Auxiliarly signals for APB buses
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [6:0]                         sc_paddr_full;
    logic [6:0]                         puf_paddr_full;
    logic [6:0]                         ptrng0_paddr_full;
    logic [6:0]                         ptrng1_paddr_full;
    logic [6:0]                         shield_paddr_full;
    logic [6:0]                         shield_2_paddr_full;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // KBUS Buses
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Secure Channel Block (M) -> Key Distribution Block (S)
    logic                               scb_kbus_gnt;
    logic                               scb_kbus_req;
    logic                               scb_kbus_error;
    logic [3:0]                         scb_kbus_opcode;
    logic [7:0]                         scb_kbus_slot;
    logic [7:0]                         scb_kbus_type;
    logic [7:0]                         scb_kbus_offset;
    logic [31:0]                        scb_kbus_rdata;
    logic [31:0]                        scb_kbus_wdata;

    // SPECT (M) -> Key Distribution Block (S)
    logic                               spect_kbus_gnt;
    logic                               spect_kbus_req;
    logic                               spect_kbus_error;
    logic [3:0]                         spect_kbus_opcode;
    logic [7:0]                         spect_kbus_slot;
    logic [7:0]                         spect_kbus_type;
    logic [7:0]                         spect_kbus_offset;
    logic [31:0]                        spect_kbus_rdata;
    logic [31:0]                        spect_kbus_wdata;

    // MACANDD (M) -> Key Distribution Block (S)
    logic                               macandd_kbus_gnt;
    logic                               macandd_kbus_req;
    logic                               macandd_kbus_error;
    logic [3:0]                         macandd_kbus_opcode;
    logic [7:0]                         macandd_kbus_slot;
    logic [7:0]                         macandd_kbus_type;
    logic [2:0]                         macandd_kbus_offset;
    logic [31:0]                        macandd_kbus_rdata;
    logic [31:0]                        macandd_kbus_wdata;

    // Key ID from MAC-and-Destroy
    logic                               macandd_key_id;

    // Merged bus on IO of Key Distribution Block
    logic                               kdb_kbus_gnt    [C_NUM_KBUS_SLAVES];
    logic                               kdb_kbus_req    [C_NUM_KBUS_SLAVES];
    logic                               kdb_kbus_error  [C_NUM_KBUS_SLAVES];
    logic [3:0]                         kdb_kbus_opcode [C_NUM_KBUS_SLAVES];
    logic [7:0]                         kdb_kbus_slot   [C_NUM_KBUS_SLAVES];
    logic [7:0]                         kdb_kbus_type   [C_NUM_KBUS_SLAVES];
    logic [7:0]                         kdb_kbus_offset [C_NUM_KBUS_SLAVES];
    logic [31:0]                        kdb_kbus_rdata  [C_NUM_KBUS_SLAVES];
    logic [31:0]                        kdb_kbus_wdata  [C_NUM_KBUS_SLAVES];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RBUS Buses
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Secure Channel Block (M) -> Entropy Distribution Block (S)
    logic                               scb_rbus_gnt;
    logic                               scb_rbus_req;
    logic                               scb_rbus_fresh;
    logic [31:0]                        scb_rbus_rdata;

    // SPECT (M) -> Entropy Distribution Block (S)
    logic                               spect_rbus_gnt;
    logic                               spect_rbus_req;
    logic                               spect_rbus_fresh;
    logic [31:0]                        spect_rbus_rdata;

    // MACANDD (M) -> Entropy Distribution Block (S)
    logic                               macandd_rbus_gnt;
    logic                               macandd_rbus_req;
    logic                               macandd_rbus_fresh;
    logic [31:0]                        macandd_rbus_rdata;

    // Merged bus on IO of Entropy Distribution Block
    logic                               edb_rbus_req   [C_NUM_RBUS_SLAVES];
    logic                               edb_rbus_gnt   [C_NUM_RBUS_SLAVES];
    logic                               edb_rbus_fresh [C_NUM_RBUS_SLAVES];
    logic [31:0]                        edb_rbus_data  [C_NUM_RBUS_SLAVES];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Command interfaces
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Secure Channel Block (M) -> CPB (S)
    logic                               scb_ci_gnt;
    logic                               scb_ci_req;
    logic                               scb_ci_write;
    logic [31:0]                        scb_ci_rdata;
    logic [31:0]                        scb_ci_wdata;
    logic [7:0]                         scb_ci_addr;

    // SPECT (M) -> CPB (S)
    logic                               spect_coi_gnt;
    logic                               spect_coi_req;
    logic                               spect_coi_write;
    logic [31:0]                        spect_coi_rdata;
    logic [31:0]                        spect_coi_wdata;
    logic [7:0]                         spect_coi_addr;

    // CPB (M) -> MACANDD (S)
    logic [31:0]                        macandd_coi_data_in;
    logic [31:0]                        macandd_coi_data_out;
    logic [C_CPB_COI_ADDR_WIDTH-1:0]    macandd_coi_data_address;
    logic                               macandd_coi_data_write;
    logic                               macandd_coi_data_req;
    logic                               macandd_coi_data_gnt;

    // Common COI array (merged on CPB input)
    logic                               coi_req     [3];
    logic                               coi_gnt     [3];
    logic                               coi_write   [3];
    logic [C_CPB_COI_ADDR_WIDTH-1:0]    coi_address [3];
    logic [31:0]                        coi_wdata   [3];
    logic [31:0]                        coi_rdata   [3];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DMI buses
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // From KDB
    logic                               kdb_dmi_req     [C_NUM_DMI_MASTERS];
    logic                               kdb_dmi_gnt     [C_NUM_DMI_MASTERS];
    logic [31:0]                        kdb_dmi_wdata   [C_NUM_DMI_MASTERS];
    logic [31:0]                        kdb_dmi_rdata   [C_NUM_DMI_MASTERS];
    logic [C_DMI_ADDR_WIDTH-1:0]        kdb_dmi_address [C_NUM_DMI_MASTERS];
    logic [3:0]                         kdb_dmi_opcode  [C_NUM_DMI_MASTERS];
    logic                               kdb_dmi_error   [C_NUM_DMI_MASTERS];

    // From Security Center
    logic                               scntr_dmi_req;
    logic                               scntr_dmi_gnt;
    logic [31:0]                        scntr_dmi_wdata;
    logic [31:0]                        scntr_dmi_rdata;
    logic [12:0]                        scntr_dmi_address;
    logic [3:0]                         scntr_dmi_opcode;
    logic                               scntr_dmi_error;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MBIST buses
    ///////////////////////////////////////////////////////////////////////////////////////////////

`ifdef TS_MBIST
    // Common MBIST Bus
    logic [C_MBIST_NUM_CHANNELS-1:0]        mbist_cs;
    logic [C_MBIST_NUM_CHANNELS-1:0]        mbist_clk;
    logic [C_MBIST_NUM_CHANNELS-1:0]        mbist_en;
    logic                                   mbist_write;
    logic [C_MBIST_MEM_WIDTH_MAX-1:0]       mbist_wdata;
    logic [C_MBIST_BUS_ADDR_WIDTH-1:0]      mbist_addr;
    logic [C_MBIST_MEM_WIDTH_SUM-1:0]       mbist_rdata;

    // Outputs from tested memories
    logic [C_MBIST_SS_RDATA_WIDTH-1:0]      ss_mbist_rdata;
    logic [C_MBIST_CPUSS_RDATA_WIDTH-1:0]   cpuss_mbist_rdata;
    logic [C_MBIST_SPECT_RDATA_WIDTH-1:0]   spect_mbist_rdata;
    logic [C_MBIST_CPB_RDATA_WIDTH-1:0]     cpb_mbist_rdata[C_CPB_NUM_COIS];

    // Memory Clear Trigger
    logic                                   scntr_mem_clr_req;
    logic [C_MBIST_NUM_CHANNELS-1 : 0]      scntr_mem_clr_chnls;
    logic                                   scntr_mem_clr_gnt;
`endif




    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Component instances
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interconnection
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // GPIO Matrix
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tassic_gpio_matrix #(
        .G_TPDI_WIDTH               (C_TPDI_WIDTH)
    ) tassic_gpio_matrix_inst (
        .rst                        (sys_rst),
        .iddq_mode                  (iddq_mode),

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
        .pad_cfg_gpo_ds             (pad_cfg_gpo_ds),
        .pad_cfg_tpdi_smt           (pad_cfg_tpdi_smt),
        .pad_cfg_iddq               (pad_cfg_iddq),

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

        .fss_spi_clk                (fss_spi_ungated_clk),
        .fss_spi_cs                 (fss_spi_ungated_cs),
        .fss_spi_sdi                (fss_spi_ungated_sdi),

        .fss_spi_sdo                (fss_spi_ungated_sdo),
        .fss_spi_sdo_flag           (fss_spi_ungated_sdo_flag),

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

        // Locking of GPO observation
        .gpo_0_en                   (gpo_0_en),
        .gpo_1_en                   (gpo_1_en),
        .gpo_2_en                   (gpo_2_en),
        .gpo_3_en                   (gpo_3_en),

        // Scan chain IOs are brought out to avoid lint warnings.
        // PD & DFT insertion will bind to IOs of GPIO matrix,
        // disconnect driven 0s and drive them!
        .scan_en                    (),
        .scan_rst                   (scan_rst),
        .scan_clk_slow              (scan_clk_slow),
        .scan_spc                   (),
        .scan_edt                   (),
        .scan_clk_fast              (),

        .scan_in_0                  (),
        .scan_out_0                 (1'b0),
        .scan_in_1                  (),
        .scan_out_1                 (1'b0),
        .scan_in_2                  (),
        .scan_out_2                 (1'b0),
        .scan_in_3                  (),
        .scan_out_3                 (1'b0),
        .scan_in_4                  (),
        .scan_out_4                 (1'b0),
        .scan_in_5                  (),
        .scan_out_5                 (1'b0),

        // Control signal for GPO observation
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
        .rng_clk_ref_out_1          (bd_rng_clk_ref_out_1),
        .rng_clk_ref_out_2          (bd_rng_clk_ref_out_2),

        // GPO1
        .por_n_vdd_1v2_0            (por_n_vdd_1v2_0),
        .cpuss_alert_minor          (cpuss_alert_minor),
        .cpuss_alert_major_internal (cpuss_alert_major_internal),
        .cpuss_alert_major_bus      (cpuss_alert_major_bus),
        .macandd_bit_flip           (macandd_bit_flip),
        .ptrng0_alarm_red           (ptrng0_alarm_red),
        .ptrng0_alarm               (ptrng0_alarm),
        .ptrng1_alarm_red           (ptrng1_alarm_red),
        .ptrng1_alarm               (ptrng1_alarm),
        .sc_alarm_fm                (sc_alarm_fm),
        .ld_alm                     (ld_alm),
        .empd_alarm                 (empd_alarm),
        .cpuss_double_fault_seen    (cpuss_double_fault_seen),
        .shield_alarm               (shield_alarm),
        .shield_alarm_red           (shield_alarm_red),

        .scb_bit_flip_err           (scb_bit_flip_err),
        .cpb_bit_flip_err           (cpb_bit_flip_err),
        .spect_bit_flip_err         (spect_bit_flip_err),
        .fss_bit_flip_err           (fss_bit_flip_err),
        .edb_bit_flip_err           (edb_bit_flip_err),
        .kdb_bit_flip_err           (kdb_bit_flip_err),
        .otp_bit_flip_err           (otp_bit_flip_err),
        .socctrl_bit_flip_err       (socctrl_bit_flip_err),

        // GPO2
        .macandd_rbus_req           (macandd_rbus_req),
        .macandd_kbus_req           (macandd_kbus_req),
        .macandd_flash_req          (macandd_flash_req),
        .macandd_cpb_req            (macandd_coi_data_req),
        .mon_vcc_low_flag           (mon_vcc_low_flag),
        .mon_vcc_high_flag_not      (mon_vcc_high_flag_not),
        .gd_vcc_flag_neg            (gd_vcc_flag_neg),
        .gd_vcc_flag_pos_not        (gd_vcc_flag_pos_not),
        .ts_flag_high               (ts_flag_high),
        .ts_flag_low_not            (ts_flag_low_not),
        .rng_arbiter_out_1          (bd_rng_arbiter_out_1),
        .rng_arbiter_out_2          (bd_rng_arbiter_out_2),
        .puf_req                    (puf_req),
        .ptrng_req                  (bd_ptrng_req),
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

        // GPO3
        .macandd_rbus_gnt           (macandd_rbus_gnt),
        .macandd_kbus_gnt           (macandd_kbus_gnt),
        .macandd_flash_gnt          (macandd_flash_gnt),
        .macandd_cpb_gnt            (macandd_coi_data_gnt),
        .mon_vcc_low_flag_not       (mon_vcc_low_flag_not),
        .mon_vcc_high_flag          (mon_vcc_high_flag),
        .gd_vcc_flag_neg_not        (gd_vcc_flag_neg_not),
        .gd_vcc_flag_pos            (gd_vcc_flag_pos),
        .ts_flag_high_not           (ts_flag_high_not),
        .ts_flag_low                (ts_flag_low),
        .ptrng0_arb_output          (ptrng0_arb_output),
        .ptrng1_arb_output          (ptrng1_arb_output),
        .puf_gnt                    (puf_gnt),
        .ptrng_gnt                  (bd_ptrng_gnt),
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

        // GPO4
        .ptrng0_dns_output          (ptrng0_dns_output),
        .ptrng1_dns_output          (ptrng1_dns_output),
        .puf_data                   (puf_data),
        .cpuss_int                  (cpuss_int),
        .bd_pm_dig_out              (bd_pm_dig_out),
        .alarm_status               (alarm_status),

        // Reserved for future use
        .test_flash_rfu             (1'b0),

        // External clock input
        .sel_ext_clk                (sel_ext_clk),
        .ext_clk                    (ext_clk)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Crossbar
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tassic_core_crossbar tassic_core_crossbar_inst (

        // Slave interfaces (Connects to Master)
        .ahb_hsel                   (ahb_hsel),
        .ahb_haddr                  (ahb_haddr),
        .ahb_hwrite                 (ahb_hwrite),
        .ahb_hsize                  (ahb_hsize),
        .ahb_htrans                 (ahb_htrans),
        .ahb_hwdata                 (ahb_hwdata),
        .ahb_hrdata                 (ahb_hrdata),
        .ahb_hready                 (ahb_hready),

        // Master interfaces (Connects to Slave)
        .socctrl_ahb_hsel           (socctrl_ahb_hsel),
        .socctrl_ahb_haddr          (socctrl_ahb_haddr),
        .socctrl_ahb_hwrite         (socctrl_ahb_hwrite),
        .socctrl_ahb_hsize          (socctrl_ahb_hsize),
        .socctrl_ahb_htrans         (socctrl_ahb_htrans),
        .socctrl_ahb_hwdata         (socctrl_ahb_hwdata),
        .socctrl_ahb_hrdata         (socctrl_ahb_hrdata),
        .socctrl_ahb_hready_in      (socctrl_ahb_hready),
        .socctrl_ahb_hready         (socctrl_ahb_hready_out),

        .seccntr_ahb_hsel           (seccntr_ahb_hsel),
        .seccntr_ahb_haddr          (seccntr_ahb_haddr),
        .seccntr_ahb_hwrite         (seccntr_ahb_hwrite),
        .seccntr_ahb_hsize          (seccntr_ahb_hsize),
        .seccntr_ahb_htrans         (seccntr_ahb_htrans),
        .seccntr_ahb_hwdata         (seccntr_ahb_hwdata),
        .seccntr_ahb_hrdata         (seccntr_ahb_hrdata),
        .seccntr_ahb_hready_in      (seccntr_ahb_hready),
        .seccntr_ahb_hready         (seccntr_ahb_hready_out),

        .ss_ahb_hsel                (ss_ahb_hsel),
        .ss_ahb_haddr               (ss_ahb_haddr),
        .ss_ahb_hwrite              (ss_ahb_hwrite),
        .ss_ahb_hsize               (ss_ahb_hsize),
        .ss_ahb_htrans              (ss_ahb_htrans),
        .ss_ahb_hwdata              (ss_ahb_hwdata),
        .ss_ahb_hrdata              (ss_ahb_hrdata),
        .ss_ahb_hready_in           (ss_ahb_hready),
        .ss_ahb_hready              (ss_ahb_hready_out),

        .scb_ahb_hsel               (scb_ahb_hsel),
        .scb_ahb_haddr              (scb_ahb_haddr),
        .scb_ahb_hwrite             (scb_ahb_hwrite),
        .scb_ahb_hsize              (scb_ahb_hsize),
        .scb_ahb_htrans             (scb_ahb_htrans),
        .scb_ahb_hwdata             (scb_ahb_hwdata),
        .scb_ahb_hrdata             (scb_ahb_hrdata),
        .scb_ahb_hready_in          (scb_ahb_hready_in),
        .scb_ahb_hready             (scb_ahb_hready),

        .cpb_ahb_hsel               (cpb_ahb_hsel),
        .cpb_ahb_haddr              (cpb_ahb_haddr),
        .cpb_ahb_hwrite             (cpb_ahb_hwrite),
        .cpb_ahb_hsize              (cpb_ahb_hsize),
        .cpb_ahb_htrans             (cpb_ahb_htrans),
        .cpb_ahb_hwdata             (cpb_ahb_hwdata),
        .cpb_ahb_hrdata             (cpb_ahb_hrdata),
        .cpb_ahb_hready_in          (cpb_ahb_hready),
        .cpb_ahb_hready             (cpb_ahb_hready_out),

        .macandd_ahb_hsel           (macandd_ahb_hsel),
        .macandd_ahb_haddr          (macandd_ahb_haddr),
        .macandd_ahb_hwrite         (macandd_ahb_hwrite),
        .macandd_ahb_hsize          (macandd_ahb_hsize),
        .macandd_ahb_htrans         (macandd_ahb_htrans),
        .macandd_ahb_hwdata         (macandd_ahb_hwdata),
        .macandd_ahb_hrdata         (macandd_ahb_hrdata),
        .macandd_ahb_hready_in      (macandd_ahb_hready),
        .macandd_ahb_hready         (macandd_ahb_hready_out),

        .spect_ahb_hsel             (spect_ahb_hsel),
        .spect_ahb_haddr            (spect_ahb_haddr),
        .spect_ahb_hwrite           (spect_ahb_hwrite),
        .spect_ahb_hsize            (spect_ahb_hsize),
        .spect_ahb_htrans           (spect_ahb_htrans),
        .spect_ahb_hwdata           (spect_ahb_hwdata),
        .spect_ahb_hrdata           (spect_ahb_hrdata),
        .spect_ahb_hready_in        (spect_ahb_hready),
        .spect_ahb_hready           (spect_ahb_hready_out),

        .fss_ahb_hsel               (fss_ahb_hsel),
        .fss_ahb_haddr              (fss_ahb_haddr),
        .fss_ahb_hwrite             (fss_ahb_hwrite),
        .fss_ahb_hsize              (fss_ahb_hsize),
        .fss_ahb_htrans             (fss_ahb_htrans),
        .fss_ahb_hwdata             (fss_ahb_hwdata),
        .fss_ahb_hrdata             (fss_ahb_hrdata),
        .fss_ahb_hready_in          (fss_ahb_hready_in),
        .fss_ahb_hready             (fss_ahb_hready),

        .otp_ahb_hsel               (otp_ahb_hsel),
        .otp_ahb_haddr              (otp_ahb_haddr),
        .otp_ahb_hwrite             (otp_ahb_hwrite),
        .otp_ahb_hsize              (otp_ahb_hsize),
        .otp_ahb_htrans             (otp_ahb_htrans),
        .otp_ahb_hwdata             (otp_ahb_hwdata),
        .otp_ahb_hrdata             (otp_ahb_hrdata),
        .otp_ahb_hready_in          (otp_ahb_hready_in),
        .otp_ahb_hready             (otp_ahb_hready),

        .edb_ahb_hsel               (edb_ahb_hsel),
        .edb_ahb_haddr              (edb_ahb_haddr),
        .edb_ahb_hwrite             (edb_ahb_hwrite),
        .edb_ahb_hsize              (edb_ahb_hsize),
        .edb_ahb_htrans             (edb_ahb_htrans),
        .edb_ahb_hwdata             (edb_ahb_hwdata),
        .edb_ahb_hrdata             (edb_ahb_hrdata),
        .edb_ahb_hready_in          (edb_ahb_hready),
        .edb_ahb_hready             (edb_ahb_hready_out),

        .kdb_ahb_hsel               (kdb_ahb_hsel),
        .kdb_ahb_haddr              (kdb_ahb_haddr),
        .kdb_ahb_hwrite             (kdb_ahb_hwrite),
        .kdb_ahb_hsize              (kdb_ahb_hsize),
        .kdb_ahb_htrans             (kdb_ahb_htrans),
        .kdb_ahb_hwdata             (kdb_ahb_hwdata),
        .kdb_ahb_hrdata             (kdb_ahb_hrdata),
        .kdb_ahb_hready_in          (kdb_ahb_hready),
        .kdb_ahb_hready             (kdb_ahb_hready_out),

        .bd_ahb_hsel                (bd_ahb_hsel),
        .bd_ahb_haddr               (bd_ahb_haddr),
        .bd_ahb_hwrite              (bd_ahb_hwrite),
        .bd_ahb_hsize               (bd_ahb_hsize),
        .bd_ahb_htrans              (bd_ahb_htrans),
        .bd_ahb_hwdata              (bd_ahb_hwdata),
        .bd_ahb_hrdata              (bd_ahb_hrdata),
        .bd_ahb_hready_in           (),
        .bd_ahb_hready              (bd_ahb_hready_out),

        .mbist_ahb_hsel             (mbist_ahb_hsel),
        .mbist_ahb_haddr            (mbist_ahb_haddr),
        .mbist_ahb_hwrite           (mbist_ahb_hwrite),
        .mbist_ahb_hsize            (mbist_ahb_hsize),
        .mbist_ahb_htrans           (),
        .mbist_ahb_hwdata           (mbist_ahb_hwdata),
        .mbist_ahb_hrdata           (mbist_ahb_hrdata),
        .mbist_ahb_hready_in        (mbist_ahb_hready_in),
        .mbist_ahb_hready           (mbist_ahb_hready),

        .clk                        (clk_sys_bus),
        .rst                        (sys_rst)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB top APB Bridge
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tassic_core_ahb_to_apb_bridge tassic_core_ahb_to_apb_bridge_inst (

        // Slave interface (Connects to AHB Master)
        .hsel                       (bd_ahb_hsel),
        .haddr                      (bd_ahb_haddr),
        .htrans                     (bd_ahb_htrans),
        .hwdata                     (bd_ahb_hwdata),
        .hwrite                     (bd_ahb_hwrite),
        .hrdata                     (bd_ahb_hrdata),

        .hready                     (bd_ahb_hready_out),
        .hresp                      (),                     // HRESP unused -> OK!

        // Master APB interfaces
        .sc_paddr                   (sc_paddr_full),
        .sc_penable                 (sc_penable),
        .sc_pwrite                  (sc_pwrite),
        .sc_pwdata                  (sc_pwdata),
        .sc_psel                    (sc_psel),
        .sc_pready                  (sc_pready),
        .sc_prdata                  (sc_prdata),

        .puf_paddr                  (puf_paddr_full),
        .puf_penable                (puf_penable),
        .puf_pwrite                 (puf_pwrite),
        .puf_pwdata                 (puf_pwdata),
        .puf_psel                   (puf_psel),
        .puf_pready                 (puf_pready),
        .puf_prdata                 (puf_prdata),

        .ptrng0_paddr               (ptrng0_paddr_full),
        .ptrng0_penable             (ptrng0_penable),
        .ptrng0_pwrite              (ptrng0_pwrite),
        .ptrng0_pwdata              (ptrng0_pwdata),
        .ptrng0_psel                (ptrng0_psel),
        .ptrng0_pready              (ptrng0_pready),
        .ptrng0_prdata              (ptrng0_prdata),

        .ptrng1_paddr               (ptrng1_paddr_full),
        .ptrng1_penable             (ptrng1_penable),
        .ptrng1_pwrite              (ptrng1_pwrite),
        .ptrng1_pwdata              (ptrng1_pwdata),
        .ptrng1_psel                (ptrng1_psel),
        .ptrng1_pready              (ptrng1_pready),
        .ptrng1_prdata              (ptrng1_prdata),

        .shield_paddr               (shield_paddr_full),
        .shield_penable             (shield_penable),
        .shield_pwrite              (shield_pwrite),
        .shield_pwdata              (shield_pwdata),
        .shield_psel                (shield_psel),
        .shield_pready              (shield_pready),
        .shield_prdata              (shield_prdata),

        .shield_2_paddr             (shield_2_paddr_full),
        .shield_2_penable           (shield_2_penable),
        .shield_2_pwrite            (shield_2_pwrite),
        .shield_2_pwdata            (shield_2_pwdata),
        .shield_2_psel              (shield_2_psel),
        .shield_2_pready            (shield_2_pready),
        .shield_2_prdata            (shield_2_prdata),

        .hclk                       (clk_sys_bus),
        .hreset_n                   (sys_rst_n)
    );

    // Bedrock IP cores do NOT route lowest two bits!
    assign sc_paddr         = sc_paddr_full         [3:2];
    assign puf_paddr        = puf_paddr_full        [6:2];
    assign ptrng0_paddr     = ptrng0_paddr_full     [5:2];
    assign ptrng1_paddr     = ptrng1_paddr_full     [5:2];
    assign shield_paddr     = shield_paddr_full     [3:2];
    assign shield_2_paddr   = shield_2_paddr_full   [3:2];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // IO Communication peripherals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // TPDI / LSU Bridge
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tpdi_top #(
        .G_TPDI_BUS_WIDTH       (C_TPDI_BUS_WIDTH),
        .G_TPDI_ADDR_WIDTH      (C_TPDI_ADDR_WIDTH),
        .G_TPDI_WIDTH           (C_TPDI_WIDTH),
        .G_TPDI_BYTE_CNT        (C_TPDI_BYTE_CNT)
    ) tpdi_top_inst (

        // Clocks and resets
        .clk_sys                (clk_sys_tpdi),
        .rst                    (sys_rst_tpdi),

        // TPDI Interface
        .tpdi_clk               (tpdi_clk),
        .tpdi_csn               (tpdi_csn),
        .tpdi_din               (tpdi_din),
        .tpdi_dout              (tpdi_dout),
        .tpdi_doen              (tpdi_doen),
        .tpdi_rdy               (tpdi_rdy),

        // LSU Interface
        .tpdi_lsu_req           (tpdi_lsu_req),
        .tpdi_lsu_addr          (tpdi_lsu_addr),
        .tpdi_lsu_we            (tpdi_lsu_we),
        .tpdi_lsu_wdata         (tpdi_lsu_wdata),
        .tpdi_lsu_be            (tpdi_lsu_be),
        .tpdi_lsu_gnt           (tpdi_lsu_gnt),
        .tpdi_lsu_rvalid        (tpdi_lsu_rvalid),
        .tpdi_lsu_rdata         (tpdi_lsu_rdata),

        // SCAN related signals
        .scan_mode              (scan_mode)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Serial subsystem
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_top #(
        // Valid only for FPGA, for UMC55 Queues are hard macros!
        .G_REQ_QUEUE_DEPTH  (C_REQ_QUEUE_DEPTH),
        .G_RSP_QUEUE_DEPTH  (C_RSP_QUEUE_DEPTH)
    ) ss_top_inst (
        // SPI Interface
        .csn                (ss_csn),
        .csn_delayed        (ss_csn_delayed),
        .sck                (ss_sck),
        .sdi                (ss_sdi),
        .sdo                (ss_sdo),
        .sdo_oe             (ss_sdo_oe),

        // Reset and clocking
        .clk_sys            (clk_sys_ss),
        .rst                (sys_rst_ss),

        // AHB interface
        .ahb_hsel           (ss_ahb_hsel),
        .ahb_hwrite         (ss_ahb_hwrite),
        .ahb_haddr          (ss_ahb_haddr),
        .ahb_hsize          (ss_ahb_hsize),
        .ahb_hwdata         (ss_ahb_hwdata),
        .ahb_htrans         (ss_ahb_htrans),
        .ahb_hready         (ss_ahb_hready),

        .ahb_hready_out     (ss_ahb_hready_out),
        .ahb_hrdata         (ss_ahb_hrdata),

        // Interrupt outputs
        .int_reqq_nety      (int_reqq_nety),
        .int_reqq_wmlvl     (int_reqq_wmlvl),
        .int_rspq_full      (int_rspq_full),
        .int_rspq_wmlvl     (int_rspq_wmlvl),

        // New request derived from SCK clock
        .sck_reqq_nreq      (sck_reqq_nreq),

        // Revision input
        .rev_code           (ss_rev_code),

        // Manufacturing testability
        .scan_mode          (scan_mode)

`ifdef TS_MBIST
        ,
        // On SS, single bit mbist_* signals are packed array 1:0, lowest channel is the last
        // in the concatenation!
        .ss_mbist_en        ({mbist_en [C_MBIST_I_SS_RSPQ], mbist_en [C_MBIST_I_SS_REQQ]}),
        .ss_mbist_clk       ({mbist_clk[C_MBIST_I_SS_RSPQ], mbist_clk[C_MBIST_I_SS_REQQ]}),
        .ss_mbist_cs        ({mbist_cs [C_MBIST_I_SS_RSPQ], mbist_cs [C_MBIST_I_SS_REQQ]}),
        .ss_mbist_write     (mbist_write),
        .ss_mbist_addr      (mbist_addr[C_MBIST_SS_ADDR_WIDTH-1:0]),
        .ss_mbist_wdata     (mbist_wdata[C_MBIST_SS_WDATA_WIDTH-1:0]),
        .ss_mbist_rdata     (ss_mbist_rdata)
`endif

    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SS Chip select delayer
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_csn_delay ss_csn_delay_inst (
        // Chip selects
        .ss_csn             (ss_csn),
        .ss_csn_delayed     (ss_csn_delayed),

        // Clock
        .clk_sys            (clk_sys)
    );



    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // System management and Security peripherals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SoC controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    soc_ctrl_top #(
        .G_CPUSS_IRQ_CTRL_REV_CODE  (C_CPUSS_IRQ_CTRL_REV_CODE),
        .G_CPUSS_TIMERS_REV_CODE    (C_CPUSS_TIMERS_REV_CODE),
        .G_SS_REV_CODE              (C_SS_REV_CODE),
        .G_SPECT_REV_CODE           (C_SPECT_REV_CODE),
        .G_MACANDD_REV_CODE         (C_MACANDD_REV_CODE),
        .G_SOCTRL_REV_CODE          (C_SOCTRL_REV_CODE),
        .G_FSS_REV_CODE             (C_FSS_REV_CODE),
        .G_CPB_REV_CODE             (C_CPB_REV_CODE),
        .G_OTP_REV_CODE             (C_OTP_REV_CODE),
        .G_SECCNTR_REV_CODE         (C_SECCNTR_REV_CODE),
        .G_MBIST_REV_CODE           (C_MBIST_REV_CODE),
        .G_SCB_REV_CODE             (C_SCB_REV_CODE),
        .G_EDB_REV_CODE             (C_EDB_REV_CODE),
        .G_KDB_REV_CODE             (C_KDB_REV_CODE)
    ) soc_ctrl_top_inst (
        // AHB
        .ahb_hsel                   (socctrl_ahb_hsel),
        .ahb_hwrite                 (socctrl_ahb_hwrite),
        .ahb_haddr                  (socctrl_ahb_haddr),
        .ahb_hsize                  (socctrl_ahb_hsize),
        .ahb_hwdata                 (socctrl_ahb_hwdata),
        .ahb_htrans                 (socctrl_ahb_htrans),
        .ahb_hready                 (socctrl_ahb_hready),

        .ahb_hready_out             (socctrl_ahb_hready_out),
        .ahb_hrdata                 (socctrl_ahb_hrdata),

        // Bedrock interface
        .por_n_vdd_1v2              (por_n_vdd_1v2_0),

        // Analog oscillator output (undivided)
        .bd_osc_out                 (bd_osc_out),

        // Clock input (muxed with external / scan clock)
        // Goes back to Bedrock for clock stealing!
        .bd_clk_in                  (bd_clk_in),

        // Stealed clock
        .bd_clk_stealed             (bd_clk_stealed),

        .bd_rng_clk_ref_out_1       (bd_rng_clk_ref_out_1),
        .bd_rng_clk_ref_out_2       (bd_rng_clk_ref_out_2),
        .bd_rng_clk_ref_in_1        (bd_rng_clk_ref_in_1),
        .bd_rng_clk_ref_in_2        (bd_rng_clk_ref_in_2),

        // Enabling oscillator
        .sck_reqq_nreq              (sck_reqq_nreq),
        .bd_osc_en                  (bd_osc_en),

        // External clocking control
        .sel_ext_clk                (sel_ext_clk_gated),
        .ext_clk                    (ext_clk),

        // Scan mode
        .scan_clk_slow              (scan_clk_slow),
        .scan_mode                  (scan_mode),
        .flash_test_mode            (flash_test_mode),
        .scan_rst                   (scan_rst),

        // Output clocks for TASSIC system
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

        // Free-running clock, always ON
        .clk_sys                    (clk_sys),

        // Security Center interface
        .periph_rst_by_alarm        (periph_rst_by_alarm),

        // Output reset for rest of the platform
        .rst                        (sys_rst),
        .rst_n                      (sys_rst_n),

        // Per peripheral resets
        .rst_cpuss                  (sys_rst_cpuss),
        .rst_mbist                  (sys_rst_mbist),
        .rst_tpdi                   (sys_rst_tpdi),
        .rst_ss                     (sys_rst_ss),
        .rst_mad                    (sys_rst_mad),
        .rst_spect                  (sys_rst_spect),
        .rst_fss                    (sys_rst_fss),
        .rst_seccntr                (sys_rst_seccntr),
        .rst_otp                    (sys_rst_otp),
        .rst_edb                    (sys_rst_edb),
        .rst_kdb                    (sys_rst_kdb),
        .rst_scb                    (sys_rst_scb),
        .rst_cpb                    (sys_rst_cpb),
        .rst_n_shld                 (sys_rst_n_shld),
        .rst_n_puf                  (sys_rst_n_puf),
        .rst_n_trng_1               (sys_rst_n_trng_1),
        .rst_n_trng_2               (sys_rst_n_trng_2),
        .rst_n_scs                  (sys_rst_n_scs),

        // PAD configuration
        .pad_cfg_spi_pd             (pad_cfg_spi_pd),
        .pad_cfg_spi_ds             (pad_cfg_spi_ds),
        .pad_cfg_spi_smt            (pad_cfg_spi_smt),
        .pad_cfg_spi_sdo_pd         (pad_cfg_spi_sdo_pd),
        .pad_cfg_tpdi_pd            (pad_cfg_tpdi_pd),
        .pad_cfg_tpdi_ds            (pad_cfg_tpdi_ds),
        .pad_cfg_gpo_ds             (pad_cfg_gpo_ds),
        .pad_cfg_tpdi_smt           (pad_cfg_tpdi_smt),
        .pad_cfg_iddq               (pad_cfg_iddq),

        .iddq_mode                  (iddq_mode),

        // CPU Subsystem control
        .cpuss_fetch_enable         (cpuss_fetch_enable_soc_ctrl),
        .cpuss_boot_addr            (cpuss_boot_addr),

        // SPECT control
        .spect_start_addr           (spect_start_addr),

        // GPO muxes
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

        // Power management control
        .bd_debug_mode              (bd_debug_mode),
        .bd_analog_out_sel          (bd_ctrl_pm_analog_out),
        .bd_digital_out_sel         (bd_ctrl_pm_dig_out),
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
        .wake_up                    (wake_up),
        .wake_up_clr                (wake_up_clr),

        // Revision code trimming
        .cpuss_irq_ctrl_rev_code    (cpuss_irq_ctrl_rev_code),
        .cpuss_timers_rev_code      (cpuss_timers_rev_code),
        .ss_rev_code                (ss_rev_code),
        .spect_rev_code             (spect_rev_code),
        .macandd_rev_code           (macandd_rev_code),
        .fss_rev_code               (fss_rev_code),
        .cpb_rev_code               (cpb_rev_code),
        .otp_rev_code               (otp_rev_code),
        .sec_cntr_rev_code          (sec_cntr_rev_code),
        .mbist_rev_code             (mbist_rev_code),
        .scb_rev_code               (scb_rev_code),
        .edb_rev_code               (edb_rev_code),
        .kdb_rev_code               (kdb_rev_code),

        .bit_flip_err               (socctrl_bit_flip_err)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Security Center TOP
    ///////////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_top #(
        .G_LOCK_KEY                 (C_LOCK_KEY)
    ) sec_cntr_top_inst (

        // Clock and reset
        .clk_sys                    (clk_sys_scnt),
        .sys_rst_seccntr            (sys_rst_seccntr),
        .sys_rst                    (sys_rst),

        .periph_rst_by_alarm        (periph_rst_by_alarm),

        // Revision code
        .sec_cntr_rev_code          (sec_cntr_rev_code),

        // AHB
        .ahb_hsel                   (seccntr_ahb_hsel),
        .ahb_haddr                  (seccntr_ahb_haddr),
        .ahb_hwrite                 (seccntr_ahb_hwrite),
        .ahb_hsize                  (seccntr_ahb_hsize),
        .ahb_hwdata                 (seccntr_ahb_hwdata),
        .ahb_htrans                 (seccntr_ahb_htrans),
        .ahb_hready                 (seccntr_ahb_hready),

        .ahb_hready_out             (seccntr_ahb_hready_out),
        .ahb_hrdata                 (seccntr_ahb_hrdata),

        // Life-Cycle EFuse interface
        .efuse0_dout                (efuse0_dout),
        .efuse0_enb                 (efuse0_enb),
        .efuse0_read                (efuse0_read),
        .efuse0_program             (efuse0_program),
        .efuse0_addr                (efuse0_addr),

        .efuse1_dout                (efuse1_dout),
        .efuse1_enb                 (efuse1_enb),
        .efuse1_read                (efuse1_read),
        .efuse1_program             (efuse1_program),
        .efuse1_addr                (efuse1_addr),

        .efuse2_dout                (efuse2_dout),
        .efuse2_enb                 (efuse2_enb),
        .efuse2_read                (efuse2_read),
        .efuse2_program             (efuse2_program),
        .efuse2_addr                (efuse2_addr),

        .dmi_req                    (scntr_dmi_req),
        .dmi_gnt                    (scntr_dmi_gnt),
        .dmi_wdata                  (scntr_dmi_wdata),
        .dmi_rdata                  (scntr_dmi_rdata),
        .dmi_address                (scntr_dmi_address),
        .dmi_opcode                 (scntr_dmi_opcode),
        .dmi_error                  (scntr_dmi_error),

        // MBIST interface
        .mbist_clr_req              (scntr_mem_clr_req),
        .mbist_clr_gnt              (scntr_mem_clr_gnt),
        .mbist_clr_channels         (scntr_mem_clr_chnls),

        // PUF interface
        .puf_rnd                    (puf_rnd),
        .puf_secure_dft             (puf_secure_dft),

        // PTRNG 0 Interface
        .ptrng0_red_enable          (ptrng0_red_enable),
        .ptrng0_arb_output          (ptrng0_arb_output),
        .ptrng0_dns_output          (ptrng0_dns_output),
        .ptrng0_alarm_red           (ptrng0_alarm_red),
        .ptrng0_alarm               (ptrng0_alarm),
        .ptrng0_cfg_lock            (ptrng0_cfg_lock),

        // PTRNG 1 Interface
        .ptrng1_red_enable          (ptrng1_red_enable),
        .ptrng1_arb_output          (ptrng1_arb_output),
        .ptrng1_dns_output          (ptrng1_dns_output),
        .ptrng1_alarm_red           (ptrng1_alarm_red),
        .ptrng1_alarm               (ptrng1_alarm),
        .ptrng1_cfg_lock            (ptrng1_cfg_lock),

        // Secure Clock Source Interface
        .sc_alea                    (sc_alea),
        .sc_alarm_fm                (sc_alarm_fm),

        // Shield Interface
        .shield_cfg_lock            (shield_cfg_lock),
        .shield_red_enable          (shield_red_enable),
        .shield_alarm_red           (shield_alarm_red),
        .shield_alarm               (shield_alarm),

        // Voltage monitor
        .mon_vcc_ena                (mon_vcc_ena),
        .mon_vcc_low_flag           (mon_vcc_low_flag),
        .mon_vcc_low_flag_not       (mon_vcc_low_flag_not),
        .mon_vcc_high_flag          (mon_vcc_high_flag),
        .mon_vcc_high_flag_not      (mon_vcc_high_flag_not),

        // Glitch detector
        .gd_vcc_clear               (gd_vcc_clear),
        .gd_vcc_test                (gd_vcc_test),
        .gd_vcc_flag_neg            (gd_vcc_flag_neg),
        .gd_vcc_flag_neg_not        (gd_vcc_flag_neg_not),
        .gd_vcc_flag_pos            (gd_vcc_flag_pos),
        .gd_vcc_flag_pos_not        (gd_vcc_flag_pos_not),

        // Temperature sensor
        .ts_clear_high              (ts_clear_high),
        .ts_clear_low               (ts_clear_low),
        .ts_ena                     (ts_ena),
        .ts_test                    (ts_test),
        .ts_flag_high               (ts_flag_high),
        .ts_flag_high_not           (ts_flag_high_not),
        .ts_flag_low                (ts_flag_low),
        .ts_flag_low_not            (ts_flag_low_not),

        // Laser detector interface
        .ld_reset_n                 (ld_reset_n),
        .ld_set_n                   (ld_set_n),

        .ld_alm                     (ld_alm),
        .ld_dft                     (ld_dft),

        // EM Pulse Detector interface
        .empd_alarm                 (empd_alarm),

        .empd_bad_init_data         (empd_bad_init_data),
        .empd_init_ena              (empd_init_ena),
        .empd_set_n                 (empd_set_n),

        // CPU Subsystem interface
        .cpuss_alert_minor          (cpuss_alert_minor),
        .cpuss_alert_major_internal (cpuss_alert_major_internal),
        .cpuss_alert_major_bus      (cpuss_alert_major_bus),
        .cpuss_double_fault_seen    (cpuss_double_fault_seen),

        // Bit-flips from TROPIC digital IP-cores
        .macandd_bit_flip           (macandd_bit_flip),
        .scb_bit_flip_err           (scb_bit_flip_err),
        .cpb_bit_flip_err           (cpb_bit_flip_err),
        .spect_bit_flip_err         (spect_bit_flip_err),
        .fss_bit_flip_err           (fss_bit_flip_err),
        .edb_bit_flip_err           (edb_bit_flip_err),
        .kdb_bit_flip_err           (kdb_bit_flip_err),
        .otp_bit_flip_err           (otp_bit_flip_err),
        .socctrl_bit_flip_err       (socctrl_bit_flip_err),

        // Active alarms
        .alarm_status               (alarm_status),

        // Dynamic power randomization
        .bd_rng_arbiter_out_1       (bd_rng_arbiter_out_1),
        .bd_rng_arbiter_out_2       (bd_rng_arbiter_out_2),

        .rubbish_scb                (rubbish_scb),
        .rubbish_cpb                (rubbish_cpb),
        .rubbish_macandd            (rubbish_macandd),
        .rubbish_spect              (rubbish_spect),
        .rubbish_kdb                (rubbish_kdb),
        .rubbish_fss                (rubbish_fss),
        .rubbish_otp                (rubbish_otp),
        .rubbish_mbist              (rubbish_mbist),

        // Interrupt
        .int_scnt_a                 (int_scnt_a),
        .int_scnt_b                 (int_scnt_b),
        .int_scnt_c                 (int_scnt_c),

        // Manufacturing support
        .scan_mode                  (scan_mode),
        .test_mode                  (test_mode),
        .scan_mode_from_pad         (scan_mode_from_pad),
        .flash_test_mode            (flash_test_mode),

        // Scan mode for scan chain inputs/outputs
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

        // Locking of GPO observation
        .gpo_0_en                   (gpo_0_en),
        .gpo_1_en                   (gpo_1_en),
        .gpo_2_en                   (gpo_2_en),
        .gpo_3_en                   (gpo_3_en),

        // Locking of Flash Test mode access
        .fss_spi_ungated_clk        (fss_spi_ungated_clk),
        .fss_spi_ungated_cs         (fss_spi_ungated_cs),
        .fss_spi_ungated_sdi        (fss_spi_ungated_sdi),
        .fss_spi_ungated_sdo        (fss_spi_ungated_sdo),
        .fss_spi_ungated_sdo_flag   (fss_spi_ungated_sdo_flag),

        .fss_spi_clk                (fss_spi_clk),
        .fss_spi_cs                 (fss_spi_cs),
        .fss_spi_sdi                (fss_spi_sdi),
        .fss_spi_sdo                (fss_spi_sdo),
        .fss_spi_sdo_flag           (fss_spi_sdo_flag),

        // Lock bus for access to testability features
        .lock_bus                   (lock_bus),

        // CPU launch infrastructure
        .cpuss_fetch_enable_soc_ctrl(cpuss_fetch_enable_soc_ctrl),
        .cpuss_fetch_enable_gated   (cpuss_fetch_enable_gated),

        // TPDI bus
        .tpdi_lsu_req               (tpdi_lsu_req),
        .tpdi_lsu_addr              (tpdi_lsu_addr),
        .tpdi_lsu_we                (tpdi_lsu_we),
        .tpdi_lsu_wdata             (tpdi_lsu_wdata),
        .tpdi_lsu_be                (tpdi_lsu_be),
        .tpdi_lsu_gnt               (tpdi_lsu_gnt),
        .tpdi_lsu_rvalid            (tpdi_lsu_rvalid),
        .tpdi_lsu_rdata             (tpdi_lsu_rdata),

        .tpdi_lsu_gated_req         (tpdi_lsu_gated_req),
        .tpdi_lsu_gated_addr        (tpdi_lsu_gated_addr),
        .tpdi_lsu_gated_we          (tpdi_lsu_gated_we),
        .tpdi_lsu_gated_wdata       (tpdi_lsu_gated_wdata),
        .tpdi_lsu_gated_be          (tpdi_lsu_gated_be),
        .tpdi_lsu_gated_gnt         (tpdi_lsu_gated_gnt),
        .tpdi_lsu_gated_rvalid      (tpdi_lsu_gated_rvalid),
        .tpdi_lsu_gated_rdata       (tpdi_lsu_gated_rdata),

        .sel_ext_clk                (sel_ext_clk),
        .sel_ext_clk_gated          (sel_ext_clk_gated)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // CPU Subsystem
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_top #(
        .G_ROM_CODE_PATH            (G_CPUSS_ROM_CODE_PATH)
    ) cpuss_top_inst (
        // Clock and Reset
        .rst                        (sys_rst_cpuss),
        .clk_sys_cpu                (clk_sys_cpu),
        .clk_sys_bus                (clk_sys_bus),
        .clk_sys_memories           (clk_sys_mem),
        .clk_sys_peripherals        (clk_sys_per),
        .clk_sys                    (clk_sys),

        // TPDI - Test parallel data interface
        .cpuss_tpdi_req             (tpdi_lsu_gated_req),
        .cpuss_tpdi_gnt             (tpdi_lsu_gated_gnt),
        .cpuss_tpdi_rvalid          (tpdi_lsu_gated_rvalid),
        .cpuss_tpdi_we              (tpdi_lsu_gated_we),
        .cpuss_tpdi_be              (tpdi_lsu_gated_be),
        .cpuss_tpdi_addr            (tpdi_lsu_gated_addr),
        .cpuss_tpdi_wdata           (tpdi_lsu_gated_wdata),
        .cpuss_tpdi_rdata           (tpdi_lsu_gated_rdata),

        // AHB Master port to the rest of the system
        .ahb_hsel                   (ahb_hsel),
        .ahb_hwrite                 (ahb_hwrite),
        .ahb_hsize                  (ahb_hsize),
        .ahb_htrans                 (ahb_htrans),
        .ahb_haddr                  (ahb_haddr),
        .ahb_hwdata                 (ahb_hwdata),
        .ahb_hrdata                 (ahb_hrdata),
        .ahb_hready                 (ahb_hready),

        // Interrupts
        .cpuss_int                  (cpuss_int),

        // CPU control
        .cpuss_fetch_enable         (cpuss_fetch_enable_gated),
        .cpuss_boot_addr            (cpuss_boot_addr),
        .cpuss_alert_minor          (cpuss_alert_minor),

        // CPU alarms
        .cpuss_alert_major_internal (cpuss_alert_major_internal),
        .cpuss_alert_major_bus      (cpuss_alert_major_bus),
        .cpuss_double_fault_seen    (cpuss_double_fault_seen),

        // Revision code trimming
        .cpuss_irq_ctrl_rev_code    (cpuss_irq_ctrl_rev_code),
        .cpuss_timers_rev_code      ({cpuss_timers_rev_code, cpuss_timers_rev_code}),

`ifdef TS_MBIST
        // MBIST Interface
        // On CPUSS, single bit mbist_* signals are packed array 2:0, lowest channel is the last
        // in the concatenation!
        .cpuss_mbist_en             ({mbist_en  [C_MBIST_I_CPUSS_IROM],
                                      mbist_en  [C_MBIST_I_CPUSS_IRAM],
                                      mbist_en  [C_MBIST_I_CPUSS_DRAM]}),
        .cpuss_mbist_clk            ({mbist_clk [C_MBIST_I_CPUSS_IROM],
                                      mbist_clk [C_MBIST_I_CPUSS_IRAM],
                                      mbist_clk [C_MBIST_I_CPUSS_DRAM]}),
        .cpuss_mbist_cs             ({mbist_cs  [C_MBIST_I_CPUSS_IROM],
                                      mbist_cs  [C_MBIST_I_CPUSS_IRAM],
                                      mbist_cs  [C_MBIST_I_CPUSS_DRAM]}),
        .cpuss_mbist_write          (mbist_write),
        .cpuss_mbist_addr           (mbist_addr[C_MBIST_CPUSS_ADDR_WIDTH-1:0]),
        .cpuss_mbist_wdata          (mbist_wdata[C_MBIST_CPUSS_WDATA_WIDTH-1:0]),
        .cpuss_mbist_rdata          (cpuss_mbist_rdata),
`endif

        // DFT / Testability control
        .cpuss_scan_mode            (scan_mode)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MBIST
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mbist_top #(
        .G_NUM_CHANNELS         (C_MBIST_NUM_CHANNELS),
        .G_MEM_WIDTHS           (C_MBIST_MEM_WIDTHS),
        .G_MEM_DEPTHS           (C_MBIST_MEM_DEPTHS),
        .G_MEM_WIDTH_MAX        (C_MBIST_MEM_WIDTH_MAX),
        .G_MEM_DEPTH_MAX        (C_MBIST_MEM_DEPTH_MAX),
        .G_MEM_WIDTH_SUM        (C_MBIST_MEM_WIDTH_SUM)
    ) mbist_top_inst (
        .clk_sys                (clk_sys_mbist),
        .rst                    (sys_rst_mbist),

        // MBIST Signals
        .mbist_cs               (mbist_cs),
        .mbist_clk              (mbist_clk),
        .mbist_write            (mbist_write),
        .mbist_wdata            (mbist_wdata),
        .mbist_addr             (mbist_addr),
        .mbist_rdata            (mbist_rdata),

        // AHB Bus
        .ahb_hsel               (mbist_ahb_hsel),
        .ahb_hwrite             (mbist_ahb_hwrite),
        .ahb_haddr              (mbist_ahb_haddr),
        .ahb_hwdata             (mbist_ahb_hwdata),
        .ahb_hsize              (mbist_ahb_hsize),
        .ahb_hready_in          (mbist_ahb_hready_in),
        .ahb_hready             (mbist_ahb_hready),
        .ahb_hrdata             (mbist_ahb_hrdata),

        // Direct HW trigger port
        .mem_clr_req            (scntr_mem_clr_req),
        .mem_clr_gnt            (scntr_mem_clr_gnt),
        .mem_clr_chnls          (scntr_mem_clr_chnls),

        // Rubbish
        .rubbish                (rubbish_mbist),

        // Others
        .mbist_rev_code         (mbist_rev_code),
        .mbist_en               (mbist_en),
        .mbist_scan_mode        (scan_mode),
        .int_mbist              (int_mbist)
    );

    // Read data for MBIST are concatenation of all the MBIST read data
    assign mbist_rdata = {

        // {Ch14: FSS RAM Buffer}
        fss_mbist_rdata,

        // {Ch13: RES-BUF,  Ch12: CMD-BUF,  Ch11: DESC-MEM}
        cpb_mbist_rdata[2], cpb_mbist_rdata[1], cpb_mbist_rdata[0],

        // {Ch10: RF1,      Ch9: RF0,       Ch8: C-ROM,     Ch7:DRAM-OUT,   Ch6:DRAM-IN,    Ch5: I-MEM}
        spect_mbist_rdata,

        // {Ch4: REQQ,      Ch3: RSPQ}
        ss_mbist_rdata,

        // {Ch2: I-ROM,     Ch1: I-RAM,     Ch0: D-RAM}
        cpuss_mbist_rdata
    };



    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Cryptographic pipeline, Entropy and Keys
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Secure Channel Block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    scb_top scb_top_inst (

        // Reset and clock
        .clk_sys                    (clk_sys_scb),
        .clk_sys_stealed            (clk_sys_scb_stealed),
        .rst                        (sys_rst_scb),

        // AHB interface
        .ahb_hsel                   (scb_ahb_hsel),
        .ahb_hwrite                 (scb_ahb_hwrite),
        .ahb_haddr                  (scb_ahb_haddr),
        .ahb_hsize                  (scb_ahb_hsize),
        .ahb_hwdata                 (scb_ahb_hwdata),
        .ahb_htrans                 (scb_ahb_htrans),
        .ahb_hready                 (scb_ahb_hready_in),
        .ahb_hready_out             (scb_ahb_hready),
        .ahb_hrdata                 (scb_ahb_hrdata),

        // Key Bus (KBUS)
        .kbus_req                   (scb_kbus_req),
        .kbus_gnt                   (scb_kbus_gnt),
        .kbus_wdata                 (scb_kbus_wdata),
        .kbus_rdata                 (scb_kbus_rdata),
        .kbus_opcode                (scb_kbus_opcode),
        .kbus_type                  (scb_kbus_type),
        .kbus_slot                  (scb_kbus_slot),
        .kbus_offset                (scb_kbus_offset),
        .kbus_error                 (scb_kbus_error),

        // Random Number Bus (RBUS)
        .rbus_req                   (scb_rbus_req),
        .rbus_gnt                   (scb_rbus_gnt),
        .rbus_data                  (scb_rbus_rdata),
        .rbus_fresh                 (scb_rbus_fresh),

        // Command Interface (CI)
        .ci_req                     (scb_ci_req),
        .ci_gnt                     (scb_ci_gnt),
        .ci_address                 (scb_ci_addr),
        .ci_wdata                   (scb_ci_wdata),
        .ci_rdata                   (scb_ci_rdata),
        .ci_write                   (scb_ci_write),

        // Interrupts
        .int_scb                    (int_scb),

        // DFT support
        .scan_mode                  (scan_mode),
        .lock_bus                   (lock_bus),

        // Others
        .scb_rev_code               (scb_rev_code),
        .rubbish                    (rubbish_scb),
        .bit_flip_err               (scb_bit_flip_err)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Command Processing Block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpb_top #(
        .G_NUM_COIS                 (C_CPB_NUM_COIS),
        .G_MBOX_CMD_DEPTH           (C_CPB_MBOX_CMD_DEPTH),
        .G_MBOX_RES_DEPTH           (C_CPB_MBOX_RES_DEPTH),
        .G_COI_ADDR_WIDTH           (C_CPB_COI_ADDR_WIDTH),
        .G_NUM_DESCRIPTORS          (C_CPB_NUM_DESCRIPTORS),
        .G_LOCK_KEY                 (C_LOCK_KEY)
    ) cpb_top_inst (

        // Clock and reset
        .clk_sys                    (clk_sys_cpb),
        .clk_sys_stealed            (clk_sys_cpb_stealed),
        .rst                        (sys_rst_cpb),

        // AHB Bus
        .hsel                       (cpb_ahb_hsel),
        .hwrite                     (cpb_ahb_hwrite),
        .haddr                      (cpb_ahb_haddr),
        .hwdata                     (cpb_ahb_hwdata),
        .htrans                     (cpb_ahb_htrans),
        .hrdata                     (cpb_ahb_hrdata),
        .hsize                      (cpb_ahb_hsize),
        .hready_in                  (cpb_ahb_hready),
        .hready                     (cpb_ahb_hready_out),

        // CII
        .cii_req                    (scb_ci_req),
        .cii_gnt                    (scb_ci_gnt),
        .cii_write                  (scb_ci_write),
        .cii_address                (scb_ci_addr[3:0]),
        .cii_wdata                  (scb_ci_wdata),
        .cii_rdata                  (scb_ci_rdata),

        // C_CPB_NUM_COIS x COI
        .coi_req                    (coi_req),
        .coi_gnt                    (coi_gnt),
        .coi_write                  (coi_write),
        .coi_address                (coi_address),
        .coi_wdata                  (coi_wdata),
        .coi_rdata                  (coi_rdata),

        // MBIST
`ifdef TS_MBIST
        // In CPB, single bit mbist_* signals are unpacked array [3]. First
        // channel is first in the list!
        .mbist_en                   ({mbist_en  [C_MBIST_I_CPB_DESC_MEM],
                                      mbist_en  [C_MBIST_I_CPB_MBOX_CMD_BUF],
                                      mbist_en  [C_MBIST_I_CPB_MBOX_RES_BUF]
                                      }),
        .mbist_clk                  ({mbist_clk [C_MBIST_I_CPB_DESC_MEM],
                                      mbist_clk [C_MBIST_I_CPB_MBOX_CMD_BUF],
                                      mbist_clk [C_MBIST_I_CPB_MBOX_RES_BUF]
                                      }),
        .mbist_cs                   ({mbist_cs  [C_MBIST_I_CPB_DESC_MEM],
                                      mbist_cs  [C_MBIST_I_CPB_MBOX_CMD_BUF],
                                      mbist_cs  [C_MBIST_I_CPB_MBOX_RES_BUF]
                                      }),
        .mbist_write                (mbist_write),
        .mbist_addr                 (mbist_addr[C_MBIST_CPB_ADDR_WIDTH-1:0]),
        .mbist_wdata                (mbist_wdata[C_MBIST_CPB_WDATA_WIDTH-1:0]),
        .mbist_rdata                (cpb_mbist_rdata),
`endif

        .int_cpb_pcd                (int_cpb_pcd),
        .int_cpb_cna                (int_cpb_cna),

        .scan_mode                  (scan_mode),
        .cpb_rev_code               (cpb_rev_code),
        .lock_bus                   (lock_bus),
        .random_seed                (rubbish_cpb),
        .bit_flip_err               (cpb_bit_flip_err)

    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Connection of COIs
    // COI 0 : Dummy COI - For imaginary CPU access
    // COI 1 : MAC-and-Destroy
    // COI 2 : SPECT External Memory Interface
    // COIs are unpacked array -> Lowest index is first!
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Master -> Slave
    assign coi_req                  = {1'b0,    macandd_coi_data_req,       spect_coi_req};
    assign coi_write                = {1'b0,    macandd_coi_data_write,     spect_coi_write};
    assign coi_wdata                = {32'b0,   macandd_coi_data_out,       spect_coi_wdata};
    assign coi_address              = {8'b0,    macandd_coi_data_address,   spect_coi_addr};

    // Slave -> Master
    assign spect_coi_gnt            = coi_gnt   [C_COI_INDEX_SPECT];
    assign spect_coi_rdata          = coi_rdata [C_COI_INDEX_SPECT];
    assign macandd_coi_data_gnt     = coi_gnt   [C_COI_INDEX_MACANDD];
    assign macandd_coi_data_in      = coi_rdata [C_COI_INDEX_MACANDD];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MAC and Destroy
    ///////////////////////////////////////////////////////////////////////////////////////////////
    macandd_top macandd_top_inst (
        // Reset and clocking
        .clk_sys                    (clk_sys_mad),
        .clk_sys_stealed            (clk_sys_mad_stealed),
        .rst                        (sys_rst_mad),

        // AHB interface
        .ahb_hsel                   (macandd_ahb_hsel),
        .ahb_hwrite                 (macandd_ahb_hwrite),
        .ahb_haddr                  (macandd_ahb_haddr),
        .ahb_hsize                  (macandd_ahb_hsize),
        .ahb_hwdata                 (macandd_ahb_hwdata),
        .ahb_htrans                 (macandd_ahb_htrans),
        .ahb_hready                 (macandd_ahb_hready),
        .ahb_hready_out             (macandd_ahb_hready_out),
        .ahb_hrdata                 (macandd_ahb_hrdata),

        // Command Processing Block interface (CPB) interface
        .macandd_data_in            (macandd_coi_data_in),
        .macandd_data_out           (macandd_coi_data_out),
        .macandd_data_address       (macandd_coi_data_address),
        .macandd_data_write         (macandd_coi_data_write),
        .macandd_data_req           (macandd_coi_data_req),
        .macandd_data_gnt           (macandd_coi_data_gnt),

        // MACANND Compute Request was removed after MPW1
        .macandd_compute_req        (1'b0),
        .macandd_compute_req_id     (4'h0),
        .macandd_compute_gnt        (),

        // Key Handling Unit (KHU) inteface
        .macandd_key_val            (macandd_kbus_rdata),
        .macandd_key_req            (macandd_kbus_req),
        .macandd_key_gnt            (macandd_kbus_gnt),
        .macandd_key_index          (macandd_kbus_offset),
        .macandd_key_id             (macandd_key_id),

        // Random Number Generator (RNG) inteface
        .macandd_rng_val            (macandd_rbus_rdata),
        .macandd_rng_first          (macandd_rbus_fresh),
        .macandd_rng_req            (macandd_rbus_req),
        .macandd_rng_gnt            (macandd_rbus_gnt),

        // rnd_pwr_reg enable
        .rubbish                    (rubbish_macandd),

        // Configuration / Status interface
        .macandd_rev_code           (macandd_rev_code),
        .macandd_bit_flip           (macandd_bit_flip),

        // Flash Subsystem (FSS) interface
        .macandd_flash_req          (macandd_flash_req),
        .macandd_flash_gnt          (macandd_flash_gnt),
        .macandd_flash_err          (macandd_flash_err),
        .macandd_flash_opcode       (macandd_flash_opcode),
        .macandd_flash_sector       (macandd_flash_sector),
        .macandd_flash_write_data   (macandd_flash_write_data),
        .macandd_flash_address      (macandd_flash_address),
        .macandd_flash_read_data    (macandd_flash_read_data),

        // Interrupt outputs
        .int_macandd_done           (int_macandd_done),
        .int_macandd_flash_read_err (int_macandd_flash_read_err),
        .int_macandd_bit_flip_err   (int_macandd_bit_flip_err),

        .scan_mode                  (scan_mode)
    );

    // Translate F1/F2 key type indication to KBUS Key Type
    assign macandd_kbus_type = (macandd_key_id) ? (C_KTYPE_MACANDD_F2) : (C_KTYPE_MACANDD_F1);

    // We do not diversify KBUS transfers by slot index, we have single key for all MACANDD
    // slots!
    assign macandd_kbus_slot = '0;

    // Mac-And-Destroy Key interface is read-only on KBUS, so we only read
    assign macandd_kbus_wdata = '0;

    // MAC-And-Destroy is only reading keys
    assign macandd_kbus_opcode = C_KBUS_OP_READ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPECT
    ///////////////////////////////////////////////////////////////////////////////////////////////
    spect_top #(
        .G_RAR_DEPTH                (C_SPECT_RAR_DEPTH),
        .G_CONST_ROM_PATH           (G_SPECT_CONST_ROM_CODE_PATH),
        .G_INSTR_PARITY_CHECK_EN    (C_INSTR_PARITY_CHECK_EN),
        .G_EMEM_IN_DEPTH            (C_EMEM_IN_DEPTH),
        .G_EMEM_OUT_DEPTH           (C_EMEM_OUT_DEPTH)
    ) spect_top_inst (
        // Clocking and ansynchrnous reset
        .rst                        (sys_rst_spect),
        .clk_sys                    (clk_sys_spect),
        .clk_sys_stealed            (clk_sys_spect_stealed),

        // AHB bus
        .hsel                       (spect_ahb_hsel),
        .hwrite                     (spect_ahb_hwrite),
        .haddr                      (spect_ahb_haddr),
        .hwdata                     (spect_ahb_hwdata),
        .hrdata                     (spect_ahb_hrdata),
        .hsize                      (spect_ahb_hsize),
        .hready_in                  (spect_ahb_hready),
        .hready                     (spect_ahb_hready_out),

        // Interrupts
        .int_spect_done             (int_spect_done),
        .int_spect_err              (int_spect_err),

        // CPU config
        .spect_start_addr           (spect_start_addr),

        // KBUS interface
        .spect_kbus_gnt             (spect_kbus_gnt),
        .spect_kbus_req             (spect_kbus_req),
        .spect_kbus_error           (spect_kbus_error),
        .spect_kbus_opcode          (spect_kbus_opcode),
        .spect_kbus_slot            (spect_kbus_slot),
        .spect_kbus_type            (spect_kbus_type),
        .spect_kbus_offset          (spect_kbus_offset),
        .spect_kbus_rdata           (spect_kbus_rdata),
        .spect_kbus_wdata           (spect_kbus_wdata),

        // RBUS Interface
        .spect_rbus_gnt             (spect_rbus_gnt),
        .spect_rbus_req             (spect_rbus_req),
        .spect_rbus_fresh           (spect_rbus_fresh),
        .spect_rbus_rdata           (spect_rbus_rdata),

        // External Memory interface
        .spect_emem_gnt             (spect_coi_gnt),
        .spect_emem_req             (spect_coi_req),
        .spect_emem_write           (spect_coi_write),
        .spect_emem_rdata           (spect_coi_rdata),
        .spect_emem_wdata           (spect_coi_wdata),
        .spect_emem_addr            (spect_coi_addr),

        // MBIST Interface
        .spect_mbist_en             ({mbist_en [C_MBIST_I_SPECT_REG_FILE_1],
                                      mbist_en [C_MBIST_I_SPECT_REG_FILE_0],
                                      mbist_en [C_MBIST_I_SPECT_CONST_ROM],
                                      mbist_en [C_MBIST_I_SPECT_DATA_RAM_OUT],
                                      mbist_en [C_MBIST_I_SPECT_DATA_RAM_IN],
                                      mbist_en [C_MBIST_I_SPECT_INSTR_MEM]
                                      }),
        .spect_mbist_clk            ({mbist_clk [C_MBIST_I_SPECT_REG_FILE_1],
                                      mbist_clk [C_MBIST_I_SPECT_REG_FILE_0],
                                      mbist_clk [C_MBIST_I_SPECT_CONST_ROM],
                                      mbist_clk [C_MBIST_I_SPECT_DATA_RAM_OUT],
                                      mbist_clk [C_MBIST_I_SPECT_DATA_RAM_IN],
                                      mbist_clk [C_MBIST_I_SPECT_INSTR_MEM]
                                      }),
        .spect_mbist_cs             ({mbist_cs [C_MBIST_I_SPECT_REG_FILE_1],
                                      mbist_cs [C_MBIST_I_SPECT_REG_FILE_0],
                                      mbist_cs [C_MBIST_I_SPECT_CONST_ROM],
                                      mbist_cs [C_MBIST_I_SPECT_DATA_RAM_OUT],
                                      mbist_cs [C_MBIST_I_SPECT_DATA_RAM_IN],
                                      mbist_cs [C_MBIST_I_SPECT_INSTR_MEM]
                                      }),
        .spect_mbist_write          (mbist_write),
        .spect_mbist_addr           (mbist_addr[C_MBIST_SPECT_ADDR_WIDTH-1:0]),
        .spect_mbist_wdata          (mbist_wdata[C_MBIST_SPECT_WDATA_WIDTH-1:0]),
        .spect_mbist_rdata          (spect_mbist_rdata),

        // Revision code
        .spect_rev_code             (spect_rev_code),

        // Scan mode
        .scan_mode                  (scan_mode),

        // Identification of Bit flip
        .bit_flip_error             (spect_bit_flip_err),
        .rubbish                    (rubbish_spect),

        // This port is for TB to mirror only! It is ok that it is not connected,
        // but it needs to be preserved!
        .spect_inst_done            ()
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Entropy Distribution Block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    edb_top #(
        .G_LOCK_KEY                 (C_LOCK_KEY),
        .G_NUM_RBUS_SLAVES          (C_NUM_RBUS_SLAVES)
    ) edb_top_inst (
        // Clock and Reset
        .clk_sys                    (clk_sys_edb),
        .clk_sys_stealed            (clk_sys_edb_stealed),
        .rst                        (sys_rst_edb),

        // AHB Bus to register map
        .ahb_hsel                   (edb_ahb_hsel),
        .ahb_hwrite                 (edb_ahb_hwrite),
        .ahb_haddr                  (edb_ahb_haddr),
        .ahb_hwdata                 (edb_ahb_hwdata),
        .ahb_hsize                  (edb_ahb_hsize),
        .ahb_htrans                 (edb_ahb_htrans),
        .ahb_hready_in              (edb_ahb_hready),
        .ahb_hready                 (edb_ahb_hready_out),
        .ahb_hrdata                 (edb_ahb_hrdata),

        // RBUS Slave(s)
        .rbus_req                   (edb_rbus_req),
        .rbus_gnt                   (edb_rbus_gnt),
        .rbus_fresh                 (edb_rbus_fresh),
        .rbus_data                  (edb_rbus_data),

        // Entropy source output sampling
        .ptrng_req                  (bd_ptrng_req),
        .ptrng_gnt                  (bd_ptrng_gnt),
        .ptrng_data                 (bd_ptrng_data),

        // Others
        .int_edb                    (int_edb),
        .bit_flip_err               (edb_bit_flip_err),

        .rev_code                   (edb_rev_code),
        .scan_mode                  (scan_mode),
        .lock_bus                   (lock_bus)
    );

    // Connection of RBUS buses
    assign edb_rbus_req     [C_RBUS_SCB]        = scb_rbus_req;
    assign edb_rbus_fresh   [C_RBUS_SCB]        = scb_rbus_fresh;
    assign scb_rbus_gnt                         = edb_rbus_gnt      [C_RBUS_SCB];
    assign scb_rbus_rdata                       = edb_rbus_data     [C_RBUS_SCB];

    assign edb_rbus_req     [C_RBUS_SPECT]      = spect_rbus_req;
    assign edb_rbus_fresh   [C_RBUS_SPECT]      = spect_rbus_fresh;
    assign spect_rbus_gnt                       = edb_rbus_gnt      [C_RBUS_SPECT];
    assign spect_rbus_rdata                     = edb_rbus_data     [C_RBUS_SPECT];

    assign edb_rbus_req     [C_RBUS_MACANDD]    = macandd_rbus_req;
    assign edb_rbus_fresh   [C_RBUS_MACANDD]    = macandd_rbus_fresh;
    assign macandd_rbus_gnt                     = edb_rbus_gnt      [C_RBUS_MACANDD];
    assign macandd_rbus_rdata                   = edb_rbus_data     [C_RBUS_MACANDD];

    assign edb_rbus_req     [C_RBUS_FSS]        = fss_rbus_req;
    assign edb_rbus_fresh   [C_RBUS_FSS]        = fss_rbus_fresh;
    assign fss_rbus_gnt                         = edb_rbus_gnt      [C_RBUS_FSS];
    assign fss_rbus_rdata                       = edb_rbus_data     [C_RBUS_FSS];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Key Distribution Block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    kdb_top #(
        .G_NUM_KBUS_SLAVES          (C_NUM_KBUS_SLAVES),
        .G_NUM_DMI_MASTERS          (C_NUM_DMI_MASTERS),
        .G_NUM_CONFIG_MEM_ENTRIES   (C_NUM_CONFIG_MEM_ENTRIES),
        .G_DMI_ADDR_WIDTH           (C_DMI_ADDR_WIDTH),
        .G_DMI_LOW_ADDRESSES        ({C_FSS_ADDR_LOW, C_OTP_ADDR_LOW}),
        .G_DMI_ADDRESSES_MASK       ({C_DMI_ADDRESSES_MASK_FSS, C_DMI_ADDRESSES_MASK_OTPSS}),
        .G_LOCK_KEY                 (C_LOCK_KEY)
    ) kdb_top_inst (
        // Clock and Reset
        .clk_sys                    (clk_sys_kdb),
        .clk_sys_stealed            (clk_sys_kdb_stealed),
        .rst                        (sys_rst_kdb),

        // AHB Bus to register map
        .ahb_hsel                   (kdb_ahb_hsel),
        .ahb_hwrite                 (kdb_ahb_hwrite),
        .ahb_haddr                  (kdb_ahb_haddr),
        .ahb_hwdata                 (kdb_ahb_hwdata),
        .ahb_hsize                  (kdb_ahb_hsize),
        .ahb_htrans                 (kdb_ahb_htrans),
        .ahb_hready_in              (kdb_ahb_hready),
        .ahb_hready                 (kdb_ahb_hready_out),
        .ahb_hrdata                 (kdb_ahb_hrdata),

        // KBUS Slave(s)
        .kbus_req                   (kdb_kbus_req),
        .kbus_gnt                   (kdb_kbus_gnt),
        .kbus_wdata                 (kdb_kbus_wdata),
        .kbus_rdata                 (kdb_kbus_rdata),
        .kbus_opcode                (kdb_kbus_opcode),
        .kbus_type                  (kdb_kbus_type),
        .kbus_slot                  (kdb_kbus_slot),
        .kbus_offset                (kdb_kbus_offset),
        .kbus_error                 (kdb_kbus_error),

        // DMI Master(s) (0 - FSS, 1 - OTPSS)
        .dmi_req                    (kdb_dmi_req),
        .dmi_gnt                    (kdb_dmi_gnt),
        .dmi_wdata                  (kdb_dmi_wdata),
        .dmi_rdata                  (kdb_dmi_rdata),
        .dmi_address                (kdb_dmi_address),
        .dmi_opcode                 (kdb_dmi_opcode),
        .dmi_error                  (kdb_dmi_error),

        // PUF output sampling
        .puf_req                    (puf_req),
        .puf_gnt                    (puf_gnt),
        .puf_data                   (puf_data),
        .puf_challenge              (puf_challenge),

        // Others
        .int_kdb                    (int_kdb),

        .rev_code                   (kdb_rev_code),
        .scan_mode                  (scan_mode),
        .lock_bus                   (lock_bus),
        .rubbish                    (rubbish_kdb),
        .bit_flip_err               (kdb_bit_flip_err)
    );

    // Connection of KBUS buses to KDB
    assign kdb_kbus_req    [C_KBUS_SCB]     = scb_kbus_req;
    assign kdb_kbus_opcode [C_KBUS_SCB]     = scb_kbus_opcode;
    assign kdb_kbus_slot   [C_KBUS_SCB]     = scb_kbus_slot;
    assign kdb_kbus_type   [C_KBUS_SCB]     = scb_kbus_type;
    assign kdb_kbus_offset [C_KBUS_SCB]     = scb_kbus_offset;
    assign kdb_kbus_wdata  [C_KBUS_SCB]     = scb_kbus_wdata;
    assign scb_kbus_gnt                     = kdb_kbus_gnt   [C_KBUS_SCB];
    assign scb_kbus_error                   = kdb_kbus_error [C_KBUS_SCB];
    assign scb_kbus_rdata                   = kdb_kbus_rdata [C_KBUS_SCB];

    assign kdb_kbus_req    [C_KBUS_SPECT]   = spect_kbus_req;
    assign kdb_kbus_opcode [C_KBUS_SPECT]   = spect_kbus_opcode;
    assign kdb_kbus_slot   [C_KBUS_SPECT]   = spect_kbus_slot;
    assign kdb_kbus_type   [C_KBUS_SPECT]   = spect_kbus_type;
    assign kdb_kbus_offset [C_KBUS_SPECT]   = spect_kbus_offset;
    assign kdb_kbus_wdata  [C_KBUS_SPECT]   = spect_kbus_wdata;
    assign spect_kbus_gnt                   = kdb_kbus_gnt   [C_KBUS_SPECT];
    assign spect_kbus_error                 = kdb_kbus_error [C_KBUS_SPECT];
    assign spect_kbus_rdata                 = kdb_kbus_rdata [C_KBUS_SPECT];

    assign kdb_kbus_req    [C_KBUS_MACANDD] = macandd_kbus_req;
    assign kdb_kbus_opcode [C_KBUS_MACANDD] = macandd_kbus_opcode;
    assign kdb_kbus_slot   [C_KBUS_MACANDD] = macandd_kbus_slot;
    assign kdb_kbus_type   [C_KBUS_MACANDD] = macandd_kbus_type;
    assign kdb_kbus_offset [C_KBUS_MACANDD] = {3'b000, macandd_kbus_offset, 2'b00};
    assign kdb_kbus_wdata  [C_KBUS_MACANDD] = macandd_kbus_wdata;
    assign macandd_kbus_gnt                 = kdb_kbus_gnt   [C_KBUS_MACANDD];
    assign macandd_kbus_error               = kdb_kbus_error [C_KBUS_MACANDD];
    assign macandd_kbus_rdata               = kdb_kbus_rdata [C_KBUS_MACANDD];

    assign kdb_kbus_req    [C_KBUS_FSS]     = fss_kbus_req;
    assign kdb_kbus_opcode [C_KBUS_FSS]     = fss_kbus_opcode;
    assign kdb_kbus_slot   [C_KBUS_FSS]     = fss_kbus_slot;
    assign kdb_kbus_type   [C_KBUS_FSS]     = fss_kbus_type;
    assign kdb_kbus_offset [C_KBUS_FSS]     = fss_kbus_offset;
    assign kdb_kbus_wdata  [C_KBUS_FSS]     = fss_kbus_wdata;
    assign fss_kbus_gnt                     = kdb_kbus_gnt   [C_KBUS_FSS];
    assign fss_kbus_error                   = kdb_kbus_error [C_KBUS_FSS];
    assign fss_kbus_rdata                   = kdb_kbus_rdata [C_KBUS_FSS];


    // Connection of DMI buses:
    //      - MACANDD Flash Interface      ->     FSS DMI 1
    //      - KDB DMI 0                    ->     FSS DMI 0
    //      - KDB DMI 1                    ->     OTP DMI 0
    //      - Security Center DMI          ->     OTP DMI 1
    assign fss_dmi_req                      = {             kdb_dmi_req      [0],     macandd_flash_req};
    assign fss_dmi_wdata                    = {             kdb_dmi_wdata    [0],     macandd_flash_write_data};
    assign fss_dmi_address                  = {{12'h000,    kdb_dmi_address  [0]},    macandd_fss_dmi_addr};
    assign fss_dmi_opcode                   = {             kdb_dmi_opcode   [0],     macandd_flash_opcode};

    assign macandd_fss_dmi_addr             = {macandd_flash_sector, macandd_flash_address, 2'b00} + 20'h70000;
    assign macandd_flash_gnt                = fss_dmi_gnt       [1];
    assign macandd_flash_err                = fss_dmi_error     [1];
    assign macandd_flash_read_data          = fss_dmi_rdata     [1];

    assign kdb_dmi_gnt                      = {             fss_dmi_gnt      [0],     otp_dmi_gnt[0]};
    assign kdb_dmi_rdata                    = {             fss_dmi_rdata    [0],     otp_dmi_rdata[0]};
    assign kdb_dmi_error                    = {             fss_dmi_error    [0],     otp_dmi_error[0]};

    // OTP DMI interfaces
    assign otp_dmi_req                      = {kdb_dmi_req[1],          scntr_dmi_req};
    assign otp_dmi_wdata                    = {kdb_dmi_wdata[1],        scntr_dmi_wdata};
    assign otp_dmi_address                  = {kdb_dmi_address[1],      scntr_dmi_address};
    assign otp_dmi_opcode                   = {kdb_dmi_opcode[1],       scntr_dmi_opcode};

    assign scntr_dmi_gnt                    = otp_dmi_gnt[1];
    assign scntr_dmi_rdata                  = otp_dmi_rdata[1];
    assign scntr_dmi_error                  = otp_dmi_error[1];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt mapping
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb begin
        cpuss_int = '0;

        // Serial subsystem
        cpuss_int[C_INT_SS_REQQ_NETY]               = int_reqq_nety;
        cpuss_int[C_INT_SS_REQQ_WMLVL]              = int_reqq_wmlvl;
        cpuss_int[C_INT_SS_RSPQ_FULL]               = int_rspq_full;
        cpuss_int[C_INT_SS_RSPQ_WMLVL]              = int_rspq_wmlvl;

        // MAC-and-Destroy
        cpuss_int[C_INT_MACANDD_DONE]               = int_macandd_done;
        cpuss_int[C_INT_MACANDD_FLASH_READ_ERR]     = int_macandd_flash_read_err;
        cpuss_int[C_INT_MACANDD_BIT_FLIP_ERR]       = int_macandd_bit_flip_err;

        // Entropy Distribution Block
        cpuss_int[C_INT_EDB]                        = int_edb;

        // Key Distribution Block
        cpuss_int[C_INT_KDB]                        = int_kdb;

        // Bedrock
        cpuss_int[C_INT_BD_PTRNG_1]                 = ptrng0_int;
        cpuss_int[C_INT_BD_PTRNG_2]                 = ptrng1_int;
        cpuss_int[C_INT_BD_PUF]                     = puf_int;

        // Flash Susbystem
        cpuss_int[C_INT_FSS]                        = int_fss;

        // Command Processing Block
        cpuss_int[C_INT_CPB_PCD]                    = int_cpb_pcd;
        cpuss_int[C_INT_CPB_CNA]                    = int_cpb_cna;

        // OTP
        cpuss_int[C_INT_OTP]                        = int_otp;

        // Secure Channel Block
        cpuss_int[C_INT_SCB]                        = int_scb;

        // Securiyt Center
        cpuss_int[C_INT_SCNT_A]                     = int_scnt_a;
        cpuss_int[C_INT_SCNT_B]                     = int_scnt_b;
        cpuss_int[C_INT_SCNT_C]                     = int_scnt_c;

        // SPECT Interrupts
        cpuss_int[C_INT_SPECT_DONE]                 = int_spect_done;
        cpuss_int[C_INT_SPECT_ERR]                  = int_spect_err;

        // MBIST Interrupts
        cpuss_int[C_INT_MBIST]                      = int_mbist;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Connection of other IOs
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Bedrock
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign bd_rst_n                 = sys_rst_n;
    assign bd_scan_mode             = scan_mode;

    assign bd_clk_sys_shield        = clk_sys_shield;
    assign bd_clk_sys_puf           = clk_sys_puf;
    assign bd_clk_sys_trng_1        = clk_sys_trng_1;
    assign bd_clk_sys_trng_2        = clk_sys_trng_2;
    assign bd_clk_sys_scs           = clk_sys_scs;
    assign bd_clk_sys_em            = clk_sys_em;

    assign bd_sys_rst_n_shld        = sys_rst_n_shld;
    assign bd_sys_rst_n_puf         = sys_rst_n_puf;
    assign bd_sys_rst_n_trng_1      = sys_rst_n_trng_1;
    assign bd_sys_rst_n_trng_2      = sys_rst_n_trng_2;
    assign bd_sys_rst_n_scs         = sys_rst_n_scs;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // OTP
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign otp_scan_mode            = scan_mode;
    assign rst_otp                  = sys_rst_otp;
    assign otp_lock_bus             = lock_bus;
    assign otp_rubbish              = rubbish_otp;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Flash Subsystem
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign fss_power_state          = {pm_vref_1v0_0_ena, pm_vdd_1v7_1_ena, pm_vdd_1v7_0_ena};

    assign fss_mbist_en             = mbist_en          [C_MBIST_I_FSS_RAM_BUF];
    assign fss_mbist_clk            = mbist_clk         [C_MBIST_I_FSS_RAM_BUF];
    assign fss_mbist_cs             = mbist_cs          [C_MBIST_I_FSS_RAM_BUF];
    assign fss_mbist_write          = mbist_write;
    assign fss_mbist_addr           = mbist_addr        [C_MBIST_FSS_ADDR_WIDTH-1:0];
    assign fss_mbist_wdata          = mbist_wdata       [C_MBIST_FSS_WDATA_WIDTH-1:0];

    assign fss_scan_mode            = scan_mode;

    assign fss_rubbish              = rubbish_fss;

    assign fss_lock_bus             = lock_bus;

endmodule
