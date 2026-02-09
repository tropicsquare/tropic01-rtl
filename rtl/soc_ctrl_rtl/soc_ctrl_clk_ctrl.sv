/**************************************************************************************************
* SoC controller - Clock controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*   Implements:
*       1. STAGE A - Muxing of oscillator output with external clock
*                  - Asynchronous clock mux (bd_osc_out and ext_clk are asynchronous)
*
*       2. STAGE B - Muxing of divided (by 2) and non-divided clock
*                  - Synchronous clock mux (divided and non-divided clocks are synchronous)
*
*       3. STAGE C - Muxing with scan_clk.
*                  - Simple mux with balanced delay (scan_mode is quasy-static signal)
*
*       4. Clock channels:
*           - If a bit of C_SCTRL_CLK_SRC_MASK=1, then clock channel has clock stealing support
*             and clokc mux between stealed and non-stealed clock is placed.
*           - Each channel has clock gate to enable/disable clocks on this channel.
*
**************************************************************************************************/

module soc_ctrl_clk_ctrl import soc_ctrl_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Bedrock interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reset already synchronized in Reset Controller
        input  logic                            rst,
        input  logic                            rst_n,
        input  logic                            rst_ext_clk,

        // Analog oscillator output (undivided)
        input  logic                            bd_osc_out,

        // Clock input (muxed with external / scan clock)
        output logic                            bd_clk_in,

        // Stealed clock
        input  logic                            bd_clk_stealed,

        // Random number generator (analog clock output)
        input  logic                            bd_rng_clk_ref_out_1,
        input  logic                            bd_rng_clk_ref_out_2,

        // Random number generator (digital clock input)
        output logic                            bd_rng_clk_ref_in_1,
        output logic                            bd_rng_clk_ref_in_2,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // External clock signals (from outside of chip)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            ext_clk,
        input  logic                            scan_clk_slow,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Enabling oscillator
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            sck_reqq_nreq,
        output logic                            bd_osc_en,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Test modes
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            sel_ext_clk,
        input  logic                            scan_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map configuration
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            soctrl_cfg_osc_en,
        input  logic                            soctrl_cfg_div_2,
        input  logic                            soctrl_cfg_sck_nreq_en,
        input  logic [C_SCTRL_CLK_EN_BITS-1:0]  soctrl_cfg_clk_en,
        input  logic [C_SCTRL_CLK_EN_BITS-1:0]  soctrl_cfg_clk_src,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Resets (per peripheral)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input logic                             rst_cpuss,
        input logic                             rst_mbist,
        input logic                             rst_tpdi,
        input logic                             rst_ss,
        input logic                             rst_mad,
        input logic                             rst_spect,
        input logic                             rst_spect_q,
        input logic                             rst_fss,
        input logic                             rst_seccntr,
        input logic                             rst_otp,
        input logic                             rst_edb,
        input logic                             rst_kdb,
        input logic                             rst_scb,
        input logic                             rst_cpb,
        input logic                             rst_n_shld,
        input logic                             rst_n_puf,
        input logic                             rst_n_trng_1,
        input logic                             rst_n_trng_2,
        input logic                             rst_n_scs,

        input logic                             rst_clk_ctrl,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Output clocks (per peripheral)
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

        output logic                            clk_sys
    );

    // Intermediate clock signals
    logic                                       clk_stage_a;
    logic                                       clk_stage_a_div2;
    logic                                       clk_stage_b;
    logic                                       clk_stage_c;

    genvar i;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Per peripheral gating signals (Each index corresponds to single clock channel)
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Clock sources: A - Non-stealed, B - Stealed
    logic [C_SCTRL_CLOCK_CHANNEL_CNT-1:0]       periph_clk_in_a;
    logic [C_SCTRL_CLOCK_CHANNEL_CNT-1:0]       periph_clk_in_b;

    // Clock source selector for each channel
    logic [C_SCTRL_CLOCK_CHANNEL_CNT-1:0]       chnl_src_d;
    logic [C_SCTRL_CLOCK_CHANNEL_CNT-1:0]       chnl_src_q;
    logic [C_SCTRL_CLOCK_CHANNEL_CNT-1:0]       chnl_src_q_scan;

    // Clock enable for each channel
    logic [C_SCTRL_CLOCK_CHANNEL_CNT-1:0]       chnl_en;

    // Clock outputs
    logic [C_SCTRL_CLOCK_CHANNEL_CNT-1:0]       periph_clk_out_ungated;
    logic [C_SCTRL_CLOCK_CHANNEL_CNT-1:0]       periph_clk_out;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // STAGE A:
    //  1. Oscillator output
    //  2. External clock from PAD
    //
    // Use glitch-free mux for two asynchronous clock sources since we might not have precise
    // control of ext_clk (e.g. if driven from external crystal).
    // For oscillator output, we have precise control, so we can disable it and mux it when
    // disabled, but lets rely on standard solution.
    //
    // Drawback of this solution, compared to simple clk_mux is following:
    //  1. 4 flops which are impossible to be scanned.
    //  2. 2 gating cells (OR+AND) in the first gating stage -> more complex clock tree.
    //  3. If clocks are enabled, then if we switch to second clock source, the first clock
    //     need to run for two/three more cycles before second clock are propagated to output.
    //
    // "sel_ext_clk" can be glitching, but this clock mux is fairly glitch resistant unless really
    //  ugly gltiches come regularly exactly right period (which we don't expect since this signal
    //  is derived from top level pads and changes only occasionally).
    ///////////////////////////////////////////////////////////////////////////////////////////////

    clk_mux_async clk_mux_async_stage_a_inst (
        .rst_a      (rst_clk_ctrl),
        .rst_b      (rst_ext_clk),
        .clk_a      (bd_osc_out),
        .clk_b      (ext_clk),
        .sel        (sel_ext_clk),

        .clk_out    (clk_stage_a)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // STAGE B:
    //  1. Divide clock by 2
    //  2. Choose between divided and non-divided clock
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_stage_a or posedge rst_clk_ctrl)
    begin
        if (rst_clk_ctrl) begin
            clk_stage_a_div2 <= 1'b0;
        end else begin
            clk_stage_a_div2 <= !clk_stage_a_div2;
        end
    end

    // No need to tie soctrl_cfg_div_2 in scan_mode, scan_clk is muxed to clock tree scheme
    // only in stage C!
    clk_mux_sync clk_mux_sync_stage_b_inst (
        .clk_a      (clk_stage_a),
        .clk_b      (clk_stage_a_div2),
        .sel        (soctrl_cfg_div_2),
        .rst        (rst_clk_ctrl),

        .clk_out    (clk_stage_b)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // STAGE C:
    //  Mux with scan clock.
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux clk_mux_stage_c_inst (
        .a      (clk_stage_b),
        .b      (scan_clk_slow),
        .sel    (scan_mode),

        .y      (clk_stage_c)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock channel mapping to bits of CLK_EN and CLK_SRC register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Clock source A
    generate
        for (i = 0; i < C_SCTRL_CLOCK_CHANNEL_CNT; i++) begin : g_clock_channel_map

            ///////////////////////////////////////////////////////////////////////////////////////
            // Input A
            ///////////////////////////////////////////////////////////////////////////////////////

            // EM needs at least 100 MHz frequency, thus we drive its Input A only from non-divided
            // clock, and we always select non-divided clock!
            // Input A of other clocks are stage C output
            if (i == C_CK_CHNL_EM) begin : g_channel_em
                assign periph_clk_in_a[i] = clk_stage_a;
            end else begin : g_channel_default
                assign periph_clk_in_a[i] = clk_stage_c;
            end

            ///////////////////////////////////////////////////////////////////////////////////////
            // Input B
            ///////////////////////////////////////////////////////////////////////////////////////

            // All channel inputs B are stealed!
            assign periph_clk_in_b[i] = bd_clk_stealed;

        end
    endgenerate;


    ///////////////////////////////////////////////////////////////////////////////////////
    // Channel enable mapping to CLK_EN
    //
    // Stall each peripheral clock for the cycle when its rst_* is active. This is to
    // relax the design timing and alow MCP 2 through all per peripheral "rst" signals.
    ///////////////////////////////////////////////////////////////////////////////////////

    assign chnl_en[C_CK_CHNL_BUS]               = soctrl_cfg_clk_en[C_SCTRL_BUS_CLK_BIT]        & (!rst_cpuss);
    assign chnl_en[C_CK_CHNL_CPU]               = soctrl_cfg_clk_en[C_SCTRL_CPU_CLK_BIT]        & (!rst_cpuss);
    assign chnl_en[C_CK_CHNL_MEM]               = soctrl_cfg_clk_en[C_SCTRL_MEM_CLK_BIT]        & (!rst_cpuss);
    assign chnl_en[C_CK_CHNL_PER]               = soctrl_cfg_clk_en[C_SCTRL_PER_CLK_BIT]        & (!rst_cpuss);
    assign chnl_en[C_CK_CHNL_TPDI]              = soctrl_cfg_clk_en[C_SCTRL_TPDI_CLK_BIT]       & (!rst_tpdi);
    assign chnl_en[C_CK_CHNL_SS]                = soctrl_cfg_clk_en[C_SCTRL_SS_CLK_BIT]         & (!rst_ss);
    assign chnl_en[C_CK_CHNL_MAD_STEALED]       = soctrl_cfg_clk_en[C_SCTRL_MAD_CLK_BIT]        & (!rst_mad);
    assign chnl_en[C_CK_CHNL_MAD]               = soctrl_cfg_clk_en[C_SCTRL_MAD_CLK_BIT]        & (!rst_mad);
    assign chnl_en[C_CK_CHNL_SPECT_STEALED]     = soctrl_cfg_clk_en[C_SCTRL_SPECT_CLK_BIT]      & (!rst_spect) & (!rst_spect_q);
    assign chnl_en[C_CK_CHNL_SPECT]             = soctrl_cfg_clk_en[C_SCTRL_SPECT_CLK_BIT]      & (!rst_spect) & (!rst_spect_q);
    assign chnl_en[C_CK_CHNL_CPB_STEALED]       = soctrl_cfg_clk_en[C_SCTRL_CPB_CLK_BIT]        & (!rst_cpb);
    assign chnl_en[C_CK_CHNL_CPB]               = soctrl_cfg_clk_en[C_SCTRL_CPB_CLK_BIT]        & (!rst_cpb);
    assign chnl_en[C_CK_CHNL_SCB_STEALED]       = soctrl_cfg_clk_en[C_SCTRL_SCB_CLK_BIT]        & (!rst_scb);
    assign chnl_en[C_CK_CHNL_SCB]               = soctrl_cfg_clk_en[C_SCTRL_SCB_CLK_BIT]        & (!rst_scb);
    assign chnl_en[C_CK_CHNL_SCNT]              = soctrl_cfg_clk_en[C_SCTRL_SECCNTR_CLK_BIT]    & (!rst_seccntr);
    assign chnl_en[C_CK_CHNL_MBIST]             = soctrl_cfg_clk_en[C_SCTRL_MBIST_CLK_BIT]      & (!rst_mbist);
    assign chnl_en[C_CK_CHNL_FSS_STEALED]       = soctrl_cfg_clk_en[C_SCTRL_FSS_CLK_BIT]        & (!rst_fss);
    assign chnl_en[C_CK_CHNL_FSS]               = soctrl_cfg_clk_en[C_SCTRL_FSS_CLK_BIT]        & (!rst_fss);
    assign chnl_en[C_CK_CHNL_OTP]               = soctrl_cfg_clk_en[C_SCTRL_OTP_CLK_BIT]        & (!rst_otp);
    assign chnl_en[C_CK_CHNL_KDB_STEALED]       = soctrl_cfg_clk_en[C_SCTRL_KDB_CLK_BIT]        & (!rst_kdb);
    assign chnl_en[C_CK_CHNL_KDB]               = soctrl_cfg_clk_en[C_SCTRL_KDB_CLK_BIT]        & (!rst_kdb);
    assign chnl_en[C_CK_CHNL_EDB_STEALED]       = soctrl_cfg_clk_en[C_SCTRL_EDB_CLK_BIT]        & (!rst_edb);
    assign chnl_en[C_CK_CHNL_EDB]               = soctrl_cfg_clk_en[C_SCTRL_EDB_CLK_BIT]        & (!rst_edb);
    assign chnl_en[C_CK_CHNL_SHIELD]            = soctrl_cfg_clk_en[C_SCTRL_SHIELD_CLK_BIT]     & rst_n_shld;
    assign chnl_en[C_CK_CHNL_PUF]               = soctrl_cfg_clk_en[C_SCTRL_PUF_CLK_BIT]        & rst_n_puf;
    assign chnl_en[C_CK_CHNL_TRNG_1]            = soctrl_cfg_clk_en[C_SCTRL_TRNG1_CLK_BIT]      & rst_n_trng_1;
    assign chnl_en[C_CK_CHNL_TRNG_2]            = soctrl_cfg_clk_en[C_SCTRL_TRNG2_CLK_BIT]      & rst_n_trng_2;
    assign chnl_en[C_CK_CHNL_SCS]               = soctrl_cfg_clk_en[C_SCTRL_SCS_CLK_BIT]        & rst_n_scs;
    assign chnl_en[C_CK_CHNL_EM]                = soctrl_cfg_clk_en[C_SCTRL_EM_CLK_BIT];


    ///////////////////////////////////////////////////////////////////////////////////////
    // Channel source mapping to CLK_SRC
    ///////////////////////////////////////////////////////////////////////////////////////

    // Only drive channels that actually have clock stealing implemented
    assign chnl_src_d[C_CK_CHNL_BUS]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_CPU]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_MEM]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_PER]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_TPDI]           = 1'b0;
    assign chnl_src_d[C_CK_CHNL_SS]             = 1'b0;
    assign chnl_src_d[C_CK_CHNL_MAD_STEALED]    = soctrl_cfg_clk_src[C_SCTRL_MAD_CLK_BIT];
    assign chnl_src_d[C_CK_CHNL_MAD]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_SPECT_STEALED]  = soctrl_cfg_clk_src[C_SCTRL_SPECT_CLK_BIT];
    assign chnl_src_d[C_CK_CHNL_SPECT]          = 1'b0;
    assign chnl_src_d[C_CK_CHNL_CPB_STEALED]    = soctrl_cfg_clk_src[C_SCTRL_CPB_CLK_BIT];
    assign chnl_src_d[C_CK_CHNL_CPB]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_SCB_STEALED]    = soctrl_cfg_clk_src[C_SCTRL_SCB_CLK_BIT];
    assign chnl_src_d[C_CK_CHNL_SCB]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_SCNT]           = 1'b0;
    assign chnl_src_d[C_CK_CHNL_MBIST]          = 1'b0;
    assign chnl_src_d[C_CK_CHNL_FSS_STEALED]    = soctrl_cfg_clk_src[C_SCTRL_FSS_CLK_BIT];
    assign chnl_src_d[C_CK_CHNL_FSS]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_OTP]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_KDB_STEALED]    = soctrl_cfg_clk_src[C_SCTRL_KDB_CLK_BIT];
    assign chnl_src_d[C_CK_CHNL_KDB]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_EDB_STEALED]    = soctrl_cfg_clk_src[C_SCTRL_EDB_CLK_BIT];
    assign chnl_src_d[C_CK_CHNL_EDB]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_SHIELD]         = 1'b0;
    assign chnl_src_d[C_CK_CHNL_PUF]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_TRNG_1]         = 1'b0;
    assign chnl_src_d[C_CK_CHNL_TRNG_2]         = 1'b0;
    assign chnl_src_d[C_CK_CHNL_SCS]            = 1'b0;
    assign chnl_src_d[C_CK_CHNL_EM]             = 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock channels implemenetation. Two types:
    //   1. Supports clock stealing:
    //          - Implement stealed/non-stealed mux
    //          - Implement enable/disable gating
    //   2. Does NOT support clock stealing:
    //          - Implement only enable/disable gating
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (i = 0; i < C_SCTRL_CLOCK_CHANNEL_CNT; i++) begin : g_clock_channel

            ///////////////////////////////////////////////////////////////////////////////////////
            // Channels WITH clock stealing support
            ///////////////////////////////////////////////////////////////////////////////////////
            if (C_SCTRL_CLOCK_CHANNEL_MASK[i] == 1'b1) begin : g_steal_enabled

                // We latch each enable to non-stealed clock. If non-stealed clock is low, then also
                // stealed clock will for sure be low! Latch is needed to perform glitch-free mux
                // between "stealed" and "non-stealed" clock. If non-stealed to stealed switch is
                // performed, then simple "clk_mux" will not be glitch free!

                // Following pragma needed according to Synopsys System Verilog guidelines:
                //synopsys async_set_reset "rst_n"
                always_latch
                begin
                    if (~rst_n) begin
                        chnl_src_q[i] = 1'b0;
                    end else if (!periph_clk_in_a[i]) begin
                        chnl_src_q[i] = chnl_src_d[i];
                    end
                end

                // Gate CLK_SRC in scan_mode
                //
                // In operation mode, we drive it by CLK_SRC signals from register map.
                // In scan mode, we drive it from non-stealed input which contains
                // scan_clk_slow!
                clk_mux clk_mux_chnl_src_sel_inst (
                    .a          (chnl_src_q[i]),
                    .b          (1'b0),

                    .sel        (scan_mode),

                    .y          (chnl_src_q_scan[i])
                );

                // Choose between stealed/non-stealed clock
                clk_mux clk_mux_inst (
                    .a          (periph_clk_in_a[i]),
                    .b          (periph_clk_in_b[i]),

                    .sel        (chnl_src_q_scan[i]),

                    .y          (periph_clk_out_ungated[i])
                );
            end

            ///////////////////////////////////////////////////////////////////////////////////////
            // Channels WITHOUT clock stealing support
            ///////////////////////////////////////////////////////////////////////////////////////
            if (C_SCTRL_CLOCK_CHANNEL_MASK[i] == 1'b0) begin : g_steal_disabled

                // Always choose Input A that is unstealed clock
                assign periph_clk_out_ungated[i] = periph_clk_in_a[i];

            end

            ///////////////////////////////////////////////////////////////////////////////////////
            // Final clock enable for given channel that is present for both stealed and
            // non-stealed channels.
            ///////////////////////////////////////////////////////////////////////////////////////
            clk_gate_latch_and_dft clk_gate_latch_and_dft_per_clock_enable_inst (
                .clk_en     (chnl_en[i]),
                .tst_en     (scan_mode),
                .clk_in     (periph_clk_out_ungated[i]),

                .clk_out    (periph_clk_out[i])
            );

        end
    endgenerate


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Channel output mapping
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign clk_sys_bus              = periph_clk_out[C_CK_CHNL_BUS];
    assign clk_sys_cpu              = periph_clk_out[C_CK_CHNL_CPU];
    assign clk_sys_mem              = periph_clk_out[C_CK_CHNL_MEM];
    assign clk_sys_per              = periph_clk_out[C_CK_CHNL_PER];
    assign clk_sys_tpdi             = periph_clk_out[C_CK_CHNL_TPDI];
    assign clk_sys_ss               = periph_clk_out[C_CK_CHNL_SS];
    assign clk_sys_mad_stealed      = periph_clk_out[C_CK_CHNL_MAD_STEALED];
    assign clk_sys_mad              = periph_clk_out[C_CK_CHNL_MAD];
    assign clk_sys_spect_stealed    = periph_clk_out[C_CK_CHNL_SPECT_STEALED];
    assign clk_sys_spect            = periph_clk_out[C_CK_CHNL_SPECT];
    assign clk_sys_cpb_stealed      = periph_clk_out[C_CK_CHNL_CPB_STEALED];
    assign clk_sys_cpb              = periph_clk_out[C_CK_CHNL_CPB];
    assign clk_sys_scb_stealed      = periph_clk_out[C_CK_CHNL_SCB_STEALED];
    assign clk_sys_scb              = periph_clk_out[C_CK_CHNL_SCB];
    assign clk_sys_scnt             = periph_clk_out[C_CK_CHNL_SCNT];
    assign clk_sys_mbist            = periph_clk_out[C_CK_CHNL_MBIST];
    assign clk_sys_fss_stealed      = periph_clk_out[C_CK_CHNL_FSS_STEALED];
    assign clk_sys_fss              = periph_clk_out[C_CK_CHNL_FSS];
    assign clk_sys_otp              = periph_clk_out[C_CK_CHNL_OTP];
    assign clk_sys_kdb_stealed      = periph_clk_out[C_CK_CHNL_KDB_STEALED];
    assign clk_sys_kdb              = periph_clk_out[C_CK_CHNL_KDB];
    assign clk_sys_edb_stealed      = periph_clk_out[C_CK_CHNL_EDB_STEALED];
    assign clk_sys_edb              = periph_clk_out[C_CK_CHNL_EDB];
    assign clk_sys_shield           = periph_clk_out[C_CK_CHNL_SHIELD];
    assign clk_sys_puf              = periph_clk_out[C_CK_CHNL_PUF];
    assign clk_sys_trng_1           = periph_clk_out[C_CK_CHNL_TRNG_1];
    assign clk_sys_trng_2           = periph_clk_out[C_CK_CHNL_TRNG_2];
    assign clk_sys_scs              = periph_clk_out[C_CK_CHNL_SCS];

    // EMPD is synthesized with netlist, but it is replaced with macro in PnR. EMPD is not scanned,
    // thus its clock are tied low in scan_mode.
    clk_mux clk_mux_clk_sys_empd_inst (
        .a          (periph_clk_out[C_CK_CHNL_EM]),
        .b          (1'b0),

        .sel        (scan_mode),

        .y          (clk_sys_em)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Muxing Scan clock to RNG clock inputs in Scan mode
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Note that when 'rng_ena' is set low, rng_clk_ref should instantly shut down! Bedrock wrapper
    // disables both 'rng_ena' in scan mode, thus bd_rng_clk_ref_out_1/2 should be low!

    clk_mux clk_mux_rng_clk_1_inst (
        .a          (bd_rng_clk_ref_out_1),
        .b          (scan_clk_slow),

        .sel        (scan_mode),

        .y          (bd_rng_clk_ref_in_1)
    );

    clk_mux clk_mux_rng_clk_2_inst (
        .a          (bd_rng_clk_ref_out_2),
        .b          (scan_clk_slow),

        .sel        (scan_mode),

        .y          (bd_rng_clk_ref_in_2)
    );

    // Note that when we go to scan mode, we immediately switch off rng_ena, which might cause
    // glitch on bd_rng_clk_ref_in_1/2, and at the same time, we switch the two muxes above to
    // scan_clock. Thus during the switch bd_rng_clk_ref_in_1/2 might actually contain glitch!
    //
    // Functionally, this does not mind, since we control, scan rest and make sure that flops
    // are in defined states. However, it might happen that Gate level sims will report some
    // min_pulse_width violations on flops clocked from bd_rng_clk_ref_in_1/2.


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Oscillator enable
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Enable oscillator from:
    //      - sck_reqq_nreq (gated by SCK_NREQ_EN)
    //      - OSC_EN
    assign bd_osc_en = ((sck_reqq_nreq & soctrl_cfg_sck_nreq_en) | (soctrl_cfg_osc_en));


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Propagation to outputs of remaining signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Clock for Clock stealer in Bedrock are given by output of stage C.
    // This allows dividing clock for bedrock by 2.
    assign bd_clk_in                    = clk_stage_c;

    // Free-running clock (always on)!
    assign clk_sys                      = clk_stage_c;

endmodule
