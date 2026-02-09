/**************************************************************************************************
* Pad Control - Control of pads 1 - 24
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_pad_control import tassic_pkg::*; #(
        parameter G_TPDI_WIDTH        = 4
    )(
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
        input  logic                            iddq_mode,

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
        // GPO pads (in TEST_MODE)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [4:0]                      test_gpo,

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

    logic       production_mode_n;
    logic       production_mode;

    logic [3:0] tpdi_doe;

    // PAD control (muxed with scan mode)
    logic       pad_cfg_spi_pd_scan;
    logic [1:0] pad_cfg_spi_ds_scan;
    logic       pad_cfg_spi_smt_scan;
    logic       pad_cfg_spi_sdo_pd_scan;
    logic       pad_cfg_tpdi_pd_scan;
    logic [1:0] pad_cfg_tpdi_ds_scan;
    logic       pad_cfg_tpdi_smt_scan;
    logic [1:0] pad_cfg_gpo_ds_scan;

    assign tpdi_doe = ~tpdi_doen;
    assign production_mode_n = scan_mode | test_mode | flash_test_mode;
    assign production_mode = !production_mode_n;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Muxing pad control with fixed values in scan mode!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Disable any pull downs in scan mode
    assign pad_cfg_spi_pd_scan = scan_mode ? 1'b0 : pad_cfg_spi_pd;
    assign pad_cfg_tpdi_pd_scan = scan_mode ? 1'b0 : pad_cfg_tpdi_pd;
    assign pad_cfg_spi_sdo_pd_scan = scan_mode ? 1'b0 : pad_cfg_spi_sdo_pd;

    // Make pads fastest possible. We don't care about EM in scan mode, we need good timing
    assign pad_cfg_spi_ds_scan = scan_mode ? C_TASSIC_PAD_DS_18_P_0 : pad_cfg_spi_ds;
    assign pad_cfg_tpdi_ds_scan = scan_mode ? C_TASSIC_PAD_DS_18_P_0 : pad_cfg_tpdi_ds;
    assign pad_cfg_gpo_ds_scan = scan_mode ? C_TASSIC_PAD_DS_18_P_0 : pad_cfg_gpo_ds;

    // Configure Smitt Trigger
    assign pad_cfg_spi_smt_scan = scan_mode ? C_TASSIC_PAD_SMT_SCAN : pad_cfg_spi_smt;
    assign pad_cfg_tpdi_smt_scan = scan_mode ? C_TASSIC_PAD_SMT_SCAN : pad_cfg_tpdi_smt;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    //
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 1
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign scan_mode_from_pad   = pad1_di;

    assign pad1_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[1] : 1'b0;
    assign pad1_cfg[C_PAD_PU]   = 1'b0;
    assign pad1_cfg[C_PAD_PD]   = 1'b1;
    assign pad1_cfg[C_PAD_SMT]  = 1'b1;
    assign pad1_cfg[C_PAD_IE]   = 1'b1;
    assign pad1_cfg[C_PAD_DR1]  = 1'b0;
    assign pad1_cfg[C_PAD_DR0]  = 1'b0;
    assign pad1_cfg[C_PAD_OE]   = 1'b0;
    assign pad1_cfg[C_PAD_DO]   = 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 2
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign flash_test_mode      = pad2_di;

    assign pad2_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[2] : 1'b0;
    assign pad2_cfg[C_PAD_PU]   = 1'b0;
    assign pad2_cfg[C_PAD_PD]   = 1'b1;
    assign pad2_cfg[C_PAD_SMT]  = 1'b1;
    assign pad2_cfg[C_PAD_IE]   = 1'b1;
    assign pad2_cfg[C_PAD_DR1]  = 1'b0;
    assign pad2_cfg[C_PAD_DR0]  = 1'b0;
    assign pad2_cfg[C_PAD_OE]   = 1'b0;
    assign pad2_cfg[C_PAD_DO]   = 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 3
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_ss_sdi_inst (
        .a      (pad3_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_en),

        .y      (ss_sdi)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_en_inst (
        .a      (1'b0),
        .b      (pad3_di),
        .sel    (scan_mode_scan_en),

        .y      (scan_en)
    );

    assign pad3_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[3] : 1'b0;
    assign pad3_cfg[C_PAD_PU]   = 1'b0;
    assign pad3_cfg[C_PAD_PD]   = pad_cfg_spi_pd_scan;
    assign pad3_cfg[C_PAD_SMT]  = pad_cfg_spi_smt_scan;
    assign pad3_cfg[C_PAD_IE]   = 1'b1;
    assign pad3_cfg[C_PAD_DR1]  = 1'b0;     // Input only, Drive strength not needed!
    assign pad3_cfg[C_PAD_DR0]  = 1'b0;     // Input only, Drive strength not needed!
    assign pad3_cfg[C_PAD_OE]   = 1'b0;
    assign pad3_cfg[C_PAD_DO]   = 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 4
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_rst_inst (
        .a      (1'b0),
        .b      (pad4_di),
        .sel    (scan_mode_scan_rst),

        .y      (scan_rst)
    );

    assign pad4_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[4] : 1'b0;
    assign pad4_cfg[C_PAD_PU]   = 1'b0;
    assign pad4_cfg[C_PAD_PD]   = pad_cfg_spi_sdo_pd_scan;
    assign pad4_cfg[C_PAD_SMT]  = 1'b1;
    assign pad4_cfg[C_PAD_IE]   = 1'b1;
    assign pad4_cfg[C_PAD_DR1]  = pad_cfg_spi_ds_scan[1];
    assign pad4_cfg[C_PAD_DR0]  = pad_cfg_spi_ds_scan[0];
    assign pad4_cfg[C_PAD_OE]   = scan_mode_scan_rst ? 1'b0 : ss_sdo_oe;
    assign pad4_cfg[C_PAD_DO]   = ss_sdo;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 5
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_ss_sck_inst (
        .a      (pad5_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_clk_slow),

        .y      (ss_sck)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_clk_slow_inst (
        .a      (1'b0),
        .b      (pad5_di),
        .sel    (scan_mode_scan_clk_slow),

        .y      (scan_clk_slow)
    );

    assign pad5_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[5] : 1'b0;
    assign pad5_cfg[C_PAD_PU]   = 1'b0;
    assign pad5_cfg[C_PAD_PD]   = pad_cfg_spi_pd_scan;
    assign pad5_cfg[C_PAD_SMT]  = pad_cfg_spi_smt_scan;
    assign pad5_cfg[C_PAD_IE]   = 1'b1;
    assign pad5_cfg[C_PAD_DR1]  = 1'b0;     // Input only, Drive strength not needed!
    assign pad5_cfg[C_PAD_DR0]  = 1'b0;     // Input only, Drive strength not needed!
    assign pad5_cfg[C_PAD_OE]   = 1'b0;
    assign pad5_cfg[C_PAD_DO]   = 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 6
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
        ) clk_mux_ss_csn_inst (
        .a      (pad6_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_spc),

        .y      (ss_csn)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_spc_inst (
        .a      (1'b0),
        .b      (pad6_di),
        .sel    (scan_mode_scan_spc),

        .y      (scan_spc)
    );

    assign pad6_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[6] : 1'b0;
    assign pad6_cfg[C_PAD_PU]   = scan_mode_scan_spc ? 1'b0 : 1'b1;
    assign pad6_cfg[C_PAD_PD]   = 1'b0;
    assign pad6_cfg[C_PAD_SMT]  = pad_cfg_spi_smt_scan;
    assign pad6_cfg[C_PAD_IE]   = 1'b1;
    assign pad6_cfg[C_PAD_DR1]  = 1'b0;     // Input only, Drive strength not needed!
    assign pad6_cfg[C_PAD_DR0]  = 1'b0;     // Input only, Drive strength not needed!
    assign pad6_cfg[C_PAD_OE]   = 1'b0;
    assign pad6_cfg[C_PAD_DO]   = 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 7
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
        ) clk_mux_sel_ext_clk_inst (
        .a      (pad7_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_edt),

        .y      (sel_ext_clk)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_edt_inst (
        .a      (1'b0),
        .b      (pad7_di),
        .sel    (scan_mode_scan_edt),

        .y      (scan_edt)
    );

    assign pad7_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[7] : 1'b0;
    assign pad7_cfg[C_PAD_PU]   = 1'b0;
    assign pad7_cfg[C_PAD_PD]   = scan_mode_scan_edt ? 1'b0 : 1'b1;
    assign pad7_cfg[C_PAD_SMT]  = 1'b0;
    assign pad7_cfg[C_PAD_IE]   = 1'b1;
    assign pad7_cfg[C_PAD_DR1]  = 1'b0;
    assign pad7_cfg[C_PAD_DR0]  = 1'b0;
    assign pad7_cfg[C_PAD_OE]   = 1'b0;
    assign pad7_cfg[C_PAD_DO]   = 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 8
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_ext_clk_inst (
        .a      (pad8_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_clk_fast),

        .y      (ext_clk)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_clk_fast_inst (
        .a      (1'b0),
        .b      (pad8_di),
        .sel    (scan_mode_scan_clk_fast),

        .y      (scan_clk_fast)
    );

    assign pad8_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[8] : 1'b0;
    assign pad8_cfg[C_PAD_PU]   = 1'b0;
    assign pad8_cfg[C_PAD_PD]   = scan_mode_scan_clk_fast ? 1'b0 : 1'b1;
    assign pad8_cfg[C_PAD_SMT]  = 1'b1;
    assign pad8_cfg[C_PAD_IE]   = 1'b1;
    assign pad8_cfg[C_PAD_DR1]  = 1'b0;     // Input only, Drive strength not needed!
    assign pad8_cfg[C_PAD_DR0]  = 1'b0;     // Input only, Drive strength not needed!
    assign pad8_cfg[C_PAD_OE]   = 1'b0;
    assign pad8_cfg[C_PAD_DO]   = 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 12
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_in_1_inst (
        .a      (1'b0),
        .b      (pad12_di),
        .sel    (scan_mode_scan_in_0),

        .y      (scan_in_0)
    );

    assign pad12_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[12] : 1'b0;
    assign pad12_cfg[C_PAD_PU]   = 1'b0;
    assign pad12_cfg[C_PAD_PD]   = 1'b0;
    assign pad12_cfg[C_PAD_SMT]  = 1'b1;
    assign pad12_cfg[C_PAD_IE]   = scan_mode_scan_in_0 ? 1'b1 : 1'b0;
    assign pad12_cfg[C_PAD_DR1]  = pad_cfg_tpdi_ds[1];     // Drive strength can be non-muxed since
    assign pad12_cfg[C_PAD_DR0]  = pad_cfg_tpdi_ds[0];     // pin is input in scan mode!
    assign pad12_cfg[C_PAD_OE]   = scan_mode_scan_in_0 ? 1'b0 : 1'b1;
    assign pad12_cfg[C_PAD_DO]   = tpdi_rdy;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 13
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_tpdi_clk_inst (
        .a      (pad13_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_out_0),

        .y      (tpdi_clk)
    );

    assign pad13_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[13] : 1'b0;
    assign pad13_cfg[C_PAD_PU]   = 1'b0;
    assign pad13_cfg[C_PAD_PD]   = pad_cfg_tpdi_pd_scan;
    assign pad13_cfg[C_PAD_SMT]  = pad_cfg_tpdi_smt_scan;
    assign pad13_cfg[C_PAD_IE]   = scan_mode_scan_out_0 ? 1'b0 : 1'b1;
    assign pad13_cfg[C_PAD_DR1]  = C_TASSIC_PAD_DS_18_P_0[1];    // No need to configure DS by user.
    assign pad13_cfg[C_PAD_DR0]  = C_TASSIC_PAD_DS_18_P_0[0];    // tpdi_clk is input.
    assign pad13_cfg[C_PAD_OE]   = scan_mode_scan_out_0 ? 1'b1 : 1'b0;
    assign pad13_cfg[C_PAD_DO]   = scan_mode_scan_out_0 ? scan_out_0 : 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 14
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_tpdi_din_3_inst (
        .a      (pad14_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_in_1),

        .y      (tpdi_din[3])
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_in_2_inst (
        .a      (1'b0),
        .b      (pad14_di),
        .sel    (scan_mode_scan_in_1),

        .y      (scan_in_1)
    );

    assign pad14_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[14] : 1'b0;
    assign pad14_cfg[C_PAD_PU]   = 1'b0;
    assign pad14_cfg[C_PAD_PD]   = pad_cfg_tpdi_pd_scan;
    assign pad14_cfg[C_PAD_SMT]  = pad_cfg_tpdi_smt_scan;
    assign pad14_cfg[C_PAD_IE]   = 1'b1;
    assign pad14_cfg[C_PAD_DR1]  = pad_cfg_tpdi_ds[1];     // No need to mux with scan mode, input
    assign pad14_cfg[C_PAD_DR0]  = pad_cfg_tpdi_ds[0];     // in scan mode !
    assign pad14_cfg[C_PAD_OE]   = scan_mode_scan_in_1 ? 1'b0 : tpdi_doe[3];
    assign pad14_cfg[C_PAD_DO]   = tpdi_dout[3];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 15
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_tpdi_din_2_inst (
        .a      (pad15_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_out_1),

        .y      (tpdi_din[2])
    );

    assign pad15_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[15] : 1'b0;
    assign pad15_cfg[C_PAD_PU]   = 1'b0;
    assign pad15_cfg[C_PAD_PD]   = pad_cfg_tpdi_pd_scan;
    assign pad15_cfg[C_PAD_SMT]  = pad_cfg_tpdi_smt_scan;
    assign pad15_cfg[C_PAD_IE]   = scan_mode_scan_out_1 ? 1'b0 : 1'b1;
    assign pad15_cfg[C_PAD_DR1]  = pad_cfg_tpdi_ds_scan[1];
    assign pad15_cfg[C_PAD_DR0]  = pad_cfg_tpdi_ds_scan[0];
    assign pad15_cfg[C_PAD_OE]   = scan_mode_scan_out_1 ? 1'b1 : tpdi_doe[2];
    assign pad15_cfg[C_PAD_DO]   = scan_mode_scan_out_1 ? scan_out_1 : tpdi_dout[2];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 16
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_tpdi_din_1_inst (
        .a      (pad16_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_in_2),

        .y      (tpdi_din[1])
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_in_3_inst (
        .a      (1'b0),
        .b      (pad16_di),
        .sel    (scan_mode_scan_in_2),

        .y      (scan_in_2)
    );

    assign pad16_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[16] : 1'b0;
    assign pad16_cfg[C_PAD_PU]   = 1'b0;
    assign pad16_cfg[C_PAD_PD]   = pad_cfg_tpdi_pd_scan;
    assign pad16_cfg[C_PAD_SMT]  = pad_cfg_tpdi_smt_scan;
    assign pad16_cfg[C_PAD_IE]   = 1'b1;
    assign pad16_cfg[C_PAD_DR1]  = pad_cfg_tpdi_ds[1];     // No need to mux with scan mode, input
    assign pad16_cfg[C_PAD_DR0]  = pad_cfg_tpdi_ds[0];     // in scan mode !
    assign pad16_cfg[C_PAD_OE]   = scan_mode_scan_in_2 ? 1'b0 : tpdi_doe[1];
    assign pad16_cfg[C_PAD_DO]   = tpdi_dout[1];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 17
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_tpdi_din_0_inst (
        .a      (pad17_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_out_2),

        .y      (tpdi_din[0])
    );

    assign pad17_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[17] : 1'b0;
    assign pad17_cfg[C_PAD_PU]   = 1'b0;
    assign pad17_cfg[C_PAD_PD]   = pad_cfg_tpdi_pd_scan;
    assign pad17_cfg[C_PAD_SMT]  = pad_cfg_tpdi_smt_scan;
    assign pad17_cfg[C_PAD_IE]   = scan_mode_scan_out_2 ? 1'b0 : 1'b1;
    assign pad17_cfg[C_PAD_DR1]  = pad_cfg_tpdi_ds_scan[1];
    assign pad17_cfg[C_PAD_DR0]  = pad_cfg_tpdi_ds_scan[0];
    assign pad17_cfg[C_PAD_OE]   = scan_mode_scan_out_2 ? 1'b1 : tpdi_doe[0];
    assign pad17_cfg[C_PAD_DO]   = scan_mode_scan_out_2 ? scan_out_2 : tpdi_dout[0];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 18
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_tpdi_csn_inst (
        .a      (pad18_di),
        .b      (1'b0),
        .sel    (scan_mode_scan_in_3),

        .y      (tpdi_csn)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_in_4_inst (
        .a      (1'b0),
        .b      (pad18_di),
        .sel    (scan_mode_scan_in_3),

        .y      (scan_in_3)
    );

    assign pad18_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[18] : 1'b0;
    assign pad18_cfg[C_PAD_PU]   = scan_mode_scan_in_3 ? 1'b0 : 1'b1;
    assign pad18_cfg[C_PAD_PD]   = 1'b0;
    assign pad18_cfg[C_PAD_SMT]  = pad_cfg_tpdi_smt_scan;
    assign pad18_cfg[C_PAD_IE]   = 1'b1;
    assign pad18_cfg[C_PAD_DR1]  = 1'b0;
    assign pad18_cfg[C_PAD_DR0]  = 1'b0;
    assign pad18_cfg[C_PAD_OE]   = 1'b0;
    assign pad18_cfg[C_PAD_DO]   = 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 19
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_fss_spi_cs_inst (
        .a      (1'b0),
        .b      (pad19_di),
        .sel    (flash_test_mode),

        .y      (fss_spi_cs)
    );

    assign pad19_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[19] : 1'b0;
    assign pad19_cfg[C_PAD_PU]   = 1'b0;
    assign pad19_cfg[C_PAD_PD]   = flash_test_mode ? 1'b1 : 1'b0;
    assign pad19_cfg[C_PAD_SMT]  = (flash_test_mode) ? 1'b1 : 1'b0;
    assign pad19_cfg[C_PAD_IE]   = (flash_test_mode) ? 1'b1 : 1'b0;
    assign pad19_cfg[C_PAD_DR1]  = pad_cfg_gpo_ds_scan[1];
    assign pad19_cfg[C_PAD_DR0]  = pad_cfg_gpo_ds_scan[0];
    assign pad19_cfg[C_PAD_OE]   = (scan_mode_scan_out_3 | test_mode) ? 1'b1 : 1'b0;
    assign pad19_cfg[C_PAD_DO]   = scan_mode_scan_out_3 ? scan_out_3 :
                                   (test_mode & gpo_0_en) ? test_gpo[0] : 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 20
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_in_5_inst (
        .a      (1'b0),
        .b      (pad20_di),
        .sel    (scan_mode_scan_in_4),

        .y      (scan_in_4)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_fss_spi_clk_inst (
        .a      (1'b0),
        .b      (pad20_di),
        .sel    (flash_test_mode),

        .y      (fss_spi_clk)
    );

    assign pad20_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[20] : 1'b0;
    assign pad20_cfg[C_PAD_PU]   = 1'b0;
    assign pad20_cfg[C_PAD_PD]   = flash_test_mode ? 1'b1 : 1'b0;
    assign pad20_cfg[C_PAD_SMT]  = (flash_test_mode | scan_mode_scan_in_4) ? 1'b1 : 1'b0;
    assign pad20_cfg[C_PAD_IE]   = (flash_test_mode | scan_mode_scan_in_4) ? 1'b1 : 1'b0;
    assign pad20_cfg[C_PAD_DR1]  = pad_cfg_gpo_ds_scan[1];
    assign pad20_cfg[C_PAD_DR0]  = pad_cfg_gpo_ds_scan[0];
    assign pad20_cfg[C_PAD_OE]   = (scan_mode_scan_in_4) ? 1'b0 :
                                             (test_mode) ? 1'b1 :
                                                           1'b0 ;
    assign pad20_cfg[C_PAD_DO]   = (test_mode & gpo_1_en) ? test_gpo[1] : 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 21
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_fss_spi_sdi_inst (
        .a      (1'b0),
        .b      (pad21_di),
        .sel    (flash_test_mode),

        .y      (fss_spi_sdi)
    );

    assign pad21_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[21] : 1'b0;
    assign pad21_cfg[C_PAD_PU]   = 1'b0;
    assign pad21_cfg[C_PAD_PD]   = (flash_test_mode) ? 1'b1 : 1'b0;
    assign pad21_cfg[C_PAD_SMT]  = (flash_test_mode) ? 1'b1 : 1'b0;
    assign pad21_cfg[C_PAD_IE]   = (flash_test_mode) ? 1'b1 : 1'b0;
    assign pad21_cfg[C_PAD_DR1]  = pad_cfg_gpo_ds_scan[1];
    assign pad21_cfg[C_PAD_DR0]  = pad_cfg_gpo_ds_scan[0];
    assign pad21_cfg[C_PAD_OE]   = (scan_mode_scan_out_4 | test_mode) ? 1'b1 : 1'b0;
    assign pad21_cfg[C_PAD_DO]   = scan_mode_scan_out_4 ? scan_out_4 :
                                   (test_mode & gpo_2_en) ? test_gpo[2] : 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 22
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_scan_in_6_inst (
        .a      (1'b0),
        .b      (pad22_di),
        .sel    (scan_mode_scan_in_5),

        .y      (scan_in_5)
    );

    assign pad22_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[22] : 1'b0;
    assign pad22_cfg[C_PAD_PU]   = 1'b0;
    assign pad22_cfg[C_PAD_PD]   = 1'b0;
    assign pad22_cfg[C_PAD_SMT]  = (scan_mode_scan_in_5) ? 1'b1 : 1'b0;
    assign pad22_cfg[C_PAD_IE]   = (scan_mode_scan_in_5) ? 1'b1 : 1'b0;
    assign pad22_cfg[C_PAD_DR1]  = (flash_test_mode) ? C_TASSIC_PAD_DS_18_P_0[1] : pad_cfg_gpo_ds_scan[1];
    assign pad22_cfg[C_PAD_DR0]  = (flash_test_mode) ? C_TASSIC_PAD_DS_18_P_0[0] : pad_cfg_gpo_ds_scan[0];
    assign pad22_cfg[C_PAD_OE]   = (scan_mode_scan_in_5) ? 1'b0 :
                                   (production_mode | test_mode) ? 1'b1 :
                                   (flash_test_mode) ? fss_spi_sdo_flag : 1'b0;
    assign pad22_cfg[C_PAD_DO]   = (test_mode & gpo_3_en) ? test_gpo[3] : fss_spi_sdo;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 23
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign pad23_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[23] : 1'b0;
    assign pad23_cfg[C_PAD_PU]   = 1'b0;
    assign pad23_cfg[C_PAD_PD]   = 1'b0;
    assign pad23_cfg[C_PAD_SMT]  = 1'b0;
    assign pad23_cfg[C_PAD_IE]   = 1'b0;
    assign pad23_cfg[C_PAD_DR1]  = pad_cfg_gpo_ds_scan[1];
    assign pad23_cfg[C_PAD_DR0]  = pad_cfg_gpo_ds_scan[0];
    assign pad23_cfg[C_PAD_OE]   = 1'b1;

    assign pad23_cfg[C_PAD_DO]   = scan_mode_scan_out_5 ? scan_out_5 :
                                      (flash_test_mode) ? test_flash_rfu :
                                                          test_gpo[4] ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PAD 24
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign test_mode             = pad24_di;

    assign pad24_cfg[C_PAD_IDDQ] = (iddq_mode) ? pad_cfg_iddq[24] : 1'b0;
    assign pad24_cfg[C_PAD_PU]   = 1'b0;
    assign pad24_cfg[C_PAD_PD]   = 1'b1;
    assign pad24_cfg[C_PAD_SMT]  = 1'b1;
    assign pad24_cfg[C_PAD_IE]   = 1'b1;
    assign pad24_cfg[C_PAD_DR1]  = 1'b0;
    assign pad24_cfg[C_PAD_DR0]  = 1'b0;
    assign pad24_cfg[C_PAD_OE]   = 1'b0;
    assign pad24_cfg[C_PAD_DO]   = 1'b0;

endmodule

