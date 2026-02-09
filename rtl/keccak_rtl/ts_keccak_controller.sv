/**************************************************************************************************
* Tropic Square Keccak - Controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_controller import ts_keccak_pkg::*; #(
        // With of lane in Keccak state [bits]
        parameter int P_LANE_WIDTH      = 64,

        // Width of input/output data [bits]
        parameter int P_DATA_WIDTH      = 32,

        // Rate (r) of Keccak function [bytes]
        parameter int P_RATE            = 136,

        // Number of rounds to calculate
        parameter int P_NUM_ROUNDS      = 24
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk,
        input  logic                    rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status from out of the core
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    data_in_valid,
        input  logic [3:0]              data_in_type,
        input  logic                    compute_permutation,
        input  logic                    compute_share_c,
        input  logic                    get_output,

        output logic                    busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    sel_perm,
        output logic                    sel_r_tail,
        output logic                    sel_r_data_in,
        output logic                    sel_c_data_in_a_b,
        output logic                    sel_c_data_in_c,
        output logic                    sel_xor_mask,
        output logic                    state_a_rate_ce,
        output logic                    state_a_capacity_ce,
        output logic                    state_b_rate_ce,
        output logic                    state_b_capacity_ce,
        output logic                    state_c_rate_ce,
        output logic                    state_c_capacity_ce,
        output logic                    guards_pload,
        output logic                    guards_ce,
        output logic [4:0]              round_nr,
        output logic                    data_out_reg_ce,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Error output - Indicates bit flip on FSM state vector
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    bit_flip_err
    );

    localparam P_P = P_LANE_WIDTH * 5 * 5;

    // Internal signals
    logic                       loading_data;
    logic                       loading_share_a;
    logic                       loading_share_b;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registered versions of input control signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                       data_in_valid_q;
    logic [3:0]                 data_in_type_q;
    logic                       compute_permutation_q;
    logic                       compute_share_c_q;
    logic                       get_output_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Busy bit handling
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                       busy_set;
    logic                       busy_clr;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bit flip bit handling
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                       bit_flip_err_set;
    logic                       bit_flip_err_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Round counter
    ///////////////////////////////////////////////////////////////////////////////////////////////

    localparam C_PLOAD_CNT_WIDTH = $clog2(P_P / P_DATA_WIDTH);
    localparam C_ROUND_CNT_WIDTH = $clog2(P_NUM_ROUNDS);

    // Choose maximum size
    localparam C_CNT_WIDTH = (C_PLOAD_CNT_WIDTH > C_ROUND_CNT_WIDTH) ?
                                    C_PLOAD_CNT_WIDTH : C_ROUND_CNT_WIDTH;

    logic [C_CNT_WIDTH-1:0]     round_cnt_d;
    logic [C_CNT_WIDTH-1:0]     round_cnt_q;
    logic                       round_cnt_ce;
    logic                       round_cnt_is_zero;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    typedef enum logic [4:0] {
        ST_KCK_IDLE                     = 5'b00001,
        ST_KCK_PREPARE_PERMUTATION      = 5'b00010,
        ST_KCK_COMPUTE_PERMUTATION      = 5'b00100,
        ST_KCK_PREPARE_SHARE_C          = 5'b01000,
        ST_KCK_COMPUTE_SHARE_C          = 5'b10000
    } t_keccak_ctrl_fsm;

    t_keccak_ctrl_fsm           curr_state;
    t_keccak_ctrl_fsm           next_state;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Clock enable for states A and B (both rate and capacity parts)
    logic                       fsm_state_a_b_ce;

    // Clock enables for state C (both rate and capacity parts)
    logic                       fsm_state_c_ce;

    // Clock enable for guards register
    logic                       fsm_guards_ce;

    // States A and B operate like a rotating shift register
    logic                       fsm_sel_r_tail_a_b;

    // FSM is idle
    logic                       fsm_idle;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registering input control signals to avoid long paths
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            data_in_valid_q <= '0;
            data_in_type_q <= '0;
            compute_permutation_q <= '0;
            compute_share_c_q <= '0;
            get_output_q <= '0;
        end else begin
            data_in_valid_q <= data_in_valid;
            data_in_type_q <= data_in_type;
            compute_permutation_q <= compute_permutation;
            compute_share_c_q <= compute_share_c;
            get_output_q <= get_output;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller next state
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin : fsm_next_state

        //next_state = curr_state;

        case (curr_state)
        ST_KCK_IDLE:
        begin
            if (compute_permutation_q) begin
                next_state = ST_KCK_PREPARE_PERMUTATION;
            end else if (compute_share_c_q) begin
                next_state = ST_KCK_PREPARE_SHARE_C;
            end else begin
                next_state = curr_state;
            end
        end

        ST_KCK_PREPARE_PERMUTATION:
        begin
            next_state = ST_KCK_COMPUTE_PERMUTATION;
        end

        ST_KCK_COMPUTE_PERMUTATION:
        begin
            if (round_cnt_is_zero) begin
                next_state = ST_KCK_IDLE;
            end else begin
                next_state = curr_state;
            end
        end

        ST_KCK_PREPARE_SHARE_C:
        begin
            next_state = ST_KCK_COMPUTE_SHARE_C;
        end

        ST_KCK_COMPUTE_SHARE_C:
        begin
            if (round_cnt_is_zero) begin
                next_state = ST_KCK_IDLE;
            end else begin
                next_state = curr_state;
            end
        end

        default:
            next_state = ST_KCK_IDLE;

        endcase
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin : fsm_curr_state

        round_cnt_ce = 1'b0;
        round_cnt_d = round_cnt_q - 1;

        sel_perm = 1'b0;
        sel_c_data_in_c = 1'b0;

        fsm_sel_r_tail_a_b = 1'b0;

        fsm_state_a_b_ce = 1'b0;
        fsm_state_c_ce = 1'b0;
        fsm_guards_ce = 1'b0;

        busy_clr = 1'b0;

        bit_flip_err_set = 1'b0;

        fsm_idle = 1'b0;

        case (curr_state)
        ST_KCK_IDLE:
        begin
            fsm_idle = 1'b1;
        end

        ST_KCK_PREPARE_PERMUTATION:
        begin
            round_cnt_d = unsigned'(P_NUM_ROUNDS) - 1;
            round_cnt_ce = 1'b1;
        end

        ST_KCK_COMPUTE_PERMUTATION:
        begin
            round_cnt_ce = 1'b1;
            sel_perm = 1'b1;

            fsm_state_a_b_ce = 1'b1;
            fsm_state_c_ce = 1'b1;

            fsm_guards_ce = 1'b1;

            if (round_cnt_is_zero) begin
                busy_clr = 1'b1;
            end
        end

        ST_KCK_PREPARE_SHARE_C:
        begin
            round_cnt_d = unsigned'(P_P / P_DATA_WIDTH) - 1;
            round_cnt_ce = 1'b1;
        end

        ST_KCK_COMPUTE_SHARE_C:
        begin
            round_cnt_ce = 1'b1;
            // Feed state C input with A XOR B
            sel_c_data_in_c = 1'b1;
            fsm_sel_r_tail_a_b = 1'b1;

            fsm_state_a_b_ce = 1'b1;
            fsm_state_c_ce = 1'b1;

            if (round_cnt_is_zero) begin
                busy_clr = 1'b1;
            end
        end

        default:
        begin
            bit_flip_err_set = 1'b1;
            busy_clr = 1'b1;
        end

        endcase

    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin : fsm_state_reg
        if (rst) begin
            curr_state <= ST_KCK_IDLE;
        end else begin
            curr_state <= next_state;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Round counter
    ///////////////////////////////////////////////////////////////////////////////////////////////


    assign round_cnt_is_zero = (round_cnt_q == {C_CNT_WIDTH{1'b0}}) ? 1'b1 : 1'b0;

    always_ff @(posedge clk or posedge rst)
    begin : round_cnt
        if (rst) begin
            round_cnt_q <= '0;
        end else begin
            if (round_cnt_ce) begin
                round_cnt_q <= round_cnt_d;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Busy indication
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign busy_set = compute_permutation | compute_share_c;

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            busy <= 1'b0;
        end else begin
            if (busy_set) begin
                busy <= 1'b1;
            end else if (busy_clr) begin
                busy <= 1'b0;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registered bit_flip_error
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            bit_flip_err_q <= 1'b0;
        end else begin
            if (bit_flip_err_set) begin
                bit_flip_err_q <= 1'b1;
            end
        end
    end

    assign bit_flip_err = bit_flip_err_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Internal signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign loading_data = (data_in_valid_q && (data_in_type_q == C_KCK_DIN_DATA));
    assign loading_share_a = (data_in_valid_q && (data_in_type_q == C_KCK_DIN_SHARE_A));
    assign loading_share_b = (data_in_valid_q && (data_in_type_q == C_KCK_DIN_SHARE_B));

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Control of datapath, merge of input control and FSM controls
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Feed Rate part head from its tail (rotating shift register on R part only) when:
    //      1. Reading data out -> Output state needs to be the same after readout!
    assign sel_r_tail = get_output_q;

    // Select "data_in" input to "rate" part of state when:
    //      1. Loading data -> Feed data input only to "rate"
    //      2. When computing permutation -> Not functionally important, to avoid glitching of
    //              the states into R head mux.
    assign sel_r_data_in = loading_data | compute_permutation;

    // Select "data_in" on "capacity" part of state for A,B when:
    //      1. Loading share A or B
    assign sel_c_data_in_a_b = loading_share_a | loading_share_b;

    // XORing of the Rate state tail with state input when:
    //      1. Loading input data to state A -> XOR with state which already contains share A
    assign sel_xor_mask = loading_data;

    // Clock enable Rate part of State A when:
    //      1. Computing permutation or Share C
    //      2. Loading input data
    //      3. Loading share A
    //      4. Reading output
    assign state_a_rate_ce = fsm_state_a_b_ce | loading_data | loading_share_a | get_output_q;

    // Clock enable Capacity part of State A when:
    //      1. Computing permutation or Share C
    //      2. Loading share A
    assign state_a_capacity_ce = fsm_state_a_b_ce | loading_share_a;

    // Clock enable Rate parts of State B when:
    //      1. Computing permutation or Share C
    //      3. Loading share B
    //      4. Reading output
    assign state_b_rate_ce = fsm_state_a_b_ce | loading_share_b | get_output_q;

    // Clock enable Capacity parts of State B when:
    assign state_b_capacity_ce = fsm_state_a_b_ce | loading_share_b;

    // Clock enable Rate parts of State B when:
    //      1. Computing permutation or Share C
    //      4. Reading output
    assign state_c_rate_ce = fsm_state_c_ce | get_output_q;

    // Clock enable R part of State C when:
    //      1. Computing permutation or Share C
    assign state_c_capacity_ce = fsm_state_c_ce;

    // Preloading mask for changing of the guards
    assign guards_pload = (data_in_valid_q && (data_in_type_q == C_KCK_DIN_GUARDS));
    assign guards_ce = guards_pload | fsm_guards_ce;

    // Round number -> Given by round counter
    assign round_nr = round_cnt_q[4:0];

    // Clock enable for output data register:
    assign data_out_reg_ce = get_output_q & fsm_idle;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on

endmodule