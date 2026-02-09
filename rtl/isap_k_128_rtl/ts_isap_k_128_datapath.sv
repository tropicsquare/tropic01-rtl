/**************************************************************************************************
* ISAP-K-128 datapath
*
* Contains:
*   - Data mux
*   - State A (pipeline A)
*   - State B (pipeline B)
*   - Round A
*   - Round B
*   - Output multiplexor
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_isap_k_128_datapath #(
        // With of lane in Keccak state [bits]
        parameter int P_LANE_WIDTH          = 16,

        // Rate (r) of the Keccak function [bytes]
        parameter int P_RATE                = 18,

        // Number of Keccak rounds
        parameter int P_NUM_ROUNDS          = 12 + 2 * $clog2(P_LANE_WIDTH - 1),

        // Data width input
        parameter int P_DATA_WIDTH          = 16
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals (data mux)
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialization vector type:
        //      0 - IVKE - Encryption Key (for encryption / decryption)
        //      1 - IVKA - bhentication Key (For last round of bhentication and tag
        //                                      computation)
        input  logic                        iv_sel,

        // String (Y) selector:
        //      0 - ISAP nonce (input to the algorithm)
        //      1 - Bottom K bits of previous sponge state
        input  logic                        string_sel,

        // Data input selector
        input  logic [2:0]                  data_in_sel,

        // Selector counter
        input  logic [6:0]                  sel_cnt,

        // Save sponge A state for ISAP_RK during ISAP_MAC
        input  logic                        state_cache_ce,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals for sponges A,B,C
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Permutation selector -> Next state given by round output
        input  logic                        sel_perm,

        // Direct feed of top of the "rate" part of the state with bottom of "rate" part of
        // the state
        input  logic                        sel_r_tail_a_b_c,

        // Select "data_in" as input data source to "rate" / "capacity" parts of the state
        input  logic                        sel_r_data_in_a,

        input  logic                        sel_c_data_in_a,
        input  logic                        sel_c_data_in_b,
        input  logic                        sel_c_data_in_c,

        // XOR 1 into head (last bit of state) of capacity of sponge A
        input  logic                        xor_c_head_a,

        // Absorb single bit of ISAP nonce
        input  logic                        absorb_string_bit_a,

        // Select bottom of "rate" part of the state as XOR mask
        input  logic                        sel_xor_mask,

        // Clock enables for parts of states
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

        // Ungate the ISAP tag
        input  logic                        ungate_tag,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [15:0]                 data_in,
        input  logic [127:0]                key_in,
        input  logic [127:0]                nonce_in,

        output logic [15:0]                 data_out,
        output logic [127:0]                tag_out
    );

    genvar y,x,i;

    // Full width of Keccak state
    localparam P_P = P_LANE_WIDTH * 5 * 5;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak states:
    //      - One for encrypt / decrypt
    //      - One for bhneticate
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Cube format (5 x 5 x P_LANE_WIDTH bits)
    logic [P_LANE_WIDTH-1:0]    state_a_cube[5][5];
    logic [P_LANE_WIDTH-1:0]    state_b_cube[5][5];
    logic [P_LANE_WIDTH-1:0]    state_c_cube[5][5];

    // Linear format (vector of P_P length)
    logic [P_P-1:0]             state_a_linear;
    logic [P_P-1:0]             state_b_linear;
    logic [P_P-1:0]             state_c_linear;

    // Linear states for tag, gated
    logic [127:0]               state_a_tag;
    logic [127:0]               state_b_tag;
    logic [127:0]               state_c_tag;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output of the round (next state)
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Cube format (5 x 5 x P_LANE_WIDTH bits)
    logic [P_LANE_WIDTH-1:0]    round_a_cube[5][5];
    logic [P_LANE_WIDTH-1:0]    round_b_cube[5][5];
    logic [P_LANE_WIDTH-1:0]    round_c_cube[5][5];

    // Linear format (vector of P_P length)
    logic [P_P-1:0]             round_a_linear;
    logic [P_P-1:0]             round_b_linear;
    logic [P_P-1:0]             round_c_linear;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Inputs to individual states
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Regular data input
    logic [P_DATA_WIDTH-1:0]    data_in_a_b;
    logic [P_DATA_WIDTH-1:0]    data_in_c;

    logic                       string_bit_a;
    logic [15:0]                data_out_d;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Input data multiplexor
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_isap_k_128_data_mux ts_isap_k_128_data_mux_inst (
        // Clock and synchronized reset
        .clk                        (clk),
        .rst                        (rst),

        // Control signals
        .iv_sel                     (iv_sel),
        .string_sel                 (string_sel),
        .data_in_sel                (data_in_sel),
        .sel_cnt                    (sel_cnt),
        .state_cache_ce             (state_cache_ce),

        // Datapath
        .data_in                    (data_in),
        .nonce_in                   (nonce_in),
        .key_in                     (key_in),
        .r_tail_state_a             (state_a_linear[15:0]),
        .r_tail_state_b             (state_b_linear[15:0]),
        .r_tail_state_c             (state_c_linear[15:0]),

        .data_in_a_b                (data_in_a_b),
        .data_in_c                  (data_in_c),

        .string_bit_a               (string_bit_a),
        .data_out_d                 (data_out_d)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak state A
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_state #(
        .P_LANE_WIDTH               (P_LANE_WIDTH),
        .P_DATA_WIDTH               (P_DATA_WIDTH),
        .P_RATE                     (P_RATE),
        .P_P                        (P_P)
    ) ts_keccak_state_a_inst (

        // Clock
        .clk                        (clk),

        // Control signals
        .absorb_string_bit          (absorb_string_bit_a),
        .xor_c_head                 (xor_c_head_a),
        .sel_perm                   (sel_perm),
        .sel_r_tail                 (sel_r_tail_a_b_c),
        .sel_r_data_in              (sel_r_data_in_a),
        .sel_c_data_in              (sel_c_data_in_a),
        .sel_xor_mask               (sel_xor_mask),
        .rate_ce                    (state_a_rate_ce),
        .capacity_ce                (state_a_capacity_ce),

        // Datapath input for preloading to the state.
        .data_in                    (data_in_a_b),
        .string_bit                 (string_bit_a),

        // State input / next permutation round
        .state_out                  (state_a_linear),
        .state_in                   (round_a_linear)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak state B
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_state #(
        .P_LANE_WIDTH               (P_LANE_WIDTH),
        .P_DATA_WIDTH               (P_DATA_WIDTH),
        .P_RATE                     (P_RATE),
        .P_P                        (P_P)
    ) ts_keccak_state_b_inst (

        // Clock
        .clk                        (clk),

        // Control signals
        .absorb_string_bit          (1'b0),                 // Data held only in pipeline A
        .xor_c_head                 (1'b0),                 // Data held only in pipeline A
        .sel_perm                   (sel_perm),
        .sel_r_tail                 (sel_r_tail_a_b_c),
        .sel_r_data_in              (1'b0),                 // Data held only in pipeline A
        .sel_c_data_in              (sel_c_data_in_b),
        .sel_xor_mask               (sel_xor_mask),
        .rate_ce                    (state_b_rate_ce),
        .capacity_ce                (state_b_capacity_ce),

        // Datapath input for preloading to the state.
        .data_in                    (data_in_a_b),
        .string_bit                 (1'b0),                 // Data held only in pipeline A

        // State input / next permutation round
        .state_out                  (state_b_linear),
        .state_in                   (round_b_linear)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak state C
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_state #(
        .P_LANE_WIDTH               (P_LANE_WIDTH),
        .P_DATA_WIDTH               (P_DATA_WIDTH),
        .P_RATE                     (P_RATE),
        .P_P                        (P_P)
    ) ts_keccak_state_c_inst (

        // Clock
        .clk                        (clk),

        // Control signals
        .absorb_string_bit          (1'b0),                 // Data held only in pipeline A
        .xor_c_head                 (1'b0),                 // Data held only in pipeline A
        .sel_perm                   (sel_perm),
        .sel_r_tail                 (sel_r_tail_a_b_c),
        .sel_r_data_in              (1'b0),                 // Data held only in pipeline A
        .sel_c_data_in              (sel_c_data_in_c),
        .sel_xor_mask               (sel_xor_mask),
        .rate_ce                    (state_c_rate_ce),
        .capacity_ce                (state_c_capacity_ce),

        // Datapath input for preloading to the state.
        .data_in                    (data_in_c),
        .string_bit                 (1'b0),                 // Data held only in pipeline A

        // State input / next permutation round
        .state_out                  (state_c_linear),
        .state_in                   (round_c_linear)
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
        .P_LANE_WIDTH               (P_LANE_WIDTH),
        .P_NUM_ROUNDS               (P_NUM_ROUNDS)
    ) ts_keccak_round_shared_inst (
        // Clock
        .clk                        (clk),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        .guards_pload               (guards_pload),
        .guards_ce                  (guards_ce),

        .round_nr                   (round_nr),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////

        .guards_in                  (data_in[3:0]),

        // State input
        .state_a_cube               (state_a_cube),
        .state_b_cube               (state_b_cube),
        .state_c_cube               (state_c_cube),

        // Round output
        .round_a_cube               (round_a_cube),
        .round_b_cube               (round_b_cube),
        .round_c_cube               (round_c_cube)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_isap_k_128_output_reg ts_isap_k_128_output_reg_inst (
        // Clock and synchronized reset
        .clk                        (clk),
        .rst                        (rst),

        // Datapath
        .data_out_d                 (data_out_d),
        .data_out                   (data_out)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Gate the states by explicit AND gates and propage the tag_out only when the sponges contain
    // a valid data for tag. Otherwise, we would XOR the whole state combinatorially, and this
    // could give us side channel due to glitch consumption.
    ///////////////////////////////////////////////////////////////////////////////////////////////

    generate
        for (i = 0; i < 128; i++) begin
            gate_and_2 gate_and_2_state_a_inst (
                .a      (state_a_linear[i]),
                .b      (ungate_tag),

                .y      (state_a_tag[i])
            );

            gate_and_2 gate_and_2_state_b_inst (
                .a      (state_b_linear[i]),
                .b      (ungate_tag),

                .y      (state_b_tag[i])
            );

            gate_and_2 gate_and_2_state_c_inst (
                .a      (state_c_linear[i]),
                .b      (ungate_tag),

                .y      (state_c_tag[i])
            );
        end
    endgenerate;

    assign tag_out = state_a_tag ^ state_b_tag ^ state_c_tag;

endmodule