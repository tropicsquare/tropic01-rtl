/**************************************************************************************************
* TASSIC - Chip Top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_top import tassic_pkg::*; #(
        // CPUSS IROM hex file path
        // It is NOT possible to use env vars in this string! If you want to add
        // path relative to environment variable, import DPI "getenv" function.
        parameter         G_CPUSS_ROM_CODE_PATH = "../../../modules/ts-cpu-subsystem/tb/fw/irom_empty.hex32",

        // SPECT Constant ROM hex file path
        parameter         G_SPECT_CONST_ROM_CODE_PATH = "../../../modules/ts-spect/scripts/const_rom_code_file.hex"
    )(
        // IOs
        // power manager
        // removing power pads as not required for functionality

`ifndef SYNTHESIS
        input                              pad9_vcc,
        input                              pad10_vss,
`endif

        // digital ios
        inout                              pad1,
        inout                              pad2,
        inout                              pad3,
        inout                              pad4,
        inout                              pad5,
        inout                              pad6,
        inout                              pad7,
        inout                              pad8,
        inout                              pad11_tpm,
        inout                              pad12,
        inout                              pad13,
        ////////////////////////////////////////////////////////////////////////////////////////////////
        // *** DEVIATION FROM ORIGINAL RTL DESIGN ***
        // The TPDI_DIO pins (pad14–17) on the TROPIC01 chip are bidirectional in hardware.
        // Due to Verilator's limited support for bidirectional (inout) and tri-state signals,
        // these pins are modeled as separate input and output signals in this design.
        //
        // This modification allows functional simulation of TROPIC01 under Verilator, with no effect
        // to the real functionality of the chip, but does not reflect the true bidirectional nature
        // of the hardware.
        /* Original:
        inout                              pad14,
        inout                              pad15,
        inout                              pad16,
        inout                              pad17,
        */
        inout                              pad14_in,
        inout                              pad15_in,
        inout                              pad16_in,
        inout                              pad17_in,
        inout                              pad14_out,
        inout                              pad15_out,
        inout                              pad16_out,
        inout                              pad17_out,
        ////////////////////////////////////////////////////////////////////////////////////////////////
        inout                              pad18,
        inout                              pad19,
        inout                              pad20,
        inout                              pad21,
        inout                              pad22,
        inout                              pad23,
        inout                              pad24
        // not bonded to physical package
        //inout                              test_flash
    );

    // IO padring

    logic                           core_pad1_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad1_cfg;
    logic                           core_pad2_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad2_cfg;
    logic                           core_pad3_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad3_cfg;
    logic                           core_pad4_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad4_cfg;
    logic                           core_pad5_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad5_cfg;
    logic                           core_pad6_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad6_cfg;
    logic                           core_pad7_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad7_cfg;
    logic                           core_pad8_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad8_cfg;
    logic                           core_pad12_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad12_cfg;
    logic                           core_pad13_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad13_cfg;
    logic                           core_pad14_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad14_cfg;
    logic                           core_pad15_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad15_cfg;
    logic                           core_pad16_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad16_cfg;
    logic                           core_pad17_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad17_cfg;
    logic                           core_pad18_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad18_cfg;
    logic                           core_pad19_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad19_cfg;
    logic                           core_pad20_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad20_cfg;
    logic                           core_pad21_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad21_cfg;
    logic                           core_pad22_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad22_cfg;
    logic                           core_pad23_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad23_cfg;
    logic                           core_pad24_di;
    logic [C_PAD_CFG_BITS-1:0]      core_pad24_cfg;

    logic                   core_scan_mode;

    // Flash subsystem
    logic                        clk_sys_fss;
    logic                        clk_sys_fss_stealed;
    logic                        sys_rst_fss;
    logic [2:0]                  fss_power_state;

    logic                        fss_ahb_hsel;
    logic                        fss_ahb_hwrite;
    logic [2:0]                  fss_ahb_hsize;
    logic [1:0]                  fss_ahb_htrans;
    logic [19:0]                 fss_ahb_haddr;
    logic [31:0]                 fss_ahb_hwdata;
    logic                        fss_ahb_hready_in;
    logic [31:0]                 fss_ahb_hrdata;
    logic                        fss_ahb_hready;

    logic                        int_fss;

    logic                        fss_dmi_req             [C_FSS_NUM_DMIS];
    logic                        fss_dmi_gnt             [C_FSS_NUM_DMIS];
    logic [31:0]                 fss_dmi_wdata           [C_FSS_NUM_DMIS];
    logic [31:0]                 fss_dmi_rdata           [C_FSS_NUM_DMIS];
    logic [31:0]                 fss_dmi_address         [C_FSS_NUM_DMIS];
    logic [3:0]                  fss_dmi_opcode          [C_FSS_NUM_DMIS];
    logic                        fss_dmi_error           [C_FSS_NUM_DMIS];

    logic                        fss_kbus_req;
    logic                        fss_kbus_gnt;
    logic [31:0]                 fss_kbus_wdata;
    logic [31:0]                 fss_kbus_rdata;
    logic [3:0]                  fss_kbus_opcode;
    logic [7:0]                  fss_kbus_type;
    logic [7:0]                  fss_kbus_slot;
    logic [7:0]                  fss_kbus_offset;
    logic                        fss_kbus_error;

    logic                        fss_rbus_gnt;
    logic                        fss_rbus_req;
    logic                        fss_rbus_fresh;
    logic [31:0]                 fss_rbus_rdata;

    logic                        fss_spi_clk;
    logic                        fss_spi_cs;
    logic                        fss_spi_sdi;
    logic                        fss_spi_sdo;
    logic                        fss_spi_sdo_flag;

    logic                        fss_mbist_en;
    logic                        fss_mbist_clk;
    logic                        fss_mbist_cs;
    logic                        fss_mbist_write;
    logic [6:0]                  fss_mbist_addr;
    logic [38:0]                 fss_mbist_wdata;
    logic [38:0]                 fss_mbist_rdata;

    logic                        fss_scan_mode;
    logic                        flash_test_mode;
    logic [3:0]                  fss_rev_code;
    logic [31:0]                 fss_rubbish;
    logic                        fss_bit_flip_err;
    logic [31:0]                 fss_lock_bus;

    // Bedrock subsystem
    logic                   core_bd_rst_n;

    logic                   core_bd_clk_sys_shield;
    logic                   core_bd_clk_sys_puf;
    logic                   core_bd_clk_sys_trng_1;
    logic                   core_bd_clk_sys_trng_2;
    logic                   core_bd_clk_sys_scs;
    logic                   core_bd_clk_sys_em;

    logic                   core_bd_sys_rst_n_shld;
    logic                   core_bd_sys_rst_n_puf;
    logic                   core_bd_sys_rst_n_trng_1;
    logic                   core_bd_sys_rst_n_trng_2;
    logic                   core_bd_sys_rst_n_scs;

    logic                   core_bd_ptrng_req;
    logic                   core_bd_ptrng_gnt;
    logic [31:0]            core_bd_ptrng_data;

    logic                   core_bd_osc_out;
    logic                   core_bd_osc_en;
    logic                   core_bd_rng_clk_ref_out_1;
    logic                   core_bd_rng_clk_ref_out_2;
    logic                   core_bd_clk_in;
    logic                   core_bd_rng_clk_ref_in_1;
    logic                   core_bd_rng_clk_ref_in_2;
    logic                   core_bd_clk_stealed;
    logic                   core_bd_rng_arbiter_out_1;
    logic                   core_bd_rng_arbiter_out_2;


    logic                   core_puf_penable;
    logic                   core_puf_psel;
    logic                   core_puf_pwrite;
    logic [4:0]             core_puf_paddr;
    logic [31:0]            core_puf_pwdata;
    logic                   core_puf_pready;
    logic [31:0]            core_puf_prdata;
    logic [3:0]             core_puf_secure_dft;
    logic                   core_puf_rnd;
    logic                   core_puf_int;

    logic                   core_puf_req;
    logic                   core_puf_gnt;
    logic [255:0]           core_puf_data;
    logic [31:0]            core_puf_challenge;

    logic                   core_ptrng0_penable;
    logic                   core_ptrng0_psel;
    logic                   core_ptrng0_pwrite;
    logic [3:0]             core_ptrng0_paddr;
    logic [31:0]            core_ptrng0_pwdata;
    logic                   core_ptrng0_pready;
    logic [31:0]            core_ptrng0_prdata;
    logic                   core_ptrng0_red_enable;
    logic                   core_ptrng0_arb_output;
    logic                   core_ptrng0_dns_output;
    logic                   core_ptrng0_int;
    logic                   core_ptrng0_alarm_red;
    logic                   core_ptrng0_alarm;
    logic                   core_ptrng0_cfg_lock;


    logic                   core_ptrng1_penable;
    logic                   core_ptrng1_psel;
    logic                   core_ptrng1_pwrite;
    logic [3:0]             core_ptrng1_paddr;
    logic [31:0]            core_ptrng1_pwdata;
    logic                   core_ptrng1_pready;
    logic [31:0]            core_ptrng1_prdata;
    logic                   core_ptrng1_red_enable;
    logic                   core_ptrng1_arb_output;
    logic                   core_ptrng1_dns_output;
    logic                   core_ptrng1_int;
    logic                   core_ptrng1_alarm_red;
    logic                   core_ptrng1_alarm;
    logic                   core_ptrng1_cfg_lock;

    logic                   core_sc_alea;
    logic                   core_sc_penable;
    logic                   core_sc_psel;
    logic                   core_sc_pwrite;
    logic [1:0]             core_sc_paddr;
    logic [31:0]            core_sc_pwdata;
    logic                   core_sc_pready;
    logic [31:0]            core_sc_prdata;
    logic                   core_sc_alarm_fm;
    logic                   core_sc_clk_out;
    logic                   core_sc_clk_stealed_out;


    logic                   core_shield_penable;
    logic                   core_shield_psel;
    logic                   core_shield_pwrite;
    logic [1:0]             core_shield_paddr;
    logic [31:0]            core_shield_pwdata;
    logic                   core_shield_pready;
    logic [31:0]            core_shield_prdata;

    logic                   core_shield_2_penable;
    logic                   core_shield_2_psel;
    logic                   core_shield_2_pwrite;
    logic [1:0]             core_shield_2_paddr;
    logic [31:0]            core_shield_2_pwdata;
    logic                   core_shield_2_pready;
    logic [31:0]            core_shield_2_prdata;

    logic                   core_shield_cfg_lock;
    logic                   core_shield_red_enable;
    logic                   core_shield_alarm_red;
    logic                   core_shield_alarm;

    logic                   core_ld_reset_n;
    logic                   core_ld_set_n;
    logic                   core_ld_alm;
    logic                   core_ld_dft;

    logic                   core_empd_alarm;
    logic                   core_empd_bad_init_data;
    logic                   core_empd_init_ena;
    logic                   core_empd_set_n;

    logic                   core_pm_bg_test;
    logic                   core_pm_vdd_2v5_0_ena;
    logic                   core_pm_vdd_1v7_0_ena;
    logic                   core_pm_vdd_1v7_1_ena;
    logic                   core_pm_vref_1v0_0_ena;
    logic [1:0]             core_pm_vdd_1v2_0_ctrl_imax;
    logic                   core_pm_vdd_2v5_0_stby;
    logic  [3:0]            core_pm_tr_vdd_ana_1;
    logic  [3:0]            core_pm_tr_vdd_ana_2;
    logic  [3:0]            core_pm_tr_vdd_1v2_int;
    logic  [3:0]            core_pm_tr_vdd_1v2_0;
    logic  [3:0]            core_pm_tr_vdd_2v5_0;
    logic  [3:0]            core_pm_tr_vdd_1v7_0;
    logic  [3:0]            core_pm_tr_vdd_1v7_1;
    logic  [3:0]            core_pm_tr_vref_1v0_0;
    logic                   core_pm_vdd_1v2_shift;
    logic                   core_pm_vdd_1v7_shift;
    logic                   core_pm_porlow_1v2;
    logic                   core_pm_porlow_1v7;
    logic  [3:0]            core_pm_rfu;
    logic  [3:0]            core_pm_sl_vdd_1v2_0_ena;
    logic  [2:0]            core_pm_sl_vdd_2v5_0_ena;
    logic  [2:0]            core_pm_sl_vdd_1v7_0_ena;
    logic  [2:0]            core_pm_sl_vdd_1v7_1_ena;

    logic                   core_por_n_vdd_1v2_0;
    logic                   core_por_n_vdd_2v5_0;
    logic                   core_por_n_vdd_1v7_0;
    logic                   core_por_n_vdd_1v7_1;

    logic                   core_mon_vcc_ena;
    logic                   core_mon_vcc_low_flag;
    logic                   core_mon_vcc_low_flag_not;
    logic                   core_mon_vcc_high_flag;
    logic                   core_mon_vcc_high_flag_not;

    logic                   core_gd_vcc_clear;
    logic                   core_gd_vcc_test;
    logic                   core_gd_vcc_flag_neg;
    logic                   core_gd_vcc_flag_neg_not;
    logic                   core_gd_vcc_flag_pos;
    logic                   core_gd_vcc_flag_pos_not;

    logic                   core_ts_clear_high;
    logic                   core_ts_clear_low;
    logic                   core_ts_ena;
    logic                   core_ts_test;
    logic                   core_ts_flag_high;
    logic                   core_ts_flag_high_not;
    logic                   core_ts_flag_low;
    logic                   core_ts_flag_low_not;


    logic [3:0]             core_bd_debug_mode;
    logic [3:0]             core_bd_ctrl_pm_analog_out;
    logic [3:0]             core_bd_ctrl_pm_dig_out;
    logic                   core_bd_pm_dig_out;

    // EFuse <-> Tassic Core
    logic                   core_efuse0_dout;
    logic                   core_efuse0_enb;
    logic                   core_efuse0_read;
    logic                   core_efuse0_program;
    logic [2:0]             core_efuse0_addr;

    logic                   core_efuse1_dout;
    logic                   core_efuse1_enb;
    logic                   core_efuse1_read;
    logic                   core_efuse1_program;
    logic [2:0]             core_efuse1_addr;

    logic                   core_efuse2_dout;
    logic                   core_efuse2_enb;
    logic                   core_efuse2_read;
    logic                   core_efuse2_program;
    logic [2:0]             core_efuse2_addr;

    // OTP <-> TASSIC Core
    logic                   clk_sys_otp;
    logic                   rst_otp;

    logic [3:0]             otp_rev_code;

    logic                   otp_ahb_hsel;
    logic                   otp_ahb_hwrite;
    logic [2:0]             otp_ahb_hsize;
    logic [1:0]             otp_ahb_htrans;
    logic [13:0]            otp_ahb_haddr;
    logic [31:0]            otp_ahb_hwdata;
    logic                   otp_ahb_hready_in;
    logic [31:0]            otp_ahb_hrdata;
    logic                   otp_ahb_hready;

    logic                   otp_dmi_req      [C_OTP_NUM_DMIS];
    logic                   otp_dmi_gnt      [C_OTP_NUM_DMIS];
    logic [31:0]            otp_dmi_wdata    [C_OTP_NUM_DMIS];
    logic [31:0]            otp_dmi_rdata    [C_OTP_NUM_DMIS];
    logic [31:0]            otp_dmi_address  [C_OTP_NUM_DMIS];
    logic [3:0]             otp_dmi_opcode   [C_OTP_NUM_DMIS];
    logic                   otp_dmi_error    [C_OTP_NUM_DMIS];

    logic                   int_otp;
    logic                   otp_bit_flip_err;
    logic [31:0]            otp_rubbish;

    logic                   otp_scan_mode;
    logic [31:0]            otp_lock_bus;

    // Wake-up detector control
    logic                   pm_on_clr;
    logic                   wake_up_clr;
    logic                   wake_up;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Analog wires
    ///////////////////////////////////////////////////////////////////////////////////////////////
    wire                    vdd_2v5;
    wire                    efuse_PORB;
    wire                    otp_PENVDD2_VDD2;

    // Voltage reference
    wire                    bd_vref_1v0;

    // Observation of PM55 analog signals
    wire                    bd_analog_out;

    // CSN in 3v3 domain
    wire                    pad6_3v3;

`ifndef SYNTHESIS
    supply1                 vdd_1v2;
    supply0                 vss_1v2;
    supply1                 vdd_3v3;
    supply0                 vss_3v3;
    supply1                 vdd_ana;
    supply0                 vss_ana;
`endif


    assign pad11_tpm = bd_analog_out;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Pads
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tassic_pads i_padring (
        // IOs

        // power manager
`ifndef SYNTHESIS
        .pad9_vcc           (pad9_vcc),
        .pad10_vss          (pad10_vss),
`endif

        // analog pads without pad port so removing form interface
        //.pad11_tpm          (pad11_tpm),

        // not bonded to physical package
        //.test_flash         (test_flash),

        // digital ios
        .pad1               (pad1),
        .pad2               (pad2),
        .pad3               (pad3),
        .pad4               (pad4),
        .pad5               (pad5),
        .pad6               (pad6),
        .pad7               (pad7),
        .pad8               (pad8),
        .pad12              (pad12),
        .pad13              (pad13),
        ////////////////////////////////////////////////////////////////////////////////////////////
        // *** DEVIATION FROM ORIGINAL RTL DESIGN ***
        /* Original:
        .pad14              (pad14),
        .pad15              (pad15),
        .pad16              (pad16),
        .pad17              (pad17),
        */
        .pad14_in           (pad14_in),
        .pad15_in           (pad15_in),
        .pad16_in           (pad16_in),
        .pad17_in           (pad17_in),
        .pad14_out          (pad14_out),
        .pad15_out          (pad15_out),
        .pad16_out          (pad16_out),
        .pad17_out          (pad17_out),
        ////////////////////////////////////////////////////////////////////////////////////////////
        .pad18              (pad18),
        .pad19              (pad19),
        .pad20              (pad20),
        .pad21              (pad21),
        .pad22              (pad22),
        .pad23              (pad23),
        .pad24              (pad24),

        .pad6_3v3           (pad6_3v3),

        .pm_ana_test        (bd_analog_out),

        // Power supply
`ifndef SYNTHESIS
        .vdd_1v2            (vdd_1v2),
        .vss_1v2            (vss_1v2),
        .vdd_3v3            (vdd_3v3),
        .vss_3v3            (vss_3v3),
        .vdd_ana            (vdd_ana),
        .vss_ana            (vss_ana),
`endif

        // tassic core interface side
        // pad control and data signals
        .pad1_di             (core_pad1_di),
        .pad1_cfg            (core_pad1_cfg),
        .pad2_di             (core_pad2_di),
        .pad2_cfg            (core_pad2_cfg),
        .pad3_di             (core_pad3_di),
        .pad3_cfg            (core_pad3_cfg),
        .pad4_di             (core_pad4_di),
        .pad4_cfg            (core_pad4_cfg),
        .pad5_di             (core_pad5_di),
        .pad5_cfg            (core_pad5_cfg),
        .pad6_di             (core_pad6_di),
        .pad6_cfg            (core_pad6_cfg),
        .pad7_di             (core_pad7_di),
        .pad7_cfg            (core_pad7_cfg),
        .pad8_di             (core_pad8_di),
        .pad8_cfg            (core_pad8_cfg),
        .pad12_di            (core_pad12_di),
        .pad12_cfg           (core_pad12_cfg),
        .pad13_di            (core_pad13_di),
        .pad13_cfg           (core_pad13_cfg),
        .pad14_di            (core_pad14_di),
        .pad14_cfg           (core_pad14_cfg),
        .pad15_di            (core_pad15_di),
        .pad15_cfg           (core_pad15_cfg),
        .pad16_di            (core_pad16_di),
        .pad16_cfg           (core_pad16_cfg),
        .pad17_di            (core_pad17_di),
        .pad17_cfg           (core_pad17_cfg),
        .pad18_di            (core_pad18_di),
        .pad18_cfg           (core_pad18_cfg),
        .pad19_di            (core_pad19_di),
        .pad19_cfg           (core_pad19_cfg),
        .pad20_di            (core_pad20_di),
        .pad20_cfg           (core_pad20_cfg),
        .pad21_di            (core_pad21_di),
        .pad21_cfg           (core_pad21_cfg),
        .pad22_di            (core_pad22_di),
        .pad22_cfg           (core_pad22_cfg),
        .pad23_di            (core_pad23_di),
        .pad23_cfg           (core_pad23_cfg),
        .pad24_di            (core_pad24_di),
        .pad24_cfg           (core_pad24_cfg)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // tassic_core
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tassic_core #(
        .G_CPUSS_ROM_CODE_PATH          (G_CPUSS_ROM_CODE_PATH),
        .G_SPECT_CONST_ROM_CODE_PATH    (G_SPECT_CONST_ROM_CODE_PATH)
    ) i_tassic_core (

        // Pad control and data signals
        .pad1_di                    (core_pad1_di),
        .pad1_cfg                   (core_pad1_cfg),
        .pad2_di                    (core_pad2_di),
        .pad2_cfg                   (core_pad2_cfg),
        .pad3_di                    (core_pad3_di),
        .pad3_cfg                   (core_pad3_cfg),
        .pad4_di                    (core_pad4_di),
        .pad4_cfg                   (core_pad4_cfg),
        .pad5_di                    (core_pad5_di),
        .pad5_cfg                   (core_pad5_cfg),
        .pad6_di                    (core_pad6_di),
        .pad6_cfg                   (core_pad6_cfg),
        .pad7_di                    (core_pad7_di),
        .pad7_cfg                   (core_pad7_cfg),
        .pad8_di                    (core_pad8_di),
        .pad8_cfg                   (core_pad8_cfg),
        .pad12_di                   (core_pad12_di),
        .pad12_cfg                  (core_pad12_cfg),
        .pad13_di                   (core_pad13_di),
        .pad13_cfg                  (core_pad13_cfg),
        .pad14_di                   (core_pad14_di),
        .pad14_cfg                  (core_pad14_cfg),
        .pad15_di                   (core_pad15_di),
        .pad15_cfg                  (core_pad15_cfg),
        .pad16_di                   (core_pad16_di),
        .pad16_cfg                  (core_pad16_cfg),
        .pad17_di                   (core_pad17_di),
        .pad17_cfg                  (core_pad17_cfg),
        .pad18_di                   (core_pad18_di),
        .pad18_cfg                  (core_pad18_cfg),
        .pad19_di                   (core_pad19_di),
        .pad19_cfg                  (core_pad19_cfg),
        .pad20_di                   (core_pad20_di),
        .pad20_cfg                  (core_pad20_cfg),
        .pad21_di                   (core_pad21_di),
        .pad21_cfg                  (core_pad21_cfg),
        .pad22_di                   (core_pad22_di),
        .pad22_cfg                  (core_pad22_cfg),
        .pad23_di                   (core_pad23_di),
        .pad23_cfg                  (core_pad23_cfg),
        .pad24_di                   (core_pad24_di),
        .pad24_cfg                  (core_pad24_cfg),

        // Flash subsystem interface
        .clk_sys_fss                (clk_sys_fss),
        .clk_sys_fss_stealed        (clk_sys_fss_stealed),
        .sys_rst_fss                (sys_rst_fss),
        .fss_power_state            (fss_power_state),

        .fss_ahb_hsel               (fss_ahb_hsel),
        .fss_ahb_hwrite             (fss_ahb_hwrite),
        .fss_ahb_hsize              (fss_ahb_hsize),
        .fss_ahb_htrans             (fss_ahb_htrans),
        .fss_ahb_haddr              (fss_ahb_haddr),
        .fss_ahb_hwdata             (fss_ahb_hwdata),
        .fss_ahb_hready_in          (fss_ahb_hready_in),
        .fss_ahb_hrdata             (fss_ahb_hrdata),
        .fss_ahb_hready             (fss_ahb_hready),

        .int_fss                    (int_fss),

        .fss_dmi_req                (fss_dmi_req),
        .fss_dmi_gnt                (fss_dmi_gnt),
        .fss_dmi_wdata              (fss_dmi_wdata),
        .fss_dmi_rdata              (fss_dmi_rdata),
        .fss_dmi_address            (fss_dmi_address),
        .fss_dmi_opcode             (fss_dmi_opcode),
        .fss_dmi_error              (fss_dmi_error),

        .fss_kbus_req               (fss_kbus_req),
        .fss_kbus_gnt               (fss_kbus_gnt),
        .fss_kbus_wdata             (fss_kbus_wdata),
        .fss_kbus_rdata             (fss_kbus_rdata),
        .fss_kbus_opcode            (fss_kbus_opcode),
        .fss_kbus_type              (fss_kbus_type),
        .fss_kbus_slot              (fss_kbus_slot),
        .fss_kbus_offset            (fss_kbus_offset),
        .fss_kbus_error             (fss_kbus_error),

        .fss_rbus_gnt               (fss_rbus_gnt),
        .fss_rbus_req               (fss_rbus_req),
        .fss_rbus_fresh             (fss_rbus_fresh),
        .fss_rbus_rdata             (fss_rbus_rdata),

        .fss_spi_clk                (fss_spi_clk),
        .fss_spi_cs                 (fss_spi_cs),
        .fss_spi_sdi                (fss_spi_sdi),
        .fss_spi_sdo                (fss_spi_sdo),
        .fss_spi_sdo_flag           (fss_spi_sdo_flag),

        .fss_mbist_en               (fss_mbist_en),
        .fss_mbist_clk              (fss_mbist_clk),
        .fss_mbist_cs               (fss_mbist_cs),
        .fss_mbist_write            (fss_mbist_write),
        .fss_mbist_addr             (fss_mbist_addr),
        .fss_mbist_wdata            (fss_mbist_wdata),
        .fss_mbist_rdata            (fss_mbist_rdata),

        .fss_scan_mode              (fss_scan_mode),
        .flash_test_mode            (flash_test_mode),
        .fss_rev_code               (fss_rev_code),
        .fss_rubbish                (fss_rubbish),
        .fss_bit_flip_err           (fss_bit_flip_err),
        .fss_lock_bus               (fss_lock_bus),

        // Bedrock interface
        .bd_rst_n                   (core_bd_rst_n),
        .bd_scan_mode               (core_scan_mode),

        .bd_clk_sys_shield          (core_bd_clk_sys_shield),
        .bd_clk_sys_puf             (core_bd_clk_sys_puf),
        .bd_clk_sys_trng_1          (core_bd_clk_sys_trng_1),
        .bd_clk_sys_trng_2          (core_bd_clk_sys_trng_2),
        .bd_clk_sys_scs             (core_bd_clk_sys_scs),
        .bd_clk_sys_em              (core_bd_clk_sys_em),

        .bd_sys_rst_n_shld          (core_bd_sys_rst_n_shld),
        .bd_sys_rst_n_puf           (core_bd_sys_rst_n_puf),
        .bd_sys_rst_n_trng_1        (core_bd_sys_rst_n_trng_1),
        .bd_sys_rst_n_trng_2        (core_bd_sys_rst_n_trng_2),
        .bd_sys_rst_n_scs           (core_bd_sys_rst_n_scs),

        .bd_ptrng_req               (core_bd_ptrng_req),
        .bd_ptrng_gnt               (core_bd_ptrng_gnt),
        .bd_ptrng_data              (core_bd_ptrng_data),

        .bd_osc_out                 (core_bd_osc_out),
        .bd_osc_en                  (core_bd_osc_en),
        .bd_rng_clk_ref_out_1       (core_bd_rng_clk_ref_out_1),
        .bd_rng_clk_ref_out_2       (core_bd_rng_clk_ref_out_2),
        .bd_clk_in                  (core_bd_clk_in),
        .bd_rng_clk_ref_in_1        (core_bd_rng_clk_ref_in_1),
        .bd_rng_clk_ref_in_2        (core_bd_rng_clk_ref_in_2),
        .bd_clk_stealed             (core_bd_clk_stealed),
        .bd_rng_arbiter_out_1       (core_bd_rng_arbiter_out_1),
        .bd_rng_arbiter_out_2       (core_bd_rng_arbiter_out_2),

        // PUF APB slave bus
        .puf_penable                (core_puf_penable),
        .puf_psel                   (core_puf_psel),
        .puf_pwrite                 (core_puf_pwrite),
        .puf_paddr                  (core_puf_paddr),
        .puf_pwdata                 (core_puf_pwdata),
        .puf_pready                 (core_puf_pready),
        .puf_prdata                 (core_puf_prdata),

        // PUF from/to Platform
        .puf_secure_dft             (core_puf_secure_dft),
        .puf_rnd                    (core_puf_rnd),
        .puf_int                    (core_puf_int),

        .puf_req                    (core_puf_req),
        .puf_gnt                    (core_puf_gnt),
        .puf_data                   (core_puf_data),
        .puf_challenge              (core_puf_challenge),

        // PTRNG 0 APB slave bus
        .ptrng0_penable             (core_ptrng0_penable),
        .ptrng0_psel                (core_ptrng0_psel),
        .ptrng0_pwrite              (core_ptrng0_pwrite),
        .ptrng0_paddr               (core_ptrng0_paddr),
        .ptrng0_pwdata              (core_ptrng0_pwdata),
        .ptrng0_pready              (core_ptrng0_pready),
        .ptrng0_prdata              (core_ptrng0_prdata),
        .ptrng0_red_enable          (core_ptrng0_red_enable),
        .ptrng0_arb_output          (core_ptrng0_arb_output),
        .ptrng0_dns_output          (core_ptrng0_dns_output),
        .ptrng0_int                 (core_ptrng0_int),
        .ptrng0_alarm_red           (core_ptrng0_alarm_red),
        .ptrng0_alarm               (core_ptrng0_alarm),
        .ptrng0_cfg_lock            (core_ptrng0_cfg_lock),

        // PTRNG 1 APB slave bus
        .ptrng1_penable             (core_ptrng1_penable),
        .ptrng1_psel                (core_ptrng1_psel),
        .ptrng1_pwrite              (core_ptrng1_pwrite),
        .ptrng1_paddr               (core_ptrng1_paddr),
        .ptrng1_pwdata              (core_ptrng1_pwdata),
        .ptrng1_pready              (core_ptrng1_pready),
        .ptrng1_prdata              (core_ptrng1_prdata),
        .ptrng1_red_enable          (core_ptrng1_red_enable),
        .ptrng1_arb_output          (core_ptrng1_arb_output),
        .ptrng1_dns_output          (core_ptrng1_dns_output),
        .ptrng1_int                 (core_ptrng1_int),
        .ptrng1_alarm_red           (core_ptrng1_alarm_red),
        .ptrng1_alarm               (core_ptrng1_alarm),
        .ptrng1_cfg_lock            (core_ptrng1_cfg_lock),

        // SECURE CLOCK IP
        .sc_alea                    (core_sc_alea),
        .sc_penable                 (core_sc_penable),
        .sc_psel                    (core_sc_psel),
        .sc_pwrite                  (core_sc_pwrite),
        .sc_paddr                   (core_sc_paddr),
        .sc_pwdata                  (core_sc_pwdata),
        .sc_pready                  (core_sc_pready),
        .sc_prdata                  (core_sc_prdata),
        .sc_alarm_fm                (core_sc_alarm_fm),

        // SHIELD IP
        .shield_penable             (core_shield_penable),
        .shield_psel                (core_shield_psel),
        .shield_pwrite              (core_shield_pwrite),
        .shield_paddr               (core_shield_paddr),
        .shield_pwdata              (core_shield_pwdata),
        .shield_pready              (core_shield_pready),
        .shield_prdata              (core_shield_prdata),

        // SHIELD IP 2
        .shield_2_penable           (core_shield_2_penable),
        .shield_2_psel              (core_shield_2_psel),
        .shield_2_pwrite            (core_shield_2_pwrite),
        .shield_2_paddr             (core_shield_2_paddr),
        .shield_2_pwdata            (core_shield_2_pwdata),
        .shield_2_pready            (core_shield_2_pready),
        .shield_2_prdata            (core_shield_2_prdata),

        .shield_cfg_lock            (core_shield_cfg_lock),
        .shield_red_enable          (core_shield_red_enable),
        .shield_alarm_red           (core_shield_alarm_red),
        .shield_alarm               (core_shield_alarm),

        // Power manager
        //.pm_analog_out            (),
        //.vref_1v0_0               (fl_nvm_ana_vpp),

        .pm_bg_test                 (core_pm_bg_test),

        .pm_vdd_2v5_0_ena           (core_pm_vdd_2v5_0_ena),
        .pm_vdd_1v7_0_ena           (core_pm_vdd_1v7_0_ena),
        .pm_vdd_1v7_1_ena           (core_pm_vdd_1v7_1_ena),
        .pm_vref_1v0_0_ena          (core_pm_vref_1v0_0_ena),
        .pm_vdd_1v2_0_ctrl_imax     (core_pm_vdd_1v2_0_ctrl_imax),
        .pm_vdd_2v5_0_stby          (core_pm_vdd_2v5_0_stby),
        .pm_tr_vdd_ana_1            (core_pm_tr_vdd_ana_1),
        .pm_tr_vdd_ana_2            (core_pm_tr_vdd_ana_2),
        .pm_tr_vdd_1v2_int          (core_pm_tr_vdd_1v2_int),
        .pm_tr_vdd_1v2_0            (core_pm_tr_vdd_1v2_0),
        .pm_tr_vdd_2v5_0            (core_pm_tr_vdd_2v5_0),
        .pm_tr_vdd_1v7_0            (core_pm_tr_vdd_1v7_0),
        .pm_tr_vdd_1v7_1            (core_pm_tr_vdd_1v7_1),
        .pm_tr_vref_1v0_0           (core_pm_tr_vref_1v0_0),
        .pm_vdd_1v2_shift           (core_pm_vdd_1v2_shift),
        .pm_vdd_1v7_shift           (core_pm_vdd_1v7_shift),
        .pm_porlow_1v2              (core_pm_porlow_1v2),
        .pm_porlow_1v7              (core_pm_porlow_1v7),
        .pm_rfu                     (core_pm_rfu),
        .pm_sl_vdd_1v2_0_ena        (core_pm_sl_vdd_1v2_0_ena),
        .pm_sl_vdd_2v5_0_ena        (core_pm_sl_vdd_2v5_0_ena),
        .pm_sl_vdd_1v7_0_ena        (core_pm_sl_vdd_1v7_0_ena),
        .pm_sl_vdd_1v7_1_ena        (core_pm_sl_vdd_1v7_1_ena),

        .por_n_vdd_1v2_0            (core_por_n_vdd_1v2_0),
        .por_n_vdd_2v5_0            (core_por_n_vdd_2v5_0),
        .por_n_vdd_1v7_0            (core_por_n_vdd_1v7_0),
        .por_n_vdd_1v7_1            (core_por_n_vdd_1v7_1),

        // Laser detectors
        .ld_reset_n                 (core_ld_reset_n),
        .ld_set_n                   (core_ld_set_n),
        .ld_alm                     (core_ld_alm),
        .ld_dft                     (core_ld_dft),

        // EM Pulse detectors
        .empd_alarm                 (core_empd_alarm),
        .empd_bad_init_data         (core_empd_bad_init_data),
        .empd_init_ena              (core_empd_init_ena),
        .empd_set_n                 (core_empd_set_n),

        // Wake-up detector
        .pm_on_clr                  (pm_on_clr),
        .wake_up_clr                (wake_up_clr),
        .wake_up                    (wake_up),

        // Voltage monitor
        .mon_vcc_ena                (core_mon_vcc_ena),
        .mon_vcc_low_flag           (core_mon_vcc_low_flag),
        .mon_vcc_low_flag_not       (core_mon_vcc_low_flag_not),
        .mon_vcc_high_flag          (core_mon_vcc_high_flag),
        .mon_vcc_high_flag_not      (core_mon_vcc_high_flag_not),

        // Glitch detector
        .gd_vcc_clear               (core_gd_vcc_clear),
        .gd_vcc_test                (core_gd_vcc_test),
        .gd_vcc_flag_neg            (core_gd_vcc_flag_neg),
        .gd_vcc_flag_neg_not        (core_gd_vcc_flag_neg_not),
        .gd_vcc_flag_pos            (core_gd_vcc_flag_pos),
        .gd_vcc_flag_pos_not        (core_gd_vcc_flag_pos_not),

        // Temperature sensor
        .ts_clear_high              (core_ts_clear_high),
        .ts_clear_low               (core_ts_clear_low),
        .ts_ena                     (core_ts_ena),
        .ts_test                    (core_ts_test),
        .ts_flag_high               (core_ts_flag_high),
        .ts_flag_high_not           (core_ts_flag_high_not),
        .ts_flag_low                (core_ts_flag_low),
        .ts_flag_low_not            (core_ts_flag_low_not),

        // Test interface and control
        .bd_debug_mode              (core_bd_debug_mode),
        .bd_ctrl_pm_analog_out      (core_bd_ctrl_pm_analog_out),
        .bd_ctrl_pm_dig_out         (core_bd_ctrl_pm_dig_out),
        .bd_pm_dig_out              (core_bd_pm_dig_out),

        // eFuse interface
        .efuse0_dout                (core_efuse0_dout),
        .efuse0_enb                 (core_efuse0_enb),
        .efuse0_read                (core_efuse0_read),
        .efuse0_program             (core_efuse0_program),
        .efuse0_addr                (core_efuse0_addr),

        .efuse1_dout                (core_efuse1_dout),
        .efuse1_enb                 (core_efuse1_enb),
        .efuse1_read                (core_efuse1_read),
        .efuse1_program             (core_efuse1_program),
        .efuse1_addr                (core_efuse1_addr),

        .efuse2_dout                (core_efuse2_dout),
        .efuse2_enb                 (core_efuse2_enb),
        .efuse2_read                (core_efuse2_read),
        .efuse2_program             (core_efuse2_program),
        .efuse2_addr                (core_efuse2_addr),

        // OTP
        .clk_sys_otp                (clk_sys_otp),
        .rst_otp                    (rst_otp),

        .otp_rev_code               (otp_rev_code),

        .otp_ahb_hsel               (otp_ahb_hsel),
        .otp_ahb_hwrite             (otp_ahb_hwrite),
        .otp_ahb_hsize              (otp_ahb_hsize),
        .otp_ahb_htrans             (otp_ahb_htrans),
        .otp_ahb_haddr              (otp_ahb_haddr),
        .otp_ahb_hwdata             (otp_ahb_hwdata),
        .otp_ahb_hready_in          (otp_ahb_hready_in),
        .otp_ahb_hrdata             (otp_ahb_hrdata),
        .otp_ahb_hready             (otp_ahb_hready),

        .otp_dmi_req                (otp_dmi_req),
        .otp_dmi_gnt                (otp_dmi_gnt),
        .otp_dmi_wdata              (otp_dmi_wdata),
        .otp_dmi_rdata              (otp_dmi_rdata),
        .otp_dmi_address            (otp_dmi_address),
        .otp_dmi_opcode             (otp_dmi_opcode),
        .otp_dmi_error              (otp_dmi_error),

        .int_otp                    (int_otp),
        .otp_bit_flip_err           (otp_bit_flip_err),
        .otp_rubbish                (otp_rubbish),

        .otp_scan_mode              (otp_scan_mode),
        .otp_lock_bus               (otp_lock_bus)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flash Subsystem
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_top #(
        // Number of DMI interfaces
        .G_NUM_DMIS                 (C_FSS_NUM_DMIS),
        .G_DMI_RIGHTS               (C_FSS_DMI_RIGHTS),
        .G_DMI_ENCRYPT              (C_FSS_DMI_ENCRYPT),
        .G_AHB_RIGHTS               (C_FSS_AHB_RIGHTS),
        .G_LOCK_KEY                 (C_LOCK_KEY)
    ) i_fss_top (
        // Clock, reset and power
        .clk_sys                    (clk_sys_fss),
        .clk_sys_stealed            (clk_sys_fss_stealed),
        .rst                        (sys_rst_fss),
        .power_state                (fss_power_state),

        // AHB Slave interface
        .fss_ahb_hsel               (fss_ahb_hsel),
        .fss_ahb_hwrite             (fss_ahb_hwrite),
        .fss_ahb_hsize              (fss_ahb_hsize),
        .fss_ahb_htrans             (fss_ahb_htrans),
        .fss_ahb_haddr              (fss_ahb_haddr),
        .fss_ahb_hwdata             (fss_ahb_hwdata),
        .fss_ahb_hready_in          (fss_ahb_hready_in),
        .fss_ahb_hrdata             (fss_ahb_hrdata),
        .fss_ahb_hready             (fss_ahb_hready),

        // Interrupt(s)
        .int_fss                    (int_fss),

        // DMI Interfaces
        .dmi_req                    (fss_dmi_req),
        .dmi_gnt                    (fss_dmi_gnt),
        .dmi_wdata                  (fss_dmi_wdata),
        .dmi_rdata                  (fss_dmi_rdata),
        .dmi_address                (fss_dmi_address),
        .dmi_opcode                 (fss_dmi_opcode),
        .dmi_error                  (fss_dmi_error),

        // KBUS master interface
        .kbus_req                   (fss_kbus_req),
        .kbus_gnt                   (fss_kbus_gnt),
        .kbus_wdata                 (fss_kbus_wdata),
        .kbus_rdata                 (fss_kbus_rdata),
        .kbus_opcode                (fss_kbus_opcode),
        .kbus_type                  (fss_kbus_type),
        .kbus_slot                  (fss_kbus_slot),
        .kbus_offset                (fss_kbus_offset),
        .kbus_error                 (fss_kbus_error),

        // RBUS master interface
        .rbus_gnt                   (fss_rbus_gnt),
        .rbus_req                   (fss_rbus_req),
        .rbus_fresh                 (fss_rbus_fresh),
        .rbus_rdata                 (fss_rbus_rdata),

        // MBIST interface
        .mbist_en                   (fss_mbist_en),
        .mbist_clk                  (fss_mbist_clk),
        .mbist_cs                   (fss_mbist_cs),
        .mbist_write                (fss_mbist_write),
        .mbist_addr                 (fss_mbist_addr),
        .mbist_wdata                (fss_mbist_wdata),
        .mbist_rdata                (fss_mbist_rdata),

        // Others
        .scan_mode                  (fss_scan_mode),
        .flash_test_mode            (flash_test_mode),
        .fss_rev_code               (fss_rev_code),
        .rubbish                    (fss_rubbish),
        .bit_flip_err               (fss_bit_flip_err),
        .lock_bus                   (fss_lock_bus)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bedrock
    ///////////////////////////////////////////////////////////////////////////////////////////////
    bedrock_top #(
        .G_PCLK_CLK_SYNC        (C_PCLK_CLK_SYNC),
        .G_SCAN_ENA             (C_SCAN_ENA)
    ) i_bedrock (

        // System reset (synchronized)
        .rst_n                  (core_bd_rst_n),

        // Per peripheral resets
        .rst_n_shld             (core_bd_sys_rst_n_shld),
        .rst_n_puf              (core_bd_sys_rst_n_puf),
        .rst_n_trng_1           (core_bd_sys_rst_n_trng_1),
        .rst_n_trng_2           (core_bd_sys_rst_n_trng_2),
        .rst_n_scs              (core_bd_sys_rst_n_scs),

        // Scan mode
        .scan_mode              (core_scan_mode),

        // System clock (for APB peripherals and system clock processing)
        .clk_sys_shield         (core_bd_clk_sys_shield),
        .clk_sys_puf            (core_bd_clk_sys_puf),
        .clk_sys_trng_1         (core_bd_clk_sys_trng_1),
        .clk_sys_trng_2         (core_bd_clk_sys_trng_2),
        .clk_sys_scs            (core_bd_clk_sys_scs),
        .clk_sys_em             (core_bd_clk_sys_em),

        // Oscillator output and enabling
        .bd_osc_out             (core_bd_osc_out),
        .bd_osc_en              (core_bd_osc_en),

        // RNG reference clock
        .bd_rng_clk_ref_out_1   (core_bd_rng_clk_ref_out_1),
        .bd_rng_clk_ref_out_2   (core_bd_rng_clk_ref_out_2),

        // Clock input (oscillator output muxed with external clock and scan clock)
        .bd_clk_in              (core_bd_clk_in),

        // Random number generators clock muxed with scan clock
        .bd_rng_clk_ref_in_1    (core_bd_rng_clk_ref_in_1),
        .bd_rng_clk_ref_in_2    (core_bd_rng_clk_ref_in_2),

        // Secure clock source - Stealed clock output
        .bd_clk_stealed         (core_bd_clk_stealed),

        // Raw arbiter output
        .rng_arbiter_out_1      (core_bd_rng_arbiter_out_1),
        .rng_arbiter_out_2      (core_bd_rng_arbiter_out_2),

        // PUF IP
        // PUF APB slave bus
        .puf_penable            (core_puf_penable),
        .puf_psel               (core_puf_psel),
        .puf_pwrite             (core_puf_pwrite),
        .puf_paddr              (core_puf_paddr),
        .puf_pwdata             (core_puf_pwdata),
        .puf_pready             (core_puf_pready),
        .puf_prdata             (core_puf_prdata),

        // PUF from/to Platform
        .puf_rnd                (core_puf_rnd),
        .puf_secure_dft         (core_puf_secure_dft),
        .puf_int                (core_puf_int),

        .puf_req                (core_puf_req),
        .puf_gnt                (core_puf_gnt),
        .puf_data               (core_puf_data),
        .puf_challenge          (core_puf_challenge),

        // PTRNG IP
        .ptrng0_penable        (core_ptrng0_penable),
        .ptrng0_psel           (core_ptrng0_psel),
        .ptrng0_pwrite         (core_ptrng0_pwrite),
        .ptrng0_paddr          (core_ptrng0_paddr),
        .ptrng0_pwdata         (core_ptrng0_pwdata),
        .ptrng0_pready         (core_ptrng0_pready),
        .ptrng0_prdata         (core_ptrng0_prdata),

        .ptrng0_red_enable     (core_ptrng0_red_enable),
        .ptrng0_arb_output     (core_ptrng0_arb_output),
        .ptrng0_dns_output     (core_ptrng0_dns_output),
        .ptrng0_int            (core_ptrng0_int),
        .ptrng0_alarm_red      (core_ptrng0_alarm_red),
        .ptrng0_alarm          (core_ptrng0_alarm),
        .ptrng0_cfg_lock       (core_ptrng0_cfg_lock),

        // PTRNG 1 APB slave bus
        .ptrng1_penable        (core_ptrng1_penable),
        .ptrng1_psel           (core_ptrng1_psel),
        .ptrng1_pwrite         (core_ptrng1_pwrite),
        .ptrng1_paddr          (core_ptrng1_paddr),
        .ptrng1_pwdata         (core_ptrng1_pwdata),
        .ptrng1_pready         (core_ptrng1_pready),
        .ptrng1_prdata         (core_ptrng1_prdata),

        .ptrng1_red_enable     (core_ptrng1_red_enable),
        .ptrng1_arb_output     (core_ptrng1_arb_output),
        .ptrng1_dns_output     (core_ptrng1_dns_output),
        .ptrng1_int            (core_ptrng1_int),
        .ptrng1_alarm_red      (core_ptrng1_alarm_red),
        .ptrng1_alarm          (core_ptrng1_alarm),
        .ptrng1_cfg_lock       (core_ptrng1_cfg_lock),

        // PTRNG direct HW access to entropy
        .ptrng_req             (core_bd_ptrng_req),
        .ptrng_gnt             (core_bd_ptrng_gnt),
        .ptrng_data            (core_bd_ptrng_data),

        // SECURE CLOCK IP
        .sc_penable            (core_sc_penable),
        .sc_psel               (core_sc_psel),
        .sc_pwrite             (core_sc_pwrite),
        .sc_paddr              (core_sc_paddr),
        .sc_pwdata             (core_sc_pwdata),
        .sc_pready             (core_sc_pready),
        .sc_prdata             (core_sc_prdata),

        .sc_alea               (core_sc_alea),
        .sc_alarm_fm           (core_sc_alarm_fm),

        // SHIELD IP
        .shield_psel           (core_shield_psel),
        .shield_penable        (core_shield_penable),
        .shield_pwrite         (core_shield_pwrite),
        .shield_paddr          (core_shield_paddr),
        .shield_pwdata         (core_shield_pwdata),
        .shield_pready         (core_shield_pready),
        .shield_prdata         (core_shield_prdata),

        // SHIELD IP 2
        .shield_2_psel         (core_shield_2_psel),
        .shield_2_penable      (core_shield_2_penable),
        .shield_2_pwrite       (core_shield_2_pwrite),
        .shield_2_paddr        (core_shield_2_paddr),
        .shield_2_pwdata       (core_shield_2_pwdata),
        .shield_2_pready       (core_shield_2_pready),
        .shield_2_prdata       (core_shield_2_prdata),

        .shield_cfg_lock       (core_shield_cfg_lock),
        .shield_red_enable     (core_shield_red_enable),
        .shield_alarm_red      (core_shield_alarm_red),
        .shield_alarm          (core_shield_alarm),

        .ld_reset_n            (core_ld_reset_n),
        .ld_set_n              (core_ld_set_n),
        .ld_alm                (core_ld_alm),
        .ld_dft                (core_ld_dft),

        .empd_alarm            (core_empd_alarm),
        .empd_bad_init_data    (core_empd_bad_init_data),
        .empd_init_ena         (core_empd_init_ena),
        .empd_set_n            (core_empd_set_n),

        // Power manager
        .pm_analog_out         (bd_analog_out),
        .pm_vref_1v0_0         (bd_vref_1v0),
        .pm_bg_test            (core_pm_bg_test),
        .pm_vdd_2v5_0_ena      (core_pm_vdd_2v5_0_ena),
        .pm_vdd_1v7_0_ena      (core_pm_vdd_1v7_0_ena),
        .pm_vdd_1v7_1_ena      (core_pm_vdd_1v7_1_ena),
        .pm_vref_1v0_0_ena     (core_pm_vref_1v0_0_ena),
        .pm_vdd_1v2_0_ctrl_imax(core_pm_vdd_1v2_0_ctrl_imax),
        .pm_vdd_2v5_0_stby     (core_pm_vdd_2v5_0_stby),
        .pm_tr_vdd_ana_1       (core_pm_tr_vdd_ana_1),
        .pm_tr_vdd_ana_2       (core_pm_tr_vdd_ana_2),
        .pm_tr_vdd_1v2_int     (core_pm_tr_vdd_1v2_int),
        .pm_tr_vdd_1v2_0       (core_pm_tr_vdd_1v2_0),
        .pm_tr_vdd_2v5_0       (core_pm_tr_vdd_2v5_0),
        .pm_tr_vdd_1v7_0       (core_pm_tr_vdd_1v7_0),
        .pm_tr_vdd_1v7_1       (core_pm_tr_vdd_1v7_1),
        .pm_tr_vref_1v0_0      (core_pm_tr_vref_1v0_0),
        .pm_vdd_1v2_shift      (core_pm_vdd_1v2_shift),
        .pm_vdd_1v7_shift      (core_pm_vdd_1v7_shift),
        .pm_porlow_1v2         (core_pm_porlow_1v2),
        .pm_porlow_1v7         (core_pm_porlow_1v7),
        .pm_rfu                (core_pm_rfu),
        .pm_sl_vdd_1v2_0_ena   (core_pm_sl_vdd_1v2_0_ena),
        .pm_sl_vdd_2v5_0_ena   (core_pm_sl_vdd_2v5_0_ena),
        .pm_sl_vdd_1v7_0_ena   (core_pm_sl_vdd_1v7_0_ena),
        .pm_sl_vdd_1v7_1_ena   (core_pm_sl_vdd_1v7_1_ena),

        .por_n_vdd_1v2_0       (core_por_n_vdd_1v2_0),
        .por_n_vdd_2v5_0       (core_por_n_vdd_2v5_0),
        .por_n_vdd_1v7_0       (core_por_n_vdd_1v7_0),
        .por_n_vdd_1v7_1       (core_por_n_vdd_1v7_1),

        // Voltage monitor
        .mon_vcc_ena           (core_mon_vcc_ena),
        .mon_vcc_low_flag      (core_mon_vcc_low_flag),
        .mon_vcc_low_flag_not  (core_mon_vcc_low_flag_not),
        .mon_vcc_high_flag     (core_mon_vcc_high_flag),
        .mon_vcc_high_flag_not (core_mon_vcc_high_flag_not),

        // Glitch detector
        .gd_vcc_clear          (core_gd_vcc_clear),
        .gd_vcc_test           (core_gd_vcc_test),
        .gd_vcc_flag_neg       (core_gd_vcc_flag_neg),
        .gd_vcc_flag_neg_not   (core_gd_vcc_flag_neg_not),
        .gd_vcc_flag_pos       (core_gd_vcc_flag_pos),
        .gd_vcc_flag_pos_not   (core_gd_vcc_flag_pos_not),

        // Temperature sensor
        .ts_clear_high         (core_ts_clear_high),
        .ts_clear_low          (core_ts_clear_low),
        .ts_ena                (core_ts_ena),
        .ts_test               (core_ts_test),
        .ts_flag_high          (core_ts_flag_high),
        .ts_flag_high_not      (core_ts_flag_high_not),
        .ts_flag_low           (core_ts_flag_low),
        .ts_flag_low_not       (core_ts_flag_low_not),

        // Test interface and control
        .bd_debug_mode         (core_bd_debug_mode),
        .bd_ctrl_pm_analog_out (core_bd_ctrl_pm_analog_out),
        .bd_ctrl_pm_dig_out    (core_bd_ctrl_pm_dig_out),
        .pm_dig_out            (core_bd_pm_dig_out)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // eFuse
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // eFuse is controlled from registers
    // PORB must be connected to 2.5V domain
    // Power ports are in RTL to align with .lib, .db
    // PD team requirement is to see 1'b1 in netlist

    tassic_efuse tassic_efuse_i_0 (
        .efuse_dout             (core_efuse0_dout),
        .efuse_enb              (core_efuse0_enb),
        .efuse_read             (core_efuse0_read),
        .efuse_program          (core_efuse0_program),
        .efuse_addr             (core_efuse0_addr),

        .scan_mode              (core_scan_mode)
    );

    tassic_efuse tassic_efuse_i_1 (
        .efuse_dout             (core_efuse1_dout),
        .efuse_enb              (core_efuse1_enb),
        .efuse_read             (core_efuse1_read),
        .efuse_program          (core_efuse1_program),
        .efuse_addr             (core_efuse1_addr),

        .scan_mode              (core_scan_mode)
    );

    tassic_efuse tassic_efuse_i_2 (
        .efuse_dout             (core_efuse2_dout),
        .efuse_enb              (core_efuse2_enb),
        .efuse_read             (core_efuse2_read),
        .efuse_program          (core_efuse2_program),
        .efuse_addr             (core_efuse2_addr),

        .scan_mode              (core_scan_mode)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // OTP Subsystem
    ///////////////////////////////////////////////////////////////////////////////////////////////
    otpss_top #(
        .G_NUM_DMIS             (C_OTP_NUM_DMIS),
        .G_DMI_RIGHTS           (C_OTP_DMI_RIGHTS),
        .G_AHB_RIGHTS           (C_OTP_AHB_RIGHTS),
        .G_LOCK_KEY             (C_LOCK_KEY)
    ) otpss_top_i (
        // Clock and Reset
        .clk_sys                (clk_sys_otp),
        .rst                    (rst_otp),

        // AHB Interface
        .ahb_hsel               (otp_ahb_hsel),
        .ahb_hwrite             (otp_ahb_hwrite),
        .ahb_hsize              (otp_ahb_hsize),
        .ahb_htrans             (otp_ahb_htrans),
        .ahb_haddr              (otp_ahb_haddr),
        .ahb_hwdata             (otp_ahb_hwdata),
        .ahb_hready_in          (otp_ahb_hready_in),
        .ahb_hrdata             (otp_ahb_hrdata),
        .ahb_hready             (otp_ahb_hready),

        // DMI Interface
        .dmi_req                (otp_dmi_req),
        .dmi_gnt                (otp_dmi_gnt),
        .dmi_wdata              (otp_dmi_wdata),
        .dmi_rdata              (otp_dmi_rdata),
        .dmi_address            (otp_dmi_address),
        .dmi_opcode             (otp_dmi_opcode),
        .dmi_error              (otp_dmi_error),

        // Other
        .int_otpss              (int_otp),
        .otpss_rev_code         (otp_rev_code),
        .scan_mode              (otp_scan_mode),
        .lock_bus               (otp_lock_bus),
        .vdd_2v5_en             (core_pm_vdd_2v5_0_ena),
        .bit_flip_err           (otp_bit_flip_err),
        .rubbish                (otp_rubbish),

        // power connectors
        // Rising edge VDD_2 to PENVDD2_VDD2 shall meet min 'tvdens' which
        // is 0 ns, according to OTP documentation, can be directly tied to
        // VDD_2 (2.5 V) on PD level!

        // PD team requirement is to see 1'b1 in netlist
        .PENVDD2_VDD2           (otp_PENVDD2_VDD2)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Wake-up detector
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tassic_wake_up_detector tassic_wake_up_detector_i (
        .scan_mode              (core_scan_mode),
        .por_n_vdd_1v2          (core_por_n_vdd_1v2_0),

        // CSN input to Wake-up detector is in VCC domain. In PD, there is extra bodning surface
        // from PAD6 in M3.
        .pad6                   (pad6_3v3),

        .pm_on_clr              (pm_on_clr),
        .wake_up_clr            (wake_up_clr),
        .wake_up                (wake_up)

`ifndef SYNTHESIS
        ,
        .vdd_3v3                (vdd_3v3),
        .vdd_1v2_0              (vdd_1v2),
        .vss                    (vss_3v3)
`endif
    );


///////////////////////////////////////////////////////////////////////////////////////////////
// Power management modeling without UPF
///////////////////////////////////////////////////////////////////////////////////////////////

// 2V5 voltage domain
//      Simulation - Controlled by pm_vdd_2v5_ena
//      Synthesis  - PnR requested to be tied to 1
`ifdef SYNTHESIS
    // assign vdd_2v5           = 1'b1;
    assign efuse_PORB           = 1'b1;
    assign otp_PENVDD2_VDD2     = 1'b1;
`else
    // 2.5V VDD signal handling for sim purposes
    // VDD_2v5 tracks its power enable bit!
    assign vdd_2v5              = (i_bedrock.pm_vdd_2v5_0_ena) ? 1'b1 : 1'b0;
    assign efuse_PORB           = vdd_2v5;
    assign otp_PENVDD2_VDD2     = vdd_2v5;
`endif

// 1V7 voltage doamin
//      Simulation - Controlled by pm_vdd_1v7_ena
//      Synthesis  - PnR requested to be tied to 1


endmodule
