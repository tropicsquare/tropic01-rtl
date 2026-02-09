/**************************************************************************************************
* Security Center - Life-cycle controller FSM
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_lc_ctrl_fsm import sec_cntr_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                clk_sys,
        input  logic                rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Config
        input  logic [31:0]         provision_ctrl_w,
        input  logic                provision_ctrl_we,

        input  logic [31:0]         provision_val,

        // Status
        output logic                status_waiting,
        output logic                status_rdinpr,
        output logic                status_prinpr,
        output logic [7:0]          status_lcstate,

        input  logic [31:0]         refresh_wait_time,
        output logic [31:0]         refresh_cnt,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control of eFuse FSMs
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                op_req[3],
        input  logic                op_gnt[3],
        output logic                op_program[3],

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control/Status to/from Virgin gating
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Efuse output status signals
        input  logic                efuse_rdata_is_virgin[3],
        input  logic                efuse_rdata_is_consistent[3],

        // OTP status signals
        input  logic                otp_high_low_is_consistent,
        input  logic                otp_high_is_virgin,

        // OTP outputs to Virgin gating
        output logic [31:0]         otp_rdata,
        output logic                otp_rdata_low_valid,
        output logic                otp_rdata_high_valid,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI interface to OTP
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                dmi_req,
        input  logic                dmi_gnt,
        output logic [31:0]         dmi_wdata,
        input  logic [31:0]         dmi_rdata,
        output logic [12:0]         dmi_address,
        output logic [3:0]          dmi_opcode,
        input  logic                dmi_error,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control of CPU execution
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [3:0]          cpuss_fetch_enable_soc_ctrl,
        output logic [3:0]          cpuss_fetch_enable_gated,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                lc_ctrl_alarm_fsm,
        output logic                bit_flip_err
    );

    // Main FSM
    // Encoding generated with:
    // $ ./util/design/sparse-fsm-encode.py -d 4 -m 32 -n 11 \
    //      -s 2782170653 --language=sv
    //
    // Hamming distance histogram:
    //
    //  0: --
    //  1: --
    //  2: --
    //  3: --
    //  4: |||||||||||||||||||| (30.85%)
    //  5: |||||||||||| (19.35%)
    //  6: ||||||||||||||| (24.40%)
    //  7: |||||||| (12.70%)
    //  8: ||||| (8.87%)
    //  9: || (3.23%)
    // 10:  (0.60%)
    // 11: --
    //
    // Minimum Hamming distance: 4
    // Maximum Hamming distance: 10
    // Minimum Hamming weight: 1
    // Maximum Hamming weight: 9
    typedef enum logic [10:0] {
        ST_OFF                      = 11'b00100100001,

        ST_OTP_READ_HIGH_REQ        = 11'b00001000000,
        ST_OTP_READ_HIGH_GNT        = 11'b00010011111,

        ST_EFUSE_READ_0_REQ         = 11'b11011100000,
        ST_EFUSE_READ_0_GNT         = 11'b01001101110,
        ST_EFUSE_READ_1_REQ         = 11'b11111111001,
        ST_EFUSE_READ_1_GNT         = 11'b11100010001,
        ST_EFUSE_READ_2_REQ         = 11'b10000001010,
        ST_EFUSE_READ_2_GNT         = 11'b10001111100,

        ST_OTP_READ_LOW_REQ         = 11'b01100000010,
        ST_OTP_READ_LOW_GNT         = 11'b11101001100,

        ST_VIRGIN                   = 11'b11010011000,
        ST_DMI_ERROR                = 11'b01111010011,

        ST_ALARM_FIRE               = 11'b00111111110,
        ST_START_CPU                = 11'b10110000011,

        ST_REFRESH_WAIT             = 11'b01110010100,

        ST_PROGRAM_PREPARE_1        = 11'b10001100011,
        ST_PROGRAM_PREPARE_2        = 11'b11110101111,

        ST_PROGRAM_EFUSE_0_REQ      = 11'b01100111011,
        ST_PROGRAM_EFUSE_0_GNT      = 11'b00010110010,
        ST_PROGRAM_EFUSE_1_REQ      = 11'b01110001001,
        ST_PROGRAM_EFUSE_1_GNT      = 11'b11000110111,
        ST_PROGRAM_EFUSE_2_REQ      = 11'b11011010101,
        ST_PROGRAM_EFUSE_2_GNT      = 11'b01101110000,

        ST_PROGRAM_OTP_HIGH_WR_REQ  = 11'b11011001011,
        ST_PROGRAM_OTP_HIGH_WR_GNT  = 11'b00010101100,
        ST_PROGRAM_OTP_HIGH_PR_REQ  = 11'b11000101001,
        ST_PROGRAM_OTP_HIGH_PR_GNT  = 11'b11010000110,

        ST_PROGRAM_OTP_LOW_WR_REQ   = 11'b10111010000,
        ST_PROGRAM_OTP_LOW_WR_GNT   = 11'b10110110101,
        ST_PROGRAM_OTP_LOW_PR_REQ   = 11'b10000000101,
        ST_PROGRAM_OTP_LOW_PR_GNT   = 11'b10101011011
    } t_lc_ctrl_fsm;

    t_lc_ctrl_fsm                   curr_state;
    t_lc_ctrl_fsm                   next_state;

    // Refresh counter
    logic [31:0]                    refresh_cnt_d;
    logic [31:0]                    refresh_cnt_q;
    logic                           refresh_cnt_ce;
    logic                           refresh_cnt_zero;

    // DMI interface to OTP
    logic                           dmi_req_d;
    logic [31:0]                    dmi_wdata_d;
    logic [12:0]                    dmi_address_d;
    logic [3:0]                     dmi_opcode_d;
    logic                           dmi_ce;

    // Control of the CPU execution
    logic [3:0]                     cpuss_fetch_en_prov_q;
    logic [3:0]                     cpuss_fetch_en_prov_d;

    localparam logic[31:0]          C_FETCH_ENABLED    = 4'b0101;
    localparam logic[31:0]          C_FETCH_DISABLED   = 4'b1010;

    logic [3:0]                     cpuss_fetch_en_ctrl_d;
    logic [3:0]                     cpuss_fetch_en_ctrl_q;

    localparam logic[31:0]          C_FETCH_SRC_LC_CTRL   = 4'b0101;
    localparam logic[31:0]          C_FETCH_SRC_SOC_CTRL  = 4'b1010;

    logic                           state_ce;

    logic                           lc_ctrl_alarm_fsm_d;
    logic                           lc_ctrl_alarm_fsm_q;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        next_state = curr_state;

        case (curr_state)
        ST_OFF:
            if (dmi_error) begin
                next_state = ST_DMI_ERROR;
            end else begin
                next_state = ST_OTP_READ_HIGH_REQ;
            end

        ST_OTP_READ_HIGH_REQ:
            if (dmi_error) begin
                next_state = ST_DMI_ERROR;
            end else begin
                next_state = ST_OTP_READ_HIGH_GNT;
            end

        ST_OTP_READ_HIGH_GNT:
            next_state = ST_OTP_READ_LOW_REQ;

        ST_OTP_READ_LOW_REQ:
            if (dmi_error) begin
                next_state = ST_DMI_ERROR;
            end else begin
                next_state = ST_OTP_READ_LOW_GNT;
            end

        ST_OTP_READ_LOW_GNT:
            next_state = ST_EFUSE_READ_0_REQ;

        ST_EFUSE_READ_0_REQ:
            next_state = ST_EFUSE_READ_0_GNT;

        ST_EFUSE_READ_0_GNT:
            next_state = ST_EFUSE_READ_1_REQ;

        ST_EFUSE_READ_1_REQ:
            next_state = ST_EFUSE_READ_1_GNT;

        ST_EFUSE_READ_1_GNT:
            next_state = ST_EFUSE_READ_2_REQ;

        ST_EFUSE_READ_2_REQ:
            next_state = ST_EFUSE_READ_2_GNT;

        ST_EFUSE_READ_2_GNT:
            if (efuse_rdata_is_virgin[0] &
                efuse_rdata_is_virgin[1] &
                efuse_rdata_is_virgin[2] &
                otp_high_is_virgin       &
                otp_high_low_is_consistent)
            begin
                next_state = ST_VIRGIN;
            end else if (efuse_rdata_is_consistent[0] &
                         efuse_rdata_is_consistent[1] &
                         efuse_rdata_is_consistent[2] &
                         otp_high_low_is_consistent)
            begin
                next_state = ST_START_CPU;
            end else begin
                next_state = ST_ALARM_FIRE;
            end

        ST_VIRGIN:
            next_state = ST_PROGRAM_PREPARE_1;

        ST_DMI_ERROR:
            next_state = ST_ALARM_FIRE;

        ST_ALARM_FIRE:
            next_state = ST_START_CPU;

        ST_START_CPU:
            next_state = ST_REFRESH_WAIT;

        ST_REFRESH_WAIT:
            if (provision_ctrl_we) begin
                if (provision_ctrl_w == C_LC_PR_STEP_0) begin
                    next_state = ST_PROGRAM_PREPARE_1;
                end
            end else begin
                next_state = ST_EFUSE_READ_0_REQ;
            end

        ST_PROGRAM_PREPARE_1:
            if (provision_ctrl_we) begin
                if (provision_ctrl_w == C_LC_PR_STEP_1) begin
                    next_state = ST_PROGRAM_PREPARE_2;
                end else begin
                    next_state = ST_REFRESH_WAIT;
                end
            end

        ST_PROGRAM_PREPARE_2:
            if (provision_ctrl_we) begin
                if (provision_ctrl_w == C_LC_PR_STEP_2) begin
                    next_state = ST_PROGRAM_EFUSE_0_REQ;
                end else begin
                    next_state = ST_REFRESH_WAIT;
                end
            end

        ST_PROGRAM_EFUSE_0_REQ:
            next_state = ST_PROGRAM_EFUSE_0_GNT;

        ST_PROGRAM_EFUSE_0_GNT:
            next_state = ST_PROGRAM_EFUSE_1_REQ;

        ST_PROGRAM_EFUSE_1_REQ:
            next_state = ST_PROGRAM_EFUSE_1_GNT;

        ST_PROGRAM_EFUSE_1_GNT:
            next_state = ST_PROGRAM_EFUSE_2_REQ;

        ST_PROGRAM_EFUSE_2_REQ:
            next_state = ST_PROGRAM_EFUSE_2_GNT;

        ST_PROGRAM_EFUSE_2_GNT:
            next_state = ST_PROGRAM_OTP_HIGH_WR_REQ;


        ST_PROGRAM_OTP_HIGH_WR_REQ:
            next_state = ST_PROGRAM_OTP_HIGH_WR_GNT;

        ST_PROGRAM_OTP_HIGH_WR_GNT:
            next_state = ST_PROGRAM_OTP_HIGH_PR_REQ;

        ST_PROGRAM_OTP_HIGH_PR_REQ:
            next_state = ST_PROGRAM_OTP_HIGH_PR_GNT;

        ST_PROGRAM_OTP_HIGH_PR_GNT:
            next_state = ST_PROGRAM_OTP_LOW_WR_REQ;


        ST_PROGRAM_OTP_LOW_WR_REQ:
            next_state = ST_PROGRAM_OTP_LOW_WR_GNT;

        ST_PROGRAM_OTP_LOW_WR_GNT:
            next_state = ST_PROGRAM_OTP_LOW_PR_REQ;

        ST_PROGRAM_OTP_LOW_PR_REQ:
            next_state = ST_PROGRAM_OTP_LOW_PR_GNT;

        ST_PROGRAM_OTP_LOW_PR_GNT:
            next_state = ST_OTP_READ_HIGH_REQ;

        default:
            next_state = ST_OFF;

        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        state_ce                = '0;

        dmi_req_d               = dmi_req;
        dmi_wdata_d             = dmi_wdata;
        dmi_address_d           = dmi_address;
        dmi_opcode_d            = dmi_opcode;
        dmi_ce                  = '0;

        otp_rdata_low_valid     = '0;
        otp_rdata_high_valid    = '0;
        otp_rdata               = '0;

        op_req                  = {'0, '0, '0};
        op_program              = {'0, '0, '0};

        cpuss_fetch_en_prov_d   = cpuss_fetch_en_prov_q;
        cpuss_fetch_en_ctrl_d   = cpuss_fetch_en_ctrl_q;

        refresh_cnt_ce          = '0;
        refresh_cnt_d           = refresh_cnt - 1;

        status_waiting          = '0;
        status_rdinpr           = '0;
        status_prinpr           = '0;
        status_lcstate          = LC_STATE_PROVISIONED;

        lc_ctrl_alarm_fsm_d     = lc_ctrl_alarm_fsm_q;

        bit_flip_err            = 1'b0;

        case (curr_state)
        ST_OFF:
        begin
            status_rdinpr = 1'b1;

            state_ce = 1'b1;

        end

        ST_OTP_READ_HIGH_REQ:
        begin
            status_rdinpr = 1'b1;

            dmi_address_d = 13'h1FFC;
            dmi_opcode_d = C_DMI_OPCODE_READ;
            dmi_ce = 1'b1;

            if (dmi_gnt) begin
                dmi_req_d = 1'b0;
                otp_rdata_high_valid = 1'b1;
                otp_rdata = dmi_rdata;
                state_ce = 1'b1;
            end else begin
                dmi_req_d = 1'b1;
            end
        end

        ST_OTP_READ_HIGH_GNT:
        begin
            status_rdinpr = 1'b1;

            if (~dmi_gnt) begin
                state_ce = 1'b1;
            end
        end

        ST_OTP_READ_LOW_REQ:
        begin
            status_rdinpr = 1'b1;

            dmi_address_d = 13'h0;
            dmi_opcode_d = C_DMI_OPCODE_READ;
            dmi_ce = 1'b1;

            if (dmi_gnt) begin
                dmi_req_d = 1'b0;
                otp_rdata_low_valid = 1'b1;
                otp_rdata = dmi_rdata;
                state_ce = 1'b1;
            end else begin
                dmi_req_d = 1'b1;
            end
        end

        ST_OTP_READ_LOW_GNT:
        begin
            status_rdinpr = 1'b1;

            if (~dmi_gnt) begin
                state_ce = 1'b1;
            end
        end

        ST_EFUSE_READ_0_REQ:
        begin
            status_rdinpr = 1'b1;

            op_req[0] = 1'b1;
            if (op_gnt[0]) begin
                state_ce = 1'b1;
            end
        end

        ST_EFUSE_READ_0_GNT:
        begin
            status_rdinpr = 1'b1;

            if (~op_gnt[0]) begin
                state_ce = 1'b1;
            end
        end

        ST_EFUSE_READ_1_REQ:
        begin
            status_rdinpr = 1'b1;

            op_req[1] = 1'b1;
            if (op_gnt[1]) begin
                state_ce = 1'b1;
            end
        end

        ST_EFUSE_READ_1_GNT:
        begin
            status_rdinpr = 1'b1;

            if (~op_gnt[1]) begin
                state_ce = 1'b1;
            end
        end

        ST_EFUSE_READ_2_REQ:
        begin
            status_rdinpr = 1'b1;

            op_req[2] = 1'b1;
            if (op_gnt[2]) begin
                state_ce = 1'b1;
            end
        end

        ST_EFUSE_READ_2_GNT:
        begin
            status_rdinpr = 1'b1;

            if (~op_gnt[2]) begin
                state_ce = 1'b1;
            end
        end

        ST_VIRGIN:
        begin
            if (provision_ctrl_we && (provision_ctrl_w == C_LC_PR_STEP_0)) begin
                state_ce = 1'b1;
            end

            status_lcstate = LC_STATE_VIRGIN;
            cpuss_fetch_en_ctrl_d = C_FETCH_SRC_SOC_CTRL;
        end

        ST_DMI_ERROR:
        begin
            status_rdinpr = 1'b1;

            if (~dmi_gnt) begin
                state_ce = 1'b1;
            end
        end

        ST_ALARM_FIRE:
        begin
            status_rdinpr = 1'b1;
            lc_ctrl_alarm_fsm_d = 1'b1;

            state_ce = 1'b1;
        end

        ST_START_CPU:
        begin
            status_rdinpr = 1'b1;

            cpuss_fetch_en_prov_d = C_FETCH_ENABLED;
            cpuss_fetch_en_ctrl_d = C_FETCH_SRC_LC_CTRL;

            refresh_cnt_ce = 1'b1;
            refresh_cnt_d = refresh_wait_time;

            state_ce = 1'b1;
        end

        ST_REFRESH_WAIT:
        begin
            status_waiting = 1'b1;
            refresh_cnt_ce = 1'b1;

            if (refresh_cnt_zero) begin
                state_ce = 1'b1;
            end
        end

        ST_PROGRAM_PREPARE_1:
        begin
            if (provision_ctrl_we) begin
                state_ce = 1'b1;

                // In case we go back to refresh
                refresh_cnt_ce = 1'b1;
                refresh_cnt_d = refresh_wait_time;
            end

            status_prinpr = 1'b1;
        end

        ST_PROGRAM_PREPARE_2:
        begin
            if (provision_ctrl_we) begin
                state_ce = 1'b1;

                // In case we go back to refresh
                refresh_cnt_ce = 1'b1;
                refresh_cnt_d = refresh_wait_time;
            end

            status_prinpr = 1'b1;
        end

        ST_PROGRAM_EFUSE_0_REQ:
        begin
            status_prinpr = 1'b1;
            op_req[0] = 1'b1;
            op_program[0] = 1'b1;

            if (op_gnt[0]) begin
                state_ce = 1'b1;
            end
        end

        ST_PROGRAM_EFUSE_0_GNT:
        begin
            status_prinpr = 1'b1;

            if (!op_gnt[0]) begin
                state_ce = 1'b1;
            end
        end

        ST_PROGRAM_EFUSE_1_REQ:
        begin
            status_prinpr = 1'b1;
            op_req[1] = 1'b1;
            op_program[1] = 1'b1;

            if (op_gnt[1]) begin
                state_ce = 1'b1;
            end
        end

        ST_PROGRAM_EFUSE_1_GNT:
        begin
            status_prinpr = 1'b1;

            if (!op_gnt[1]) begin
                state_ce = 1'b1;
            end
        end

        ST_PROGRAM_EFUSE_2_REQ:
        begin
            status_prinpr = 1'b1;
            op_req[2] = 1'b1;
            op_program[2] = 1'b1;

            if (op_gnt[2]) begin
                state_ce = 1'b1;
            end
        end

        ST_PROGRAM_EFUSE_2_GNT:
        begin
            status_prinpr = 1'b1;

            if (!op_gnt[2]) begin
                state_ce = 1'b1;
            end
        end


        ST_PROGRAM_OTP_HIGH_WR_REQ:
        begin
            status_prinpr = 1'b1;

            dmi_address_d = 13'h1FFC;
            dmi_opcode_d = C_DMI_OPCODE_WRITE;
            dmi_wdata_d = provision_val;
            dmi_ce = 1'b1;

            if (dmi_gnt) begin
                dmi_req_d = 1'b0;
                state_ce = 1'b1;
            end else begin
                dmi_req_d = 1'b1;
            end
        end

        ST_PROGRAM_OTP_HIGH_WR_GNT:
        begin
            status_prinpr = 1'b1;

            if (~dmi_gnt) begin
                state_ce = 1'b1;
            end
        end

        ST_PROGRAM_OTP_HIGH_PR_REQ:
        begin
            status_prinpr = 1'b1;

            dmi_address_d = 13'h1FFC;
            dmi_opcode_d = C_DMI_OPCODE_PROGRAM;
            dmi_wdata_d = provision_val;
            dmi_ce = 1'b1;

            if (dmi_gnt) begin
                dmi_req_d = 1'b0;
                state_ce = 1'b1;
            end else begin
                dmi_req_d = 1'b1;
            end
        end

        ST_PROGRAM_OTP_HIGH_PR_GNT:
        begin
            status_prinpr = 1'b1;

            if (~dmi_gnt) begin
                state_ce = 1'b1;
            end
        end

        ST_PROGRAM_OTP_LOW_WR_REQ:
        begin
            status_prinpr = 1'b1;

            dmi_address_d = 13'h0;
            dmi_opcode_d = C_DMI_OPCODE_WRITE;
            dmi_wdata_d = provision_val;
            dmi_ce = 1'b1;

            if (dmi_gnt) begin
                dmi_req_d = 1'b0;
                state_ce = 1'b1;
            end else begin
                dmi_req_d = 1'b1;
            end
        end

        ST_PROGRAM_OTP_LOW_WR_GNT:
        begin
            status_prinpr = 1'b1;

            if (~dmi_gnt) begin
                state_ce = 1'b1;
            end
        end

        ST_PROGRAM_OTP_LOW_PR_REQ:
        begin
            status_prinpr = 1'b1;

            dmi_address_d = 13'h0;
            dmi_opcode_d = C_DMI_OPCODE_PROGRAM;
            dmi_wdata_d = provision_val;
            dmi_ce = 1'b1;

            if (dmi_gnt) begin
                dmi_req_d = 1'b0;
                state_ce = 1'b1;
            end else begin
                dmi_req_d = 1'b1;
            end
        end

        ST_PROGRAM_OTP_LOW_PR_GNT:
        begin
            status_prinpr = 1'b1;

            if (~dmi_gnt) begin
                state_ce = 1'b1;
            end
        end

        default:
        begin
            state_ce = 1'b1;
            bit_flip_err = 1'b1;
        end

        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            curr_state <= ST_OFF;
        end else begin
            if (state_ce) begin
                curr_state <= next_state;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DMI interface
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            dmi_req <= '0;
            dmi_wdata <= '0;
            dmi_address <= '0;
            dmi_opcode <= '0;
        end else begin
            if (dmi_ce) begin
                dmi_req <= dmi_req_d;
                dmi_wdata <= dmi_wdata_d;
                dmi_address <= dmi_address_d;
                dmi_opcode <= dmi_opcode_d;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // CPU launching and Alarm flop
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            cpuss_fetch_en_ctrl_q    <= C_FETCH_SRC_LC_CTRL;
            cpuss_fetch_en_prov_q    <= C_FETCH_DISABLED;
            cpuss_fetch_enable_gated <= C_FETCH_DISABLED;

            lc_ctrl_alarm_fsm_q      <= 1'b0;
        end else begin
            cpuss_fetch_en_ctrl_q    <= cpuss_fetch_en_ctrl_d;
            cpuss_fetch_en_prov_q    <= cpuss_fetch_en_prov_d;

            if (cpuss_fetch_en_ctrl_q == C_FETCH_SRC_LC_CTRL) begin
                cpuss_fetch_enable_gated <= cpuss_fetch_en_prov_q;
            end else begin
                cpuss_fetch_enable_gated <= cpuss_fetch_enable_soc_ctrl;
            end

            lc_ctrl_alarm_fsm_q     <= lc_ctrl_alarm_fsm_d;
        end
    end

    assign lc_ctrl_alarm_fsm = lc_ctrl_alarm_fsm_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Refresh counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign refresh_cnt_zero = (refresh_cnt_q == 32'h0000_0000) ? 1'b1 : 1'b0;

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            refresh_cnt_q <= '0;
        end else begin
            if (refresh_cnt_ce) begin
                refresh_cnt_q <= refresh_cnt_d;
            end
        end
    end

    assign refresh_cnt = refresh_cnt_q;

endmodule