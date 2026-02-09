/**************************************************************************************************
* GPO multiplexor
*   - Muxing observation signals
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_gpo_mux (
        input   logic                           rst,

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
        // Observed outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [4:0]                      test_gpo
    );

    // GPO0
    // For clock mux tree, muxt be power of 2!
    localparam int              C_NUM_CLOCKS = 64;
    logic [C_NUM_CLOCKS-1:0]    gpo0_clocks_in;
    logic                       gpo0_muxed;
    logic [3:0]                 gpo0_ripple_out;
    logic                       gpo0_divided;

    // GPO2
    logic                       test_gpo_2_i;
    logic                       analog_arb_out_sel;
    logic                       analog_arb_out_ptrng_1_sel;
    logic                       analog_arb_out_muxed;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // GPO0 - Use Balanced delay muxing since we observe clocks here. Use Mux tree.
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        gpo0_clocks_in = '0;
        gpo0_clocks_in[6'b000001] = gpo_0_val;
        gpo0_clocks_in[6'b000010] = bd_osc_out;
        gpo0_clocks_in[6'b000011] = bd_clk_in;
        gpo0_clocks_in[6'b000100] = bd_clk_stealed;
        gpo0_clocks_in[6'b000101] = clk_sys_bus;
        gpo0_clocks_in[6'b000110] = clk_sys_cpu;
        gpo0_clocks_in[6'b000111] = clk_sys_mem;
        gpo0_clocks_in[6'b001000] = clk_sys_per;
        gpo0_clocks_in[6'b001001] = clk_sys_mbist;
        gpo0_clocks_in[6'b001010] = clk_sys_tpdi;
        gpo0_clocks_in[6'b001011] = clk_sys_ss;
        gpo0_clocks_in[6'b001100] = clk_sys_mad;
        gpo0_clocks_in[6'b001101] = clk_sys_spect;
        gpo0_clocks_in[6'b001110] = clk_sys_fss;
        gpo0_clocks_in[6'b001111] = clk_sys_scnt;
        gpo0_clocks_in[6'b010000] = clk_sys_otp;
        gpo0_clocks_in[6'b010001] = clk_sys_kdb;
        gpo0_clocks_in[6'b010010] = clk_sys_edb;
        gpo0_clocks_in[6'b010011] = clk_sys_scb;
        gpo0_clocks_in[6'b010100] = clk_sys_cpb;
        gpo0_clocks_in[6'b010101] = clk_sys_shield;
        gpo0_clocks_in[6'b010110] = clk_sys_puf;
        gpo0_clocks_in[6'b010111] = clk_sys_trng_1;
        gpo0_clocks_in[6'b011000] = clk_sys_trng_2;
        gpo0_clocks_in[6'b011001] = clk_sys_scs;

        gpo0_clocks_in[6'b011010] = clk_sys_mad_stealed;
        gpo0_clocks_in[6'b011011] = clk_sys_spect_stealed;
        gpo0_clocks_in[6'b011100] = clk_sys_cpb_stealed;
        gpo0_clocks_in[6'b011101] = clk_sys_scb_stealed;
        gpo0_clocks_in[6'b011110] = clk_sys_fss_stealed;
        gpo0_clocks_in[6'b011111] = clk_sys_kdb_stealed;
        gpo0_clocks_in[6'b100000] = clk_sys_edb_stealed;

        gpo0_clocks_in[6'b110000] = clk_sys_em;

        gpo0_clocks_in[6'b111110] = rng_clk_ref_out_1;
        gpo0_clocks_in[6'b111111] = rng_clk_ref_out_2;
    end

    clk_mux_tree #(
        .G_NUM_CLOCKS           (C_NUM_CLOCKS)
    ) clk_mux_tree_inst (
        .clk_in                 (gpo0_clocks_in),
        .sel                    (gpo_0_src),

        .clk_out                (gpo0_muxed)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Ripple counter divider by 2, 4, 8 and 16
    ///////////////////////////////////////////////////////////////////////////////////////////
    ripple_cnt_out #(
        .G_WIDTH                (4)
    ) ripple_cnt_out_inst (
        .clk                    (gpo0_muxed),
        .rst                    (rst),

        .y                      (gpo0_ripple_out)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Another clock mux tree: Choose between divided clocks by 2,4,8 and 16
    ///////////////////////////////////////////////////////////////////////////////////////////
    clk_mux_tree #(
        .G_NUM_CLOCKS           (4)
    ) clk_mux_tree_div_inst (
        .clk_in                 (gpo0_ripple_out),
        .sel                    (gpo_0_div_fact),

        .clk_out                (gpo0_divided)
    );

    // Choose between:
    //      - Non-divided clock
    //      - Divided clock

    clk_mux #(
        .G_FPGA_TYPE ("LOGIC")
        ) clk_mux_clk_div_en_inst (
        .a      (gpo0_muxed),
        .b      (gpo0_divided),
        .sel    (gpo_0_div_en),

        .y      (test_gpo[0])
    );


    ///////////////////////////////////////////////////////////////////////////////////////////
    // GPO1 - No clock -> No need for balanced delay mux
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (gpo_1_src)
        6'b000000: test_gpo[1] = 1'b0;
        6'b000001: test_gpo[1] = gpo_1_val;
        6'b000010: test_gpo[1] = por_n_vdd_1v2_0;
        6'b000011: test_gpo[1] = cpuss_alert_minor;
        6'b000100: test_gpo[1] = cpuss_alert_major_internal;
        6'b000101: test_gpo[1] = shield_alarm_red;
        6'b000110: test_gpo[1] = ptrng0_alarm_red;
        6'b000111: test_gpo[1] = ptrng0_alarm;
        6'b001000: test_gpo[1] = ptrng1_alarm_red;
        6'b001001: test_gpo[1] = ptrng1_alarm;
        6'b001010: test_gpo[1] = shield_alarm;
        6'b001011: test_gpo[1] = sc_alarm_fm;
        6'b001100: test_gpo[1] = cpuss_alert_major_bus;
        6'b001101: test_gpo[1] = ld_alm;
        6'b001110: test_gpo[1] = empd_alarm;
        6'b001111: test_gpo[1] = cpuss_double_fault_seen;
        6'b010000: test_gpo[1] = macandd_bit_flip;
        6'b010001: test_gpo[1] = scb_bit_flip_err;
        6'b010010: test_gpo[1] = cpb_bit_flip_err;
        6'b010011: test_gpo[1] = spect_bit_flip_err;
        6'b010100: test_gpo[1] = fss_bit_flip_err;
        6'b010101: test_gpo[1] = edb_bit_flip_err;
        6'b010110: test_gpo[1] = kdb_bit_flip_err;
        6'b010111: test_gpo[1] = otp_bit_flip_err;
        6'b011000: test_gpo[1] = socctrl_bit_flip_err;
        default:   test_gpo[1] = 1'b0;
        endcase
    end


    ///////////////////////////////////////////////////////////////////////////////////////////
    // GPO2 - Only analog arbiter output might be good to be balanced delay
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (gpo_2_src)
            6'b000000: test_gpo_2_i = 1'b0;
            6'b000001: test_gpo_2_i = gpo_2_val;
            6'b000010: test_gpo_2_i = 1'b0;
            6'b000011: test_gpo_2_i = macandd_rbus_req;
            6'b000100: test_gpo_2_i = macandd_kbus_req;
            6'b000101: test_gpo_2_i = macandd_flash_req;
            6'b000110: test_gpo_2_i = macandd_cpb_req;
            6'b000111: test_gpo_2_i = 1'b0;
            6'b001000: test_gpo_2_i = 1'b0;
            6'b001001: test_gpo_2_i = 1'b0;
            6'b001010: test_gpo_2_i = mon_vcc_low_flag;
            6'b001011: test_gpo_2_i = mon_vcc_high_flag_not;
            6'b001100: test_gpo_2_i = gd_vcc_flag_neg;
            6'b001101: test_gpo_2_i = gd_vcc_flag_pos_not;
            6'b001110: test_gpo_2_i = ts_flag_high;
            6'b001111: test_gpo_2_i = ts_flag_low_not;
          //6'b010000: rng_arbiter_out_1 - See below
          //6'b010010: rng_arbiter_out_2 - See below
            6'b010010: test_gpo_2_i = puf_req;
            6'b010011: test_gpo_2_i = ptrng_req;

            6'b010100: test_gpo_2_i = scb_kbus_req;
            6'b010101: test_gpo_2_i = spect_kbus_req;
            6'b010110: test_gpo_2_i = fss_kbus_req;
            6'b010111: test_gpo_2_i = scb_rbus_req;
            6'b011000: test_gpo_2_i = spect_rbus_req;
            6'b011001: test_gpo_2_i = fss_rbus_req;
            6'b011010: test_gpo_2_i = otp_dmi_req[0];
            6'b011011: test_gpo_2_i = otp_dmi_req[1];
            6'b011100: test_gpo_2_i = scb_ci_req;
            6'b011101: test_gpo_2_i = spect_coi_req;
            6'b011110: test_gpo_2_i = macandd_coi_data_req;
            default:   test_gpo_2_i = 1'b0;
        endcase
    end

    assign analog_arb_out_sel = (gpo_2_src == 5'b10001 || gpo_2_src == 5'b10000) ? 1'b1 : 1'b0;
    assign analog_arb_out_ptrng_1_sel = (gpo_2_src == 5'b10001) ? 1'b1 : 1'b0;

    clk_mux #(
        .G_FPGA_TYPE ("LOGIC")
        ) clk_mux_gpo_2_trng_sel_1_inst (
        .a      (rng_arbiter_out_1),
        .b      (rng_arbiter_out_2),
        .sel    (analog_arb_out_ptrng_1_sel),

        .y      (analog_arb_out_muxed)
    );

    clk_mux #(
        .G_FPGA_TYPE ("LOGIC")
        ) clk_mux_gpo_2_trng_sel_2_inst (
        .a      (test_gpo_2_i),
        .b      (analog_arb_out_muxed),
        .sel    (analog_arb_out_sel),

        .y      (test_gpo[2])
    );


    ///////////////////////////////////////////////////////////////////////////////////////////
    // GPO3 - No balanced delay signals. This Arbiter Out is sampled, no need for balanced delay
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (gpo_3_src)
            6'b000000: test_gpo[3] = 1'b0;
            6'b000001: test_gpo[3] = gpo_3_val;
            6'b000010: test_gpo[3] = 1'b0;
            6'b000011: test_gpo[3] = macandd_rbus_gnt;
            6'b000100: test_gpo[3] = macandd_kbus_gnt;
            6'b000101: test_gpo[3] = macandd_flash_gnt;
            6'b000110: test_gpo[3] = macandd_cpb_gnt;
            6'b000111: test_gpo[3] = spect_rbus_gnt;
            6'b001000: test_gpo[3] = spect_kbus_gnt;
            6'b001001: test_gpo[3] = 1'b0;
            6'b001010: test_gpo[3] = mon_vcc_low_flag_not;
            6'b001011: test_gpo[3] = mon_vcc_high_flag;
            6'b001100: test_gpo[3] = gd_vcc_flag_neg_not;
            6'b001101: test_gpo[3] = gd_vcc_flag_pos;
            6'b001110: test_gpo[3] = ts_flag_high_not;
            6'b001111: test_gpo[3] = ts_flag_low;
            6'b010000: test_gpo[3] = ptrng0_arb_output;
            6'b010001: test_gpo[3] = ptrng1_arb_output;
            6'b010010: test_gpo[3] = puf_gnt;
            6'b010011: test_gpo[3] = ptrng_gnt;
            6'b010100: test_gpo[3] = scb_kbus_gnt;
            6'b010101: test_gpo[3] = spect_kbus_gnt;
            6'b010110: test_gpo[3] = fss_kbus_gnt;
            6'b010111: test_gpo[3] = scb_rbus_gnt;
            6'b011000: test_gpo[3] = spect_rbus_gnt;
            6'b011001: test_gpo[3] = fss_rbus_gnt;
            6'b011010: test_gpo[3] = otp_dmi_gnt[0];
            6'b011011: test_gpo[3] = otp_dmi_gnt[1];
            6'b011100: test_gpo[3] = scb_ci_gnt;
            6'b011101: test_gpo[3] = spect_coi_gnt;
            6'b011110: test_gpo[3] = macandd_coi_data_gnt;

            6'b100000: test_gpo[3] = cpuss_int[gpo_int_index];
            6'b100001: test_gpo[3] = puf_data[gpo_puf_index];
            6'b100010: test_gpo[3] = ptrng0_dns_output;
            6'b100011: test_gpo[3] = ptrng1_dns_output;
            6'b100100: test_gpo[3] = bd_pm_dig_out;
            6'b100101: test_gpo[3] = alarm_status[gpo_alarm_index];

            default:   test_gpo[3] = 1'b0;
        endcase
    end


    ///////////////////////////////////////////////////////////////////////////////////////////
    // GPO4 - Only directly controlled pin by SW
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        test_gpo[4] = gpo_4_val;
    end

endmodule

