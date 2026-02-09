/**************************************************************************************************
* SHA 256 or 512 controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_sha_256_512_controller import ts_sha_pkg::*; #(
        parameter int                               P_NUM_ROUNDS = 80
    )(

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                                clk,
        input  logic                                rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / status signals from outside
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Do next round of SHA512 calculation
        input  logic                                compute_round,

        // Initialize hash unit (clear context)
        input  logic                                hash_init,

        // Unit is computing
        output logic                                busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals to datapath
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Clock enables for datapath
        output logic [7:0]                          hash_ce,
        output logic                                abcdefgh_ce,
        output logic                                w_ce,
        output logic                                w_i_ce,
        output logic                                w_plus_k_ce,
        output logic                                t1_ce,

        // Selector for state variable next state
        //  0 / Choose initial value (previous H0 / H7)
        //  1 / Choose new value (calculation step)
        output logic                                abcdefgh_init,

        // Round counter
        output logic [$clog2(P_NUM_ROUNDS-1)-1:0]   rnd_cnt,

        // Multiplexor counter
        output logic [2:0]                          mux_cnt,

        // Reset for Hash register
        output logic                                rst_hash_reg,

        // Bit/flip error
        output logic                                bit_flip_err,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Manufacturing testability
        ///////////////////////////////////////////////////////////////////////////////////////////
        input logic                                 scan_mode
    );

    typedef enum logic [8:0] {
        S_HSH_IDLE              = 9'b000000001,
        S_HSH_HREG_INIT         = 9'b000000010,
        S_HSH_CALC_INIT         = 9'b000000100,
        S_HSH_RND_STEP_1        = 9'b000001000,
        S_HSH_RND_STEP_2        = 9'b000010000,
        S_HSH_RND_STEP_3        = 9'b000100000,
        S_HSH_RND_STEP_4        = 9'b001000000,
        S_HSH_CALC_POST_ADD     = 9'b010000000,
        S_HSH_CALC_FINISH       = 9'b100000000
     } t_hash_fsm_state;

    // FSM
    t_hash_fsm_state                    curr_state;
    t_hash_fsm_state                    next_state;

    logic                               state_reg_ce;

    // Hash reset register
    logic                               hash_rst_d;


    // Round counter
    logic                               rnd_cnt_ce;
    logic [$clog2(P_NUM_ROUNDS-1)-1:0]  rnd_cnt_d;

    logic                               last_round;

    // Mux counter for addition of Hash value to current state variable at the end of calculation
    logic [2:0]                         mux_cnt_d;
    logic [2:0]                         mux_cnt_plus_one;

    logic                               last_state_var;

    // Busy register
    logic                               busy_set;
    logic                               busy_clr;
    logic                               busy_d;

    logic                               bit_flip_err_set;
    logic                               bit_flip_err_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (curr_state)
        S_HSH_IDLE:
        begin
            if (hash_init) begin
                next_state = S_HSH_HREG_INIT;
            end else if (compute_round) begin
                next_state = S_HSH_CALC_INIT;
            end else begin
                next_state = curr_state;
            end
        end

        S_HSH_HREG_INIT:
        begin
            next_state = S_HSH_CALC_FINISH;
        end

        S_HSH_CALC_INIT:
        begin
            next_state = S_HSH_RND_STEP_1;
        end

        S_HSH_RND_STEP_1:
        begin
            next_state = S_HSH_RND_STEP_2;
        end

        S_HSH_RND_STEP_2:
        begin
            next_state = S_HSH_RND_STEP_3;
        end

        S_HSH_RND_STEP_3:
        begin
            next_state = S_HSH_RND_STEP_4;
        end

        S_HSH_RND_STEP_4:
        begin
            if (last_round) begin
                next_state = S_HSH_CALC_POST_ADD;
            end else begin
                next_state = S_HSH_RND_STEP_1;
            end
        end

        S_HSH_CALC_POST_ADD:
        begin
            next_state = S_HSH_CALC_FINISH;
        end

        S_HSH_CALC_FINISH:
        begin
            next_state = S_HSH_IDLE;
        end

        default:
            next_state = S_HSH_IDLE;

        endcase;

    end;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Current state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        state_reg_ce = '0;
        busy_set = '0;
        busy_clr = '0;
        rnd_cnt_ce = '0;
        hash_rst_d = '0;

        // By default, increment counter by 1
        rnd_cnt_d = rnd_cnt + 1;

        // By default, keep zero
        mux_cnt_d = '0;

        // Datapath control signals
        abcdefgh_init = '0;

        hash_ce     = '0;
        w_i_ce      = '0;
        w_ce        = '0;
        abcdefgh_ce = '0;
        w_plus_k_ce = '0;
        t1_ce       = '0;

        bit_flip_err_set = 1'b0;

        case (curr_state)
        S_HSH_IDLE:
        begin
            if (compute_round | hash_init) begin
                busy_set = 1'b1;
                state_reg_ce = 1'b1;
            end
        end

        S_HSH_HREG_INIT:
        begin
            state_reg_ce = 1'b1;
            hash_rst_d = 1'b1;
        end

        S_HSH_CALC_INIT:
        begin
            state_reg_ce = 1'b1;
            rnd_cnt_ce = 1'b1;
            rnd_cnt_d = '0;

            // Load H0/H7 to a,b,c,d,e,f,g,h
            abcdefgh_init = 1'b1;
            abcdefgh_ce = 1'b1;
        end

        S_HSH_RND_STEP_1:
        begin
            state_reg_ce = 1'b1;
            w_i_ce = 1'b1;
        end

        S_HSH_RND_STEP_2:
        begin
            state_reg_ce = 1'b1;
            w_plus_k_ce = 1'b1;
        end

        S_HSH_RND_STEP_3:
        begin
            state_reg_ce = 1'b1;
            t1_ce = 1'b1;

            // In this step calculation of current Wi has been already done and state memory
            // (W0/W15) can be updated! Wi register muxed still holds valid Wi for current step
            // and can be shifted into state memory!
            w_ce = 1'b1;
        end

        S_HSH_RND_STEP_4:
        begin
            state_reg_ce = 1'b1;

            // Increment round counter in last step of round calculation!
            rnd_cnt_ce = 1'b1;

            // In last round we must clear the counter because it will be used for further
            // addition in CALC_POST_ADD stage!
            if (last_round) begin
                rnd_cnt_d = '0;
            end

            // In last step of round the calculation of new value of a,b,c,d,e,f,g,h is ready.
            abcdefgh_ce = 1'b1;
        end

        S_HSH_CALC_POST_ADD:
        begin

            // Round counter is incremented every cycle. Now it counts till 8 to measure addition
            // of state variables to current hash value!
            rnd_cnt_ce = 1'b1;

            // Increment mux counter
            mux_cnt_d = mux_cnt_plus_one;

            // Tick one of 8 state variables addition to hash register
            hash_ce[mux_cnt] = 1'b1;

            if (last_state_var) begin
                state_reg_ce = 1'b1;
            end
        end

        S_HSH_CALC_FINISH:
        begin
            state_reg_ce = 1'b1;
            busy_clr = 1'b1;
        end

        default:
        begin
            state_reg_ce = 1'b1;
            bit_flip_err_set = 1'b1;
            busy_clr = 1'b1;
        end

        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            curr_state <= S_HSH_IDLE;
        end else begin
            if (state_reg_ce) begin
                curr_state <= next_state;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Hash register reset / MUST BE REGISTERED
    ///////////////////////////////////////////////////////////////////////////////////////////////
    rst_reg hash_reg_reset_inst (
        .clk     (clk),
        .rst     (rst),
        .tst_en  (scan_mode),
        .d       (hash_rst_d),
        .q       (rst_hash_reg)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Round counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            rnd_cnt <= '0;
        end else begin
            if (rnd_cnt_ce) begin
                rnd_cnt <= rnd_cnt_d;
            end;
        end
    end

    // Indication of last round
    assign last_round = (rnd_cnt == $unsigned(P_NUM_ROUNDS) - 1) ? 1'b1 : 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Multiplexor counter / Can be always ticking, only 3 bits
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            mux_cnt <= '0;
        end else begin
            mux_cnt <= mux_cnt_d;
        end
    end

    // Increment mux counter
    assign mux_cnt_plus_one = mux_cnt + 1;

    // Indication of last state addition!
    assign last_state_var = (mux_cnt == 3'b111) ? 1'b1 : 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Grant register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign busy_d = (busy_set) ? 1'b1 :
                    (busy_clr) ? 1'b0 :
                                 busy;

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            busy <= 1'b0;
        end else begin
            busy <= busy_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registered bit_flip_error
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            bit_flip_err_q <= '0;
        end else begin
            if (bit_flip_err_set) begin
                bit_flip_err_q <= 1'b1;
            end
        end
    end

    assign bit_flip_err = bit_flip_err_q;

endmodule