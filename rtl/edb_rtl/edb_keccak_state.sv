/**************************************************************************************************
* EDB - KECCAK state
*
*   -   local copy of ts_keccak_state from ts_crypto_blocks with ommitted lines 157-164 from 
*       original file. In this module it is located in always_comb block on lines 160-170. 
*       The change is done to avoid error, caused by the same values of P_DATA_WIDTH, P_RATE_BITS
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module edb_keccak_state #(
        // With of line in Keccak state [bits]
        parameter int P_LANE_WIDTH          = 64,

        // Width of input/output data [bits]
        parameter int P_DATA_WIDTH          = 32,

        // Rate (r) of the Keccak function [bytes]
        parameter int P_RATE                = 136,

        // Complete width of the Keccak state
        parameter int P_P                   = 1600
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Absorb single bit of string Y
        input  logic                        absorb_string_bit,

        // XOR 1 into head (last bit of state) of C
        input  logic                        xor_c_head,

        // Permutation selector -> Next state given by round output
        input  logic                        sel_perm,

        // Direct feed of top of the "rate" part of the state with bottom of "rate" part of
        // the state
        input  logic                        sel_r_tail,

        // Select input data to feed into the "rate" and "capacity" parts of the state
        input  logic                        sel_r_data_in,
        input  logic                        sel_c_data_in,

        // Select bottom of "rate" part of the state as XOR mask
        input  logic                        sel_xor_mask,

        // Clock enables for r,c parts of the Keccak state
        input  logic                        rate_ce,
        input  logic                        capacity_ce,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input for pre-loading the state
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input for preloading to the state.
        input  logic [P_DATA_WIDTH-1:0]     data_in,

        // String(Y)-input (for ISAP)
        input  logic                        string_bit,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // State input / next permutation round
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Keccak current state in one long vector
        output logic [P_P-1:0]              state_out,

        // Keccak next state (permutation output) in one long vector
        input  logic [P_P-1:0]              state_in
    );

    localparam P_RATE_BITS = P_RATE * 8;
    localparam P_CAP_BITS = P_P - P_RATE_BITS;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak state linearized in two large shift registers:
    //      R - Rate
    //      C - Capacity
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_RATE_BITS-1:0]     r_d;
    logic [P_RATE_BITS-1:0]     r_q;

    logic [P_CAP_BITS-1:0]      c_d;
    logic [P_CAP_BITS-1:0]      c_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak state linearized in two large shift registers
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_RATE_BITS-1:0]     r_next_rnd;
    logic [P_CAP_BITS-1:0]      c_next_rnd;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Head (highest bits - input to the state)
    // Tail (lowest bits - output of the state)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_DATA_WIDTH-1:0]    r_head_d;
    logic [P_DATA_WIDTH-1:0]    c_head_d;
    logic [P_DATA_WIDTH-1:0]    r_tail_q;
    logic [P_DATA_WIDTH-1:0]    c_tail_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // XORing of input data
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_DATA_WIDTH-1:0]    xor_mask;
    logic [P_DATA_WIDTH-1:0]    data_in_xored;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Index conversions
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Connect tails to bottom part of the state
    assign r_tail_q = r_q[P_DATA_WIDTH - 1 : 0];
    assign c_tail_q = c_q[P_DATA_WIDTH - 1 : 0];

    // Connect R,C to full state
    assign state_out = {c_q, r_q};

    // Split full next state to R,C
    assign r_next_rnd = state_in[P_RATE_BITS - 1 : 0];
    assign c_next_rnd = state_in[P_P - 1 : P_RATE_BITS];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // XOR of input data -> Loading of message into the state
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign xor_mask = (sel_xor_mask) ? r_tail_q : {P_DATA_WIDTH{1'b0}};
    assign data_in_xored = data_in ^ xor_mask;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // R next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        if (sel_perm) begin
            r_head_d = r_next_rnd[P_RATE_BITS - 1 : P_RATE_BITS - P_DATA_WIDTH];
        end else if (sel_r_data_in) begin
            r_head_d = data_in_xored;
        end else if (sel_r_tail) begin
            r_head_d = r_tail_q;
        end else begin
            r_head_d = c_tail_q;
        end
    end

    //------------------------------------------------------------------------------//
    //Next block is the only difference in this file from original ts_keccak_state  //
    //------------------------------------------------------------------------------//
    always_comb
    begin : r_next_state
        r_d[P_RATE_BITS - 1 : P_RATE_BITS - P_DATA_WIDTH] = r_head_d;

        // Bit 7 corresponds to MSB bit of first byte of "rate". According to reference
        // implementation, this is first bit of the state, therefore a bit that single
        // bit input is absorbed to!
        if (absorb_string_bit) begin
            r_d[7] = r_q[7] ^ string_bit;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // C next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    always_comb
    begin
        if (sel_perm) begin
            c_head_d = c_next_rnd[P_CAP_BITS - 1 : P_CAP_BITS - P_DATA_WIDTH];
        end else if (sel_c_data_in) begin
            c_head_d = data_in_xored;
        end else begin
            c_head_d[P_DATA_WIDTH - 1 : 0] = r_tail_q[P_DATA_WIDTH - 1 : 0];

            if (xor_c_head) begin
                c_head_d[P_DATA_WIDTH - 8] = c_q[P_CAP_BITS - 8] ^ 1'b1;
            end
        end
    end

    always_comb
    begin : c_next_state
        c_d[P_CAP_BITS - 1 : P_CAP_BITS - P_DATA_WIDTH] = c_head_d;

        // Calculate round
        if (sel_perm) begin
            c_d[P_CAP_BITS - P_DATA_WIDTH - 1 : 0] = c_next_rnd[P_CAP_BITS - P_DATA_WIDTH - 1 : 0];

        // Rotate
        end else begin
            c_d[P_CAP_BITS - P_DATA_WIDTH - 1 : 0] = c_q[P_CAP_BITS - 1 : P_DATA_WIDTH];
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State registers
    //  Separate clock enabling for "r" and "c" parts of the state
    //
    //  The state register is INTENTIONALLY not reset to reduce area!
    //
    //  All states in the implementation (A,B,C) are correctly pre-loaded due to loading of
    //  share A, share B and computation of share C!
    //
    //  The permutation functions check that states are not X when it is performed!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk)
    begin : keccak_state_r
        if (rate_ce) begin
            r_q[P_RATE_BITS - 1 : 0] <= r_d[P_RATE_BITS - 1 : 0];
        end

        if (rate_ce | absorb_string_bit) begin
            r_q[7] <= r_d[7];
        end
    end

    always_ff @(posedge clk)
    begin : keccak_state_c
        if (capacity_ce) begin
            c_q[P_CAP_BITS - 1 : 0] <= c_d[P_CAP_BITS - 1 : 0];
        end

        if (xor_c_head) begin
            c_q[P_CAP_BITS - 8] <= c_d[P_CAP_BITS - 8];
        end
    end

endmodule