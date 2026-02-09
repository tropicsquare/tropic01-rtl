/**************************************************************************************************
* Tropic Square Keccak - Datapath
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_datapath #(
        // With of lane in Keccak state [bits]
        parameter int P_LANE_WIDTH          = 64,

        // Width of input/output data [bits]
        parameter int P_DATA_WIDTH          = 32,

        // Rate (r) of the Keccak function [bytes]
        parameter int P_RATE                = 136,

        // Number of Keccak rounds
        parameter int P_NUM_ROUNDS          = 12 + 2 * $clog2(P_LANE_WIDTH - 1)
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input logic                         clk,
        input logic                         rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Permutation selector -> Next state given by round output
        input  logic                        sel_perm,

        // Direct feed of top of the "rate" part of the state with bottom of "rate" part of
        // the state
        input  logic                        sel_r_tail,

        // Select "data_in" as input data source to "rate" / "capacity" parts of the state
        input  logic                        sel_r_data_in,
        input  logic                        sel_c_data_in_a_b,
        input  logic                        sel_c_data_in_c,

        // Select bottom of "rate" part of the state as XOR mask
        input  logic                        sel_xor_mask,

        // Clock enables for r,s parts of the Keccak state
        input  logic                        state_a_rate_ce,
        input  logic                        state_a_capacity_ce,
        input  logic                        state_b_rate_ce,
        input  logic                        state_b_capacity_ce,
        input  logic                        state_c_rate_ce,
        input  logic                        state_c_capacity_ce,

        // Preload guards register
        input  logic                        guards_pload,
        input  logic                        guards_ce,

        // Round number
        input  logic [4:0]                  round_nr,

        // Clock enable for output register
        input  logic                        data_out_reg_ce,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [P_DATA_WIDTH-1:0]     data_in,

        output logic [P_DATA_WIDTH-1:0]     data_out,
        output logic [P_DATA_WIDTH-1:0]     data_out_a,
        output logic [P_DATA_WIDTH-1:0]     data_out_b,
        output logic [P_DATA_WIDTH-1:0]     data_out_c
    );

    // Full width of Keccak state
    localparam P_P = P_LANE_WIDTH * 5 * 5;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // 3 x Current Keccak state (flip-flops)
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Cube format (5 x 5 x P_LANE_WIDTH bits)
    logic [P_LANE_WIDTH-1:0]    state_a_cube[5][5];
    logic [P_LANE_WIDTH-1:0]    state_b_cube[5][5];
    logic [P_LANE_WIDTH-1:0]    state_c_cube[5][5];

    // Linear format (vector of P_P length)
    logic [P_P-1:0]             state_a_linear;
    logic [P_P-1:0]             state_b_linear;
    logic [P_P-1:0]             state_c_linear;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output of the round (next state)
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Cube format (5 x 5 x P_LANE_WIDTH bits)
    logic [P_LANE_WIDTH-1:0]    round_a_cube[5][5];
    logic [P_LANE_WIDTH-1:0]    round_b_cube[5][5];
    logic [P_LANE_WIDTH-1:0]    round_c_cube[5][5];

    // Linear format
    logic [P_P-1:0]             round_a_linear;
    logic [P_P-1:0]             round_b_linear;
    logic [P_P-1:0]             round_c_linear;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Input data to individual states
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_DATA_WIDTH-1:0]    data_in_a_b;
    logic [P_DATA_WIDTH-1:0]    data_in_c;

    genvar y,x,i;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Data mux for input data
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_data_mux #(
        .P_DATA_WIDTH           (P_DATA_WIDTH)
    ) ts_keccak_data_mux_inst (
        // Clock and synchronized reset
        .clk                    (clk),
        .rst                    (rst),

        // Datapath
        .r_tail_state_a         (state_a_linear[P_DATA_WIDTH-1:0]),
        .r_tail_state_b         (state_b_linear[P_DATA_WIDTH-1:0]),
        .data_in                (data_in),
        .data_in_a_b            (data_in_a_b),
        .data_in_c              (data_in_c)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak state A
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_state #(
        .P_LANE_WIDTH       (P_LANE_WIDTH),
        .P_DATA_WIDTH       (P_DATA_WIDTH),
        .P_RATE             (P_RATE),
        .P_P                (P_P)
    ) ts_keccak_state_a_inst (

        // Clock
        .clk                (clk),

        // Control signals
        .absorb_string_bit  (1'b0),         // Only needed for ISAP
        .xor_c_head         (1'b0),         // Only needed for ISAP
        .sel_perm           (sel_perm),
        .sel_r_tail         (sel_r_tail),
        .sel_r_data_in      (sel_r_data_in),
        .sel_c_data_in      (sel_c_data_in_a_b),
        .sel_xor_mask       (sel_xor_mask),
        .rate_ce            (state_a_rate_ce),
        .capacity_ce        (state_a_capacity_ce),

        // Datapath input for preloading to the state.
        .data_in            (data_in_a_b),
        .string_bit         (1'b0),         // Only needed for ISAP

        // State input / next permutation round
        .state_out          (state_a_linear),
        .state_in           (round_a_linear)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak state B
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_state #(
        .P_LANE_WIDTH       (P_LANE_WIDTH),
        .P_DATA_WIDTH       (P_DATA_WIDTH),
        .P_RATE             (P_RATE),
        .P_P                (P_P)
    ) ts_keccak_state_b_inst (

        // Clock
        .clk                (clk),

        // Control signals
        .absorb_string_bit  (1'b0),         // Only needed for ISAP
        .xor_c_head         (1'b0),         // Only needed for ISAP
        .sel_perm           (sel_perm),
        .sel_r_tail         (sel_r_tail),
        .sel_r_data_in      (sel_r_data_in),
        .sel_c_data_in      (sel_c_data_in_a_b),
        .sel_xor_mask       (sel_xor_mask),
        .rate_ce            (state_b_rate_ce),
        .capacity_ce        (state_b_capacity_ce),

        // Datapath input for preloading to the state.
        .data_in            (data_in_a_b),
        .string_bit         (1'b0),         // Only needed for ISAP

        // State input / next permutation round
        .state_out          (state_b_linear),
        .state_in           (round_b_linear)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak state C
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_state #(
        .P_LANE_WIDTH       (P_LANE_WIDTH),
        .P_DATA_WIDTH       (P_DATA_WIDTH),
        .P_RATE             (P_RATE),
        .P_P                (P_P)
    ) ts_keccak_state_c_inst (

        // Clock
        .clk                (clk),

        // Control signals
        .absorb_string_bit  (1'b0),         // Only needed for ISAP
        .xor_c_head         (1'b0),         // Only needed for ISAP
        .sel_perm           (sel_perm),
        .sel_r_tail         (sel_r_tail),
        .sel_r_data_in      (sel_r_data_in),
        .sel_c_data_in      (sel_c_data_in_c),
        .sel_xor_mask       (sel_xor_mask),
        .rate_ce            (state_c_rate_ce),
        .capacity_ce        (state_c_capacity_ce),

        // Datapath input for preloading to the state.
        .data_in            (data_in_c),
        .string_bit         (1'b0),         // Only needed for ISAP

        // State input / next permutation round
        .state_out          (state_c_linear),
        .state_in           (round_c_linear)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State conversion: Linear register <-> 3 dimensional cube
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (y = 0; y < 5; y++) begin
            for (x = 0; x < 5; x++) begin

                // Convert current state Linear -> Cube
                assign state_a_cube[x][y] =
                    state_a_linear[x * 5 * P_LANE_WIDTH + y * P_LANE_WIDTH +: P_LANE_WIDTH];
                assign state_b_cube[x][y] =
                    state_b_linear[x * 5 * P_LANE_WIDTH + y * P_LANE_WIDTH +: P_LANE_WIDTH];
                assign state_c_cube[x][y] =
                    state_c_linear[x * 5 * P_LANE_WIDTH + y * P_LANE_WIDTH +: P_LANE_WIDTH];

                // Convert permutation output Cube -> Linear
                assign round_a_linear[x * 5 * P_LANE_WIDTH + y * P_LANE_WIDTH +: P_LANE_WIDTH] =
                    round_a_cube[x][y];
                assign round_b_linear[x * 5 * P_LANE_WIDTH + y * P_LANE_WIDTH +: P_LANE_WIDTH] =
                    round_b_cube[x][y];
                assign round_c_linear[x * 5 * P_LANE_WIDTH + y * P_LANE_WIDTH +: P_LANE_WIDTH] =
                    round_c_cube[x][y];
            end
        end
    endgenerate

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak round (three share implementation)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_round_shared #(
        .P_LANE_WIDTH          (P_LANE_WIDTH),
        .P_NUM_ROUNDS          (P_NUM_ROUNDS)
    ) ts_keccak_round_shared_inst (
        // Clock
        .clk                    (clk),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        .guards_pload           (guards_pload),
        .guards_ce              (guards_ce),

        .round_nr               (round_nr),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////

        .guards_in              (data_in[3:0]),

        // State input
        .state_a_cube           (state_a_cube),
        .state_b_cube           (state_b_cube),
        .state_c_cube           (state_c_cube),

        // Round output
        .round_a_cube           (round_a_cube),
        .round_b_cube           (round_b_cube),
        .round_c_cube           (round_c_cube)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_data_out_reg #(
        .P_DATA_WIDTH           (P_DATA_WIDTH)
    ) ts_keccak_data_out_reg_inst (
        // Clock and synchronized reset
        .clk                    (clk),
        .rst                    (rst),

        // Control signals
        .data_out_reg_ce        (data_out_reg_ce),

        // Datapath
        .state_a_linear_tail    (state_a_linear[P_DATA_WIDTH - 1 : 0]),
        .state_b_linear_tail    (state_b_linear[P_DATA_WIDTH - 1 : 0]),
        .state_c_linear_tail    (state_c_linear[P_DATA_WIDTH - 1 : 0]),

        .data_out_a             (data_out_a),
        .data_out_b             (data_out_b),
        .data_out_c             (data_out_c),

        .data_out               (data_out)
    );

endmodule