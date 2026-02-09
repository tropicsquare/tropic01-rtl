/**************************************************************************************************
* Security Center - Rubbish generator
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_alarm_logic import sec_cntr_pkg::*; import soc_ctrl_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys,
        input  logic                            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [C_NUM_ALARM_CHANNELS-1:0] alarm_status_hwset,
        input  logic [C_NUM_ALARM_CHANNELS-1:0] alarm_status,
        input  logic [C_NUM_ALARM_CHANNELS-1:0] alarm_rst_en,
        input  logic [C_NUM_ALARM_CHANNELS-1:0] alarm_mbist_en,
        input  logic [C_NUM_ALARM_CHANNELS-1:0] alarm_set,
        input  logic                            alarm_set_we,
        input  logic [C_NUM_ALARM_CHANNELS-1:0] alarm_unmask,

        input  logic [C_NUM_ALARM_CHANNELS-1:0] int_ena_a,
        input  logic [C_NUM_ALARM_CHANNELS-1:0] int_ena_b,
        input  logic [C_NUM_ALARM_CHANNELS-1:0] int_ena_c,

        input  logic [C_SCTRL_UTRESET_BITS-1:0] alarm_rst_mask,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Alarm inputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            ptrng1_alarm_red,
        input  logic                            ptrng1_alarm,
        input  logic                            ptrng0_alarm_red,
        input  logic                            ptrng0_alarm,
        input  logic                            sc_alarm_fm,
        input  logic                            shield_alarm_red,
        input  logic                            shield_alarm,
        input  logic                            mon_vcc_low_flag,
        input  logic                            mon_vcc_low_flag_not,
        input  logic                            mon_vcc_high_flag,
        input  logic                            mon_vcc_high_flag_not,
        input  logic                            gd_vcc_flag_neg,
        input  logic                            gd_vcc_flag_neg_not,
        input  logic                            gd_vcc_flag_pos,
        input  logic                            gd_vcc_flag_pos_not,
        input  logic                            ts_flag_high,
        input  logic                            ts_flag_high_not,
        input  logic                            ts_flag_low,
        input  logic                            ts_flag_low_not,
        input  logic                            ld_alm,
        input  logic                            empd_alarm,
        input  logic                            cpuss_alert_minor,
        input  logic                            cpuss_alert_major_internal,
        input  logic                            cpuss_alert_major_bus,
        input  logic                            cpuss_double_fault_seen,
        input  logic                            macandd_bit_flip,
        input  logic                            scb_bit_flip_err,
        input  logic                            cpb_bit_flip_err,
        input  logic                            spect_bit_flip_err,
        input  logic                            fss_bit_flip_err,
        input  logic                            edb_bit_flip_err,
        input  logic                            kdb_bit_flip_err,
        input  logic                            otp_bit_flip_err,
        input  logic                            socctrl_bit_flip_err,
        input  logic                            lc_ctrl_alarm,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interrupt outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            int_scnt_a,
        output logic                            int_scnt_b,
        output logic                            int_scnt_c,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // MBIST trigger
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            mbist_clr_req,
        input  logic                            mbist_clr_gnt,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Peripheral resets
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [C_SCTRL_UTRESET_BITS-1:0] periph_rst_by_alarm
    );

    logic [C_NUM_ALARM_CHANNELS-1:0]            alarm_raw;
    logic [C_NUM_ALARM_CHANNELS-1:0]            alarm_buffered;
    logic [C_NUM_ALARM_CHANNELS-1:0]            alarm_unmasked;

    logic [C_NUM_ALARM_CHANNELS-1:0]            int_vect_a;
    logic [C_NUM_ALARM_CHANNELS-1:0]            int_vect_b;
    logic [C_NUM_ALARM_CHANNELS-1:0]            int_vect_c;

    logic [C_NUM_ALARM_CHANNELS-1:0]            alarm_rst_per_channel;
    logic [C_SCTRL_UTRESET_BITS-1:0]            alarm_rst_per_periph;

    logic [C_NUM_ALARM_CHANNELS-1:0]            mbist_start_mask;

    logic [C_NUM_ALARM_CHANNELS-1:0]            alarm_set_gated;

    genvar i;

    typedef enum logic [2:0] {
        S_IDLE  = 3'b001,
        S_REQ   = 3'b010,
        S_GNT   = 3'b100
    } t_mbist_clr_req_fsm;

    t_mbist_clr_req_fsm curr_state;
    t_mbist_clr_req_fsm next_state;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Concat alarms into vector
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign alarm_raw[C_ALM_CHN_PTRNG0_ALARM_RED] = ptrng0_alarm_red;
    assign alarm_raw[C_ALM_CHN_PTRNG0_ALARM    ] = ptrng0_alarm;
    assign alarm_raw[C_ALM_CHN_PTRNG1_ALARM_RED] = ptrng1_alarm_red;
    assign alarm_raw[C_ALM_CHN_PTRNG1_ALARM    ] = ptrng1_alarm;
    assign alarm_raw[C_ALM_CHN_SC_ALARM        ] = sc_alarm_fm;
    assign alarm_raw[C_ALM_CHN_SHIELD_ALARM_RED] = shield_alarm_red;
    assign alarm_raw[C_ALM_CHN_SHIELD_ALARM    ] = shield_alarm;
    assign alarm_raw[C_ALM_CHN_MON_VCC_LOW     ] = mon_vcc_low_flag;
    assign alarm_raw[C_ALM_CHN_MON_VCC_LOW_N   ] = mon_vcc_low_flag_not;
    assign alarm_raw[C_ALM_CHN_MON_VCC_HIGH    ] = mon_vcc_high_flag;
    assign alarm_raw[C_ALM_CHN_MON_VCC_HIGH_N  ] = mon_vcc_high_flag_not;
    assign alarm_raw[C_ALM_CHN_GD_VCC_NEG      ] = gd_vcc_flag_neg;
    assign alarm_raw[C_ALM_CHN_GD_VCC_NEG_N    ] = gd_vcc_flag_neg_not;
    assign alarm_raw[C_ALM_CHN_GD_VCC_POS      ] = gd_vcc_flag_pos;
    assign alarm_raw[C_ALM_CHN_GD_VCC_POS_N    ] = gd_vcc_flag_pos_not;
    assign alarm_raw[C_ALM_CHN_TS_HIGH         ] = ts_flag_high;
    assign alarm_raw[C_ALM_CHN_TS_HIGH_N       ] = ts_flag_high_not;
    assign alarm_raw[C_ALM_CHN_TS_LOW          ] = ts_flag_low;
    assign alarm_raw[C_ALM_CHN_TS_LOW_N        ] = ts_flag_low_not;
    assign alarm_raw[C_ALM_CHN_LD              ] = ld_alm;
    assign alarm_raw[C_ALM_CHN_EMPD            ] = empd_alarm;
    assign alarm_raw[C_ALM_CHN_CPU_MINOR       ] = cpuss_alert_minor;
    assign alarm_raw[C_ALM_CHN_CPU_MAJOR_INT   ] = cpuss_alert_major_internal;
    assign alarm_raw[C_ALM_CHN_CPU_MAJOR_BUS   ] = cpuss_alert_major_bus;
    assign alarm_raw[C_ALM_CHN_CPU_DOUBLE_FAULT] = cpuss_double_fault_seen;
    assign alarm_raw[C_ALM_CHN_MACANDD_BIT_FLIP] = macandd_bit_flip;
    assign alarm_raw[C_ALM_CHN_SCB_BIT_FLIP    ] = scb_bit_flip_err;
    assign alarm_raw[C_ALM_CHN_CPB_BIT_FLIP    ] = cpb_bit_flip_err;
    assign alarm_raw[C_ALM_CHN_SPECT_BIT_FLIP  ] = spect_bit_flip_err;
    assign alarm_raw[C_ALM_CHN_FSS_BIT_FLIP    ] = fss_bit_flip_err;
    assign alarm_raw[C_ALM_CHN_EDB_BIT_FLIP    ] = edb_bit_flip_err;
    assign alarm_raw[C_ALM_CHN_KDB_BIT_FLIP    ] = kdb_bit_flip_err;
    assign alarm_raw[C_ALM_CHN_OTP_BIT_FLIP    ] = otp_bit_flip_err;
    assign alarm_raw[C_ALM_CHN_SOCCTRL_BIT_FLIP] = socctrl_bit_flip_err;
    assign alarm_raw[C_ALM_CHN_LC_CTRL]          = lc_ctrl_alarm;

    generate
        for (i = 0; i < C_NUM_ALARM_CHANNELS; i++) begin : alarm_chn_frontend

            ///////////////////////////////////////////////////////////////////////////////////////
            // - Convert to correct polarity
            // - Add masking to avoid random behavior from un-initialized sensors (X prop in sim)
            ///////////////////////////////////////////////////////////////////////////////////////
            gate_and_2 gate_and_2_inst (
                .a          (alarm_raw[i] ^ C_ALM_CHNS_POLARITY[i]),
                .b          (alarm_unmask[i]),

                .y          (alarm_unmasked[i])
            );

            ///////////////////////////////////////////////////////////////////////////////////////
            // There are two types of alarms:
            //  - Synchronous - No need to synchronize, only pass through don't touch buffer to
            //                  avoid boundry optimizations.
            //  - Asynchronous - Resynchronize
            ///////////////////////////////////////////////////////////////////////////////////////
            if (C_ALM_CHNS_ASYNCHRONOUS[i]) begin : async_alarm

                sig_sync sig_sync_inst(
                    .clk        (clk_sys),
                    .rst        (rst),
                    .data_in    (alarm_unmasked[i]),

                    .data_out   (alarm_buffered[i])
                );

            end else begin : sync_alarm

                prim_buf #(
                    .Width      (1)
                ) prim_buf_alarm_inst (
                    .in_i       (alarm_unmasked[i]),
                    .out_o      (alarm_buffered[i])
                );

            end

        end
    endgenerate;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Add SW_SET option
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign alarm_set_gated = (alarm_set_we) ? alarm_set : '0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Negate based on polarity
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (i = 0; i < C_NUM_ALARM_CHANNELS; i++) begin
            assign alarm_status_hwset[i] = (alarm_buffered[i]) |
                                           (alarm_set_gated[i]);
        end
    endgenerate;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt generation
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign int_vect_a = alarm_status & int_ena_a;
    assign int_vect_b = alarm_status & int_ena_b;
    assign int_vect_c = alarm_status & int_ena_c;

    sec_cntr_or_reduction #(
        .G_WIDTH        (C_NUM_ALARM_CHANNELS)
    ) sec_cntr_or_reduction_int_a_inst (
        .a              (int_vect_a),
        .z              (int_scnt_a)
    );

    sec_cntr_or_reduction #(
        .G_WIDTH        (C_NUM_ALARM_CHANNELS)
    ) sec_cntr_or_reduction_int_b_inst (
        .a              (int_vect_b),
        .z              (int_scnt_b)
    );

    sec_cntr_or_reduction #(
        .G_WIDTH        (C_NUM_ALARM_CHANNELS)
    ) sec_cntr_or_reduction_int_c_inst (
        .a              (int_vect_c),
        .z              (int_scnt_c)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Reset of peripherals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign alarm_rst_per_channel = alarm_status & alarm_rst_en;

    for (i = 0; i < C_SCTRL_UTRESET_BITS; i++) begin

        sec_cntr_or_reduction #(
            .G_WIDTH        (C_NUM_ALARM_CHANNELS)
        ) sec_cntr_or_reduction_inst (
            .a              (alarm_rst_per_channel),
            .z              (alarm_rst_per_periph[i])
        );

        assign periph_rst_by_alarm[i] = alarm_rst_mask[i] & alarm_rst_per_periph[i];

    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Trigger of MBIST engine
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Decode request to trigger MBIST engine
    assign mbist_start_mask = alarm_mbist_en & alarm_status;

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            curr_state <= S_IDLE;
            mbist_clr_req <= 1'b0;
        end else begin
            case (curr_state)
            S_IDLE:
            begin
                if (|mbist_start_mask) begin
                    curr_state <= S_REQ;
                    mbist_clr_req <= 1'b1;
                end
            end

            S_REQ:
            begin
                if (mbist_clr_gnt) begin
                    curr_state <= S_GNT;
                    mbist_clr_req <= 1'b0;
                end
            end

            S_GNT:
            begin
                if (!mbist_clr_gnt) begin
                    curr_state <= S_IDLE;
                end
            end

            default:
            begin
                curr_state <= S_IDLE;
            end
            endcase;
        end
    end;

endmodule