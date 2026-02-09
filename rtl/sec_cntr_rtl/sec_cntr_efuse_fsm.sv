/**************************************************************************************************
* Security Center - FSM for readout/program of single eFuse
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_efuse_fsm (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys,
        input  logic                            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Handshake with main FSM for control of life-cycles !
        input  logic                            op_req,
        output logic                            op_gnt,
        input  logic                            op_program,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Timing configuration
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Read
        input  logic [7:0]                      t_rpw,
        input  logic [7:0]                      t_rc_minus_rpw,

        // Program
        input  logic [13:0]                     t_esp,
        input  logic [13:0]                     t_ppw,
        input  logic [13:0]                     t_pi,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [7:0]                      program_val,

        output logic                            efuse_rdata_bit,
        output logic [2:0]                      efuse_rdata_addr,
        output logic                            efuse_rdata_valid,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // eFuse macro connection
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            efuse_dout,
        output logic                            efuse_enb,
        output logic                            efuse_read,
        output logic                            efuse_program,
        output logic [2:0]                      efuse_addr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            bit_flip_err
    );

    // Parameters
    localparam int                              P_NUM_EFUSE_BITS = 8 - 1;

    // Registers for eFuse macro control
    logic                                       efuse_enb_d;
    logic                                       efuse_read_d;
    logic                                       efuse_program_d;
    logic [2:0]                                 efuse_addr_d;

    // Internal counters
    logic [2:0]                                 repeat_cnt_d;
    logic [2:0]                                 repeat_cnt_q;
    logic                                       repeat_cnt_ce;
    logic                                       repeat_cnt_zero;

    logic [13:0]                                timer_d;
    logic [13:0]                                timer_q;
    logic [13:0]                                timer_ce;
    logic                                       timer_zero;

    // Handshake GNT register
    logic                                       op_gnt_d;

    logic [2:0]                                 efuse_rdata_addr_d;
    logic                                       efuse_rdata_valid_d;

    // Controller FSM
    // Encoding generated with:
    // $ ./util/design/sparse-fsm-encode.py -d 4 -m 12 -n 8 \
    //      -s 47641288 --language=sv
    //
    // Hamming distance histogram:
    //
    //  0: --
    //  1: --
    //  2: --
    //  3: --
    //  4: |||||||||||||||||||| (87.88%)
    //  5: --
    //  6: | (6.06%)
    //  7: --
    //  8: | (6.06%)
    //
    // Minimum Hamming distance: 4
    // Maximum Hamming distance: 8
    // Minimum Hamming weight: 2
    // Maximum Hamming weight:
    typedef enum logic [7:0] {
        ST_IDLE                     = 8'b11011000,
        ST_RD_ADDR_SET              = 8'b00100111,
        ST_RD_READ_PULSE_SET        = 8'b10101001,
        ST_RD_WAIT_RPW_RAC          = 8'b10011111,
        ST_RD_WAIT_RC_MINUS_RPW     = 8'b00110000,
        ST_PR_WAIT_RPS              = 8'b11110011,
        ST_PR_ADDR_SET              = 8'b00001100,
        ST_PR_PP_SET                = 8'b11101110,
        ST_PR_WAIT_PP               = 8'b01000001,
        ST_PR_WAIT_PI               = 8'b01010110,
        ST_WAIT_EH_AH               = 8'b10000010,
        ST_GNT_WAIT                 = 8'b01111101
    } t_efuse_fsm;

    t_efuse_fsm                                 curr_state;
    t_efuse_fsm                                 next_state;

    logic                                       state_ce;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        next_state = curr_state;

        case (curr_state)
        ST_IDLE:
            if (op_program) begin
                next_state = ST_PR_WAIT_RPS;
            end else begin
                next_state = ST_RD_ADDR_SET;
            end

        ST_RD_ADDR_SET:
            next_state = ST_RD_READ_PULSE_SET;

        ST_RD_READ_PULSE_SET:
            next_state = ST_RD_WAIT_RPW_RAC;

        ST_RD_WAIT_RPW_RAC:
            if (repeat_cnt_zero) begin
                next_state = ST_GNT_WAIT;
            end else begin
                next_state = ST_RD_WAIT_RC_MINUS_RPW;
            end

        ST_RD_WAIT_RC_MINUS_RPW:
            next_state = ST_RD_ADDR_SET;

        ST_PR_WAIT_RPS:
            next_state = ST_PR_ADDR_SET;

        ST_PR_ADDR_SET:
            next_state = ST_PR_PP_SET;

        ST_PR_PP_SET:
            if (program_val[repeat_cnt_q]) begin
                next_state = ST_PR_WAIT_PP;
            end else if (repeat_cnt_zero) begin
                next_state = ST_WAIT_EH_AH;
            end else begin
                next_state = ST_PR_ADDR_SET;
            end

        ST_PR_WAIT_PP:
            next_state = ST_PR_WAIT_PI;

        ST_PR_WAIT_PI:
            if (repeat_cnt_zero) begin
                next_state = ST_WAIT_EH_AH;
            end else begin
                next_state = ST_PR_ADDR_SET;
            end

        ST_WAIT_EH_AH:
            next_state = ST_GNT_WAIT;

        ST_GNT_WAIT:
            next_state = ST_IDLE;

        default:
            next_state = ST_IDLE;

        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        op_gnt_d = op_gnt;
        state_ce = '0;

        repeat_cnt_d = repeat_cnt_q - 1 ;
        repeat_cnt_ce = '0;

        timer_d = timer_q - 1;
        timer_ce = '0;

        efuse_enb_d = efuse_enb;
        efuse_read_d = efuse_read;
        efuse_program_d = efuse_program;
        efuse_addr_d = efuse_addr;

        efuse_rdata_addr_d = '0;
        efuse_rdata_valid_d = '0;

        bit_flip_err = 1'b0;

        case (curr_state)
        ST_IDLE:
        begin
            if (op_req) begin
                state_ce = 1'b1;
                op_gnt_d = 1'b1;
                repeat_cnt_d = P_NUM_EFUSE_BITS;
                repeat_cnt_ce = 1'b1;
                efuse_enb_d = 1'b0;
                efuse_read_d = 1'b0;

                if (op_program) begin
                    timer_ce = 1'b1;
                    timer_d = t_esp;
                end
            end
        end

        ST_RD_ADDR_SET:
        begin
            state_ce = 1'b1;
            efuse_addr_d = repeat_cnt_q;
        end

        ST_RD_READ_PULSE_SET:
        begin
            state_ce = 1'b1;
            timer_d = t_rpw;
            timer_ce = 1'b1;
            efuse_read_d = 1'b1;
        end

        ST_RD_WAIT_RPW_RAC:
        begin
            timer_ce = 1'b1;
            if (timer_zero) begin
                state_ce = 1'b1;
                efuse_read_d = 1'b0;
                timer_d = t_rc_minus_rpw;

                // Sample the data life-cycle FSM
                efuse_rdata_valid_d = 1'b1;
                efuse_rdata_addr_d = repeat_cnt_q;
            end
        end

        ST_RD_WAIT_RC_MINUS_RPW:
        begin
            timer_ce = 1'b1;
            if (timer_zero) begin
                state_ce = 1'b1;
                repeat_cnt_ce = 1'b1;
            end
        end

        ST_PR_WAIT_RPS:
        begin
            timer_ce = 1'b1;
            if (timer_zero) begin
                state_ce = 1'b1;
            end
        end

        ST_PR_ADDR_SET:
        begin
            state_ce = 1'b1;

            efuse_addr_d = repeat_cnt_q;
        end

        ST_PR_PP_SET:
        begin
            state_ce = 1'b1;

            timer_ce = 1'b1;
            timer_d = t_ppw;

            if (program_val[repeat_cnt_q]) begin
                efuse_program_d = 1'b1;
            end else begin
                repeat_cnt_ce = 1'b1;
            end
        end

        ST_PR_WAIT_PP:
        begin
            timer_ce = 1'b1;
            if (timer_zero) begin
                state_ce = 1'b1;
                efuse_program_d = 1'b0;
                timer_d = t_pi;
            end
        end

        ST_PR_WAIT_PI:
        begin
            timer_ce = 1'b1;
            if (timer_zero) begin
                repeat_cnt_ce = '1;
                state_ce = 1'b1;
            end
        end

        ST_WAIT_EH_AH:
        begin
            state_ce = 1'b1;
        end

        ST_GNT_WAIT:
        begin
            if (!op_req) begin
                op_gnt_d = 1'b0;
                state_ce = 1'b1;
                efuse_enb_d = 1'b1;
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
            curr_state <= ST_IDLE;
        end else begin
            if (state_ce) begin
                curr_state <= next_state;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registers
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            op_gnt <= '0;
        end else begin
            op_gnt <= op_gnt_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Timer and repeat counter registers
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            timer_q <= '0;
            repeat_cnt_q <= '0;
        end else begin
            if (timer_ce)
                timer_q <= timer_d;

            if (repeat_cnt_ce)
                repeat_cnt_q <= repeat_cnt_d;
        end
    end

    assign timer_zero = (timer_q == 14'b0) ? 1'b1 : 1'b0;
    assign repeat_cnt_zero = (repeat_cnt_q == 3'b0) ? 1'b1 : 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output to the life-cycle controller FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            efuse_rdata_addr <= '0;
            efuse_rdata_valid <= '0;
        end else begin
            efuse_rdata_addr <= efuse_rdata_addr_d;
            efuse_rdata_valid <= efuse_rdata_valid_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Data output resynchronizer
    ///////////////////////////////////////////////////////////////////////////////////////////////
    sig_sync sig_sync_inst(
        .clk        (clk_sys),
        .rst        (rst),
        .data_in    (efuse_dout),

        .data_out   (efuse_rdata_bit)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flip flops for macros control
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            efuse_enb <= '1;
            efuse_read <= '0;
            efuse_program <= '0;
            efuse_addr <= '0;
        end else begin
            efuse_enb <= efuse_enb_d;
            efuse_read <= efuse_read_d;
            efuse_program <= efuse_program_d;
            efuse_addr <= efuse_addr_d;
        end
    end

endmodule