/**************************************************************************************************
* OTP Memory Macro Controller -- FSM
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module omm_ctrl_fsm import otpss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys             ,
        input  logic                    rst                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Configuration
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  t_omm_timing             i_omm_timing        ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Controll Memory Interface (slave)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_write             ,
        input  logic                    i_req               ,
        output logic                    o_gnt               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    o_pdout_ce          ,
        output logic                    o_pdin_ce           ,
        output logic                    o_paio_ce           ,
        output t_omm_sigs_set           o_omm_sigs_set      ,
        output t_omm_sigs_clr           o_omm_sigs_clr      ,
        output logic                    o_pdout_precharge   ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Command
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_cmd_dstdby        ,
        input  logic                    i_cmd_wakeup        ,
        input  logic                    i_cmd_rrdydis       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Operation mode of OTP
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [2:0]              o_opmode            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Timers Interface (master)
        ///////////////////////////////////////////////////////////////////////////////////////////
        // 1 us timer
        output logic                    o_timer_1us_ce      ,
        output logic                    o_timer_1us_clr     ,
        output logic [ 7:0]             o_timer_1us_limit   ,
        input  logic                    i_timer_1us_done    ,

        // 10 ns timer
        output logic                    o_timer_10ns_ce     ,
        output logic                    o_timer_10ns_clr    ,
        output logic [ 7:0]             o_timer_10ns_limit_1,
        output logic [ 7:0]             o_timer_10ns_limit_2,
        input  logic                    i_timer_10ns_done_1 ,
        input  logic                    i_timer_10ns_done_2 ,

        // paio counter
        output logic                    o_paio_cnt_clr      ,
        output logic                    o_paio_cnt_inc      ,
        input  logic                    i_paio_cnt_done     ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    bit_flip_err
    );

    // Encoding generated with:
    // ot_sparse_encoding.py  -d 4 -m 35 -n 11 -s 1568 --language=sv
    // Hamming distance : 4 - 10
    // Hamming weight   : 1 - 9
    typedef enum logic [10:0] {
        // Deep Standby
        // Read
        // Write
        S_DISABLED                  = 11'b01000100010,
        S_WAIT_PENS                 = 11'b00100001010,
        S_IDLE                      = 11'b11110001011,
        S_CLR_SGS                   = 11'b11101011010,
        S_CLR_PDSTB                 = 11'b11101110100,
        S_WAIT_TASH                 = 11'b10011011100,
        S_DEEP_STANDBY              = 11'b01110011000,
        S_SET_PDSTB                 = 11'b10001110010,
        S_WAIT_TSAS                 = 11'b00110000100,
        S_RD_SET_PTM                = 11'b01011001111,
        S_RD_SET_PCE                = 11'b11000111101,
        S_RD_WAIT_TCS               = 11'b10011100001,
        S_RD_READ_READY             = 11'b01101101001,
        S_RD_SET_PA                 = 11'b01011111010,
        S_RD_SET_PCLK               = 11'b11010000101,
        S_RD_CLR_PCLK               = 11'b00010110111,
        S_RD_OTP_WAIT_READ          = 11'b00111011011,
        S_RD_GNT                    = 11'b10001101111,
        S_RD_TO_WR                  = 11'b01011000000,
        S_WR_SET_PTM                = 11'b11101000111,
        S_WR_SET_PCE                = 11'b10100111000,
        S_WR_WAIT_TCSP              = 11'b01111010110,
        S_WR_SET_DATA_ADDR_PROG     = 11'b00001000101,
        S_WR_WAIT_TPPS              = 11'b00000010000,
        S_WR_SET_PWE                = 11'b11111110011,
        S_WR_CLR_PWE                = 11'b01100010011,
        S_WR_PAIO_INC               = 11'b11010101000,
        S_WR_CLR_PAS_PAIO           = 11'b00101100110,
        S_WR_SET_PAIO               = 11'b10100100101,
        S_WR_WAIT_TPPH              = 11'b11001010001,
        S_WR_CLR_PROG               = 11'b01110101110,
        S_WR_WAIT_PCH               = 11'b00111110000,
        S_CLR_PCE                   = 11'b10000000110,
        S_WR_GNT                    = 11'b11100001100,
        S_CLR_PCE_RRDY              = 11'b01000011110
    } t_fsm_omm_ctrl;

    t_fsm_omm_ctrl          curr_state          ;
    t_fsm_omm_ctrl          next_state          ;
    logic                   state_ce            ;

    logic                   pas_q               ;
    logic                   pas_set             ;
    logic                   pas_clr             ;

    logic                   timer_10ns_done_2_q ;

    always_ff @( posedge clk_sys or posedge rst ) begin : state_reg_proc
        if (rst) begin
            curr_state <= S_DISABLED;
        end
        else if (state_ce) begin
            curr_state <= next_state;
        end
    end

    always_comb begin : next_state_combo_proc

        next_state = curr_state;

        case (curr_state)
            S_DISABLED : begin          // DISABLED - wake up after reset
                next_state = S_WAIT_PENS;
            end

            S_WAIT_PENS : begin
                next_state = S_SET_PDSTB;
            end

            S_IDLE : begin
                if (i_req) begin
                    if (i_write) begin
                        next_state = S_WR_SET_PTM;
                    end
                    else begin
                        next_state = S_RD_SET_PTM;
                    end
                end
                else if (i_cmd_dstdby) begin
                    next_state = S_CLR_SGS;
                end
            end

            // Deep Standby Mode //////////////////////////////////////////////////////////////////
            S_CLR_SGS : begin
                next_state = S_WAIT_TASH;
            end

            S_WAIT_TASH : begin
                next_state = S_CLR_PDSTB;
            end

            S_CLR_PDSTB : begin
                next_state = S_DEEP_STANDBY;
            end

            S_DEEP_STANDBY : begin      // Deep Standby - waits on COMMAND[WAKEUP] = 1
                next_state = S_SET_PDSTB;
            end

            S_SET_PDSTB : begin
                next_state = S_WAIT_TSAS;
            end

            S_WAIT_TSAS : begin
                next_state = S_IDLE;
            end

            // Read start sequence ////////////////////////////////////////////////////////////////
            S_RD_SET_PTM : begin
                next_state = S_RD_SET_PCE;
            end

            S_RD_SET_PCE : begin
                next_state = S_RD_WAIT_TCS;
            end

            S_RD_WAIT_TCS : begin
                next_state = S_RD_SET_PA;
            end

            S_RD_READ_READY : begin
                if (i_cmd_rrdydis) begin
                    next_state = S_CLR_PCE_RRDY;
                end
                else if (i_req) begin
                    if (i_write) begin
                        next_state = S_RD_TO_WR;
                    end
                    else begin
                        next_state = S_RD_SET_PA;
                    end
                end
            end

            // Read sequence //////////////////////////////////////////////////////////////////////
            S_RD_SET_PA : begin
                next_state = S_RD_SET_PCLK;
            end

            S_RD_SET_PCLK : begin
                next_state = S_RD_CLR_PCLK;
            end

            S_RD_CLR_PCLK : begin
                if (i_timer_10ns_done_2) begin
                    next_state = S_RD_GNT;
                end
                else begin
                    next_state = S_RD_OTP_WAIT_READ;
                end
            end

            S_RD_OTP_WAIT_READ : begin
                next_state = S_RD_GNT;
            end

            S_RD_GNT : begin
                if (!i_req) begin
                    next_state = S_RD_READ_READY;
                end
            end

            S_RD_TO_WR : begin
                next_state = S_WR_SET_PTM;
            end

            // Program sequence ///////////////////////////////////////////////////////////////////
            S_WR_SET_PTM : begin
                next_state = S_WR_SET_PCE;
            end

            S_WR_SET_PCE : begin
                next_state = S_WR_WAIT_TCSP;
            end

            S_WR_WAIT_TCSP : begin
                next_state = S_WR_SET_DATA_ADDR_PROG;
            end

            S_WR_SET_DATA_ADDR_PROG : begin
                next_state = S_WR_WAIT_TPPS;
            end

            S_WR_WAIT_TPPS : begin
                next_state = S_WR_SET_PWE;
            end

            S_WR_SET_PWE : begin
                next_state = S_WR_CLR_PWE;
            end

            S_WR_CLR_PWE : begin
                if (i_paio_cnt_done) begin
                    if (pas_q) begin
                        next_state = S_WR_CLR_PAS_PAIO;
                    end
                    else begin
                        next_state = S_WR_WAIT_TPPH;
                    end
                end
                else begin
                    next_state = S_WR_PAIO_INC;
                end
            end

            S_WR_PAIO_INC : begin
                next_state = S_WR_SET_PAIO;
            end

            S_WR_CLR_PAS_PAIO : begin
                next_state = S_WR_SET_PAIO;
            end

            S_WR_SET_PAIO : begin
                next_state = S_WR_SET_PWE;
            end

            S_WR_WAIT_TPPH : begin
                next_state = S_WR_CLR_PROG;
            end

            S_WR_CLR_PROG : begin
                next_state = S_WR_WAIT_PCH;
            end

            S_WR_WAIT_PCH : begin
                next_state = S_CLR_PCE;
            end

            S_CLR_PCE : begin
                next_state = S_WR_GNT;
            end

            S_WR_GNT : begin
                if (!i_req) begin
                    next_state = S_IDLE;
                end
            end

            S_CLR_PCE_RRDY : begin
                next_state = S_IDLE;
            end

            default : begin
                next_state = S_IDLE;
            end

        endcase
    end

    always_comb begin : output_combo_proc

        state_ce                = 1'b1;
        o_opmode                = OTPSS_IDLE;

        o_gnt                   = 1'b0;

        pas_set                 = 1'b0;
        pas_clr                 = 1'b0;

        o_pdin_ce               = 1'b0;
        o_paio_ce               = 1'b0;
        o_pdout_precharge       = 1'b0;

        o_omm_sigs_set          = '{default: 1'b0};
        o_omm_sigs_clr          = '{default: 1'b0};

        o_timer_1us_ce          = 1'b0;
        o_timer_1us_clr         = 1'b0;
        o_timer_1us_limit       = 8'hff;

        o_timer_10ns_ce         = 1'b0;
        o_timer_10ns_clr        = 1'b0;
        o_timer_10ns_limit_1    = 8'hff;
        o_timer_10ns_limit_2    = 8'hff;

        o_paio_cnt_clr          = 1'b0;
        o_paio_cnt_inc          = 1'b0;

        bit_flip_err            = 1'b0;

        case (curr_state)
            S_DISABLED : begin
                o_opmode                = OTPSS_DISABLED;
            end

            S_WAIT_PENS : begin
                o_opmode                = OTPSS_DISABLED;

                o_timer_1us_limit       = i_omm_timing.pens;
                o_timer_1us_ce          = 1'b1;
                o_timer_1us_clr         = i_timer_1us_done;

                if (!i_timer_1us_done) begin
                    state_ce            = 1'b0;
                end
            end

            S_IDLE : begin
                o_opmode                = OTPSS_IDLE;
            end

            // -> Deep Standby
            S_CLR_SGS : begin
                o_opmode                = OTPSS_IDLE;

                o_omm_sigs_clr.SIG2      = 1'b1;
                o_omm_sigs_clr.SIG3      = 1'b1;
                o_omm_sigs_clr.SIG4     = 1'b1;
                o_omm_sigs_clr.SIG5    = 1'b1;
                o_omm_sigs_clr.SIG6      = 1'b1;

                o_omm_sigs_set.SIG8    = 1'b1;
                o_omm_sigs_set.SIG6      = 1'b1;
                o_paio_cnt_clr          = 1'b1;
            end

            S_WAIT_TASH : begin
                o_opmode                = OTPSS_IDLE;

                o_timer_10ns_limit_1    = i_omm_timing.ash;
                o_timer_10ns_ce         = 1'b1;
                o_timer_10ns_clr        = i_timer_10ns_done_1;

                if (!i_timer_10ns_done_1) begin
                    state_ce            = 1'b0;
                end
            end

            S_CLR_PDSTB : begin
                o_opmode                = OTPSS_IDLE;

                o_omm_sigs_clr.SIG1    = 1'b1;
            end

            S_DEEP_STANDBY : begin
                o_opmode                = OTPSS_DEEP_STANDBY;

                if (!i_cmd_wakeup) begin
                    state_ce            = 1'b0;
                end
            end

            // -> Active
            S_SET_PDSTB : begin
                o_opmode                = OTPSS_DEEP_STANDBY;

                o_omm_sigs_set.SIG1    = 1'b1;
            end

            S_WAIT_TSAS : begin
                o_opmode                = OTPSS_DEEP_STANDBY;

                o_timer_1us_limit       = i_omm_timing.sas;
                o_timer_1us_ce          = 1'b1;
                o_timer_1us_clr         = i_timer_1us_done;

                if (!i_timer_1us_done) begin
                    state_ce            = 1'b0;
                end
            end

            // Read start sequence
            S_RD_SET_PTM : begin
                o_opmode                = OTPSS_READ_IN_PROGRESS;

                o_omm_sigs_set.SIG8    = 1'b1;
                o_omm_sigs_set.SIG6      = 1'b1;
                o_paio_cnt_clr          = 1'b1;
            end

            S_RD_SET_PCE : begin
                o_opmode                = OTPSS_READ_IN_PROGRESS;

                o_omm_sigs_set.SIG3      = 1'b1;
                o_paio_ce               = 1'b1;
            end

            S_RD_WAIT_TCS : begin
                o_opmode                = OTPSS_READ_IN_PROGRESS;

                o_timer_1us_limit       = i_omm_timing.cs;
                o_timer_1us_ce          = 1'b1;
                o_timer_1us_clr         = i_timer_1us_done;

                if (!i_timer_1us_done) begin
                    state_ce            = 1'b0;
                end
            end

            S_RD_READ_READY : begin
                o_opmode                = OTPSS_READ_READY;
            end

            // Read sequence
            S_RD_SET_PA : begin
                o_opmode                = OTPSS_READ_IN_PROGRESS;
                o_pdout_precharge       = 1'b1;

                o_omm_sigs_set.SIG10       = 1'b1;
            end

            S_RD_SET_PCLK : begin
                o_opmode                = OTPSS_READ_IN_PROGRESS;

                o_omm_sigs_set.SIG4     = 1'b1;

                o_timer_10ns_limit_1    = i_omm_timing.kh;
                o_timer_10ns_limit_2    = i_omm_timing.cd;
                o_timer_10ns_ce         = 1'b1;

                if (!i_timer_10ns_done_1) begin
                    state_ce            = 1'b0;
                end
            end

            S_RD_CLR_PCLK : begin
                o_opmode                = OTPSS_READ_IN_PROGRESS;

                o_timer_10ns_limit_1    = i_omm_timing.cyc;
                o_timer_10ns_limit_2    = i_omm_timing.cd;
                o_timer_10ns_ce         = 1'b1;
                o_timer_10ns_clr        = i_timer_10ns_done_1 & i_timer_10ns_done_2;

                o_omm_sigs_clr.SIG4     = 1'b1;

                if (!i_timer_10ns_done_1) begin
                    state_ce            = 1'b0;
                end
            end

            S_RD_OTP_WAIT_READ : begin
                o_opmode                = OTPSS_READ_IN_PROGRESS;

                o_timer_10ns_limit_1    = i_omm_timing.cyc;
                o_timer_10ns_limit_2    = i_omm_timing.cd;
                o_timer_10ns_ce         = 1'b1;
                o_timer_10ns_clr        = i_timer_10ns_done_2;

                if (!i_timer_10ns_done_2) begin
                    state_ce            = 1'b0;
                end
            end

            S_RD_GNT : begin
                o_opmode                = OTPSS_READ_IN_PROGRESS;

                o_gnt                   = 1'b1;
            end

            S_RD_TO_WR : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_omm_sigs_clr.SIG3      = 1'b1;

                o_timer_10ns_limit_1    = otpss_pkg::C_TCEL;
                o_timer_10ns_ce         = 1'b1;
                o_timer_10ns_clr        = i_timer_10ns_done_1;

                if (!i_timer_10ns_done_1) begin
                    state_ce            = 1'b0;
                end
            end

            // Program sequence
            S_WR_SET_PTM : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_omm_sigs_set.SIG9    = 1'b1;
                o_omm_sigs_set.SIG2      = 1'b1;

                pas_set                 = 1'b1;
                o_paio_cnt_clr          = 1'b1;
            end

            S_WR_SET_PCE : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_omm_sigs_set.SIG3      = 1'b1;
            end

            S_WR_WAIT_TCSP : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_timer_1us_limit       = i_omm_timing.csp;
                o_timer_1us_ce          = 1'b1;
                o_timer_1us_clr         = i_timer_1us_done;

                if (!i_timer_1us_done) begin
                    state_ce            = 1'b0;
                end
            end

            S_WR_SET_DATA_ADDR_PROG : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_pdin_ce               = 1'b1;
                o_paio_ce               = 1'b1;
                o_omm_sigs_set.SIG10       = 1'b1;
                o_omm_sigs_set.SIG5    = 1'b1;
                o_omm_sigs_set.SIG6      = 1'b1;
            end

            S_WR_WAIT_TPPS : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_timer_1us_limit       = i_omm_timing.pps;
                o_timer_1us_ce          = 1'b1;
                o_timer_1us_clr         = i_timer_1us_done;

                if (!i_timer_1us_done) begin
                    state_ce            = 1'b0;
                end
            end

            S_WR_SET_PWE : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_omm_sigs_set.SIG7      = 1'b1;

                o_timer_1us_limit       = i_omm_timing.pw;
                o_timer_1us_ce          = 1'b1;
                o_timer_1us_clr         = i_timer_1us_done;

                if (!i_timer_1us_done) begin
                    state_ce            = 1'b0;
                end
            end

            S_WR_CLR_PWE : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_omm_sigs_clr.SIG6      = 1'b1;

                o_timer_1us_limit       = i_omm_timing.pwi;
                o_timer_1us_ce          = 1'b1;
                o_timer_1us_clr         = i_timer_1us_done;

                if (!i_timer_1us_done) begin
                    state_ce            = 1'b0;
                end
            end

            S_WR_PAIO_INC : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_paio_cnt_inc          = 1'b1;
            end

            S_WR_CLR_PAS_PAIO : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_omm_sigs_clr.SIG2      = 1'b1;

                pas_clr                 = 1'b1;
                o_paio_cnt_clr          = 1'b1;
            end

            S_WR_SET_PAIO : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_paio_ce               = 1'b1;
            end

            S_WR_WAIT_TPPH : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_timer_1us_limit       = i_omm_timing.pph;
                o_timer_1us_ce          = 1'b1;
                o_timer_1us_clr         = i_timer_1us_done;

                if (!i_timer_1us_done) begin
                    state_ce            = 1'b0;
                end
            end

            S_WR_CLR_PROG : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_omm_sigs_clr.SIG5    = 1'b1;
            end

            S_WR_WAIT_PCH : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_timer_1us_limit       = i_omm_timing.pch;
                o_timer_1us_ce          = 1'b1;
                o_timer_1us_clr         = i_timer_1us_done;

                if (!i_timer_1us_done) begin
                    state_ce            = 1'b0;
                end
            end

            S_CLR_PCE : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_omm_sigs_clr.SIG3      = 1'b1;

                o_timer_10ns_limit_1    = otpss_pkg::C_TCEL;
                o_timer_10ns_ce         = 1'b1;
                o_timer_10ns_clr        = i_timer_10ns_done_1;

                if (!i_timer_10ns_done_1) begin
                    state_ce            = 1'b0;
                end
            end

            S_WR_GNT : begin
                o_opmode                = OTPSS_PROGRAM_IN_PROGRESS;

                o_gnt                   = 1'b1;
            end

            S_CLR_PCE_RRDY : begin
                o_opmode                = OTPSS_READ_READY;

                o_omm_sigs_clr.SIG3      = 1'b1;

                o_timer_10ns_limit_1    = otpss_pkg::C_TCEL;
                o_timer_10ns_ce         = 1'b1;
                o_timer_10ns_clr        = i_timer_10ns_done_1;

                if (!i_timer_10ns_done_1) begin
                    state_ce            = 1'b0;
                end
            end

            default : begin
                bit_flip_err            = 1'b1;
            end

        endcase
    end

    always_ff @( posedge clk_sys or posedge rst ) begin : pas_reg_proc
        if (rst) begin
            pas_q <= 1'b1;
        end
        else if (pas_set) begin
            pas_q <= 1'b1;
        end
        else if (pas_clr) begin
            pas_q <= 1'b0;
        end
    end

    /*
    *   'timer_10ns_done_2' is used only to measure Read Data Access time. It is used as
    *   clock enable for pdout register in omm_ctrl_datapath. We want the data to be
    *   read only once. Therefore we use an edge detector to generate only one clock cycle
    *   pulse on 'o_pdout_ce'.
    */
    always_ff @( posedge clk_sys or posedge rst ) begin : timer_10ns_done_2_redge_detect
        if (rst) begin
            timer_10ns_done_2_q <= 1'b0;
        end
        else begin
            timer_10ns_done_2_q <= i_timer_10ns_done_2;
        end
    end

    assign o_pdout_ce = i_timer_10ns_done_2 & (!timer_10ns_done_2_q);

endmodule