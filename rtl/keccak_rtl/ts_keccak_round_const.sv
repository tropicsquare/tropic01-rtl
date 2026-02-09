/**************************************************************************************************
* Tropic Square Keccak - Round constants
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_round_const #(
        // With of line in Keccak permutation state
        parameter int P_LANE_WIDTH          = 64,

        // Number of rounds
        parameter int P_NUM_ROUNDS          = 12 + 2 * $clog2(P_LANE_WIDTH - 1)
    )(
        // No clock -> Combinatorial block only

        // Lane [0,0] input
        input  logic [P_LANE_WIDTH-1:0]     lane_in,

        // Round number
        input  logic [7:0]                  round_nr,

        // Lane [0,0] output
        output logic [P_LANE_WIDTH-1:0]     lane_out
    );

    // Round constants are in reversed order since round counter counts from P_NUM_ROUNDS-1 to zero!

    localparam [P_LANE_WIDTH-1:0] P_ROUND_CONSTANTS[24] = {
        64'h0000000000000001,
        64'h0000000000008082,
        64'h800000000000808A,
        64'h8000000080008000,

        64'h000000000000808B,
        64'h0000000080000001,
        64'h8000000080008081,
        64'h8000000000008009,

        64'h000000000000008A,
        64'h0000000000000088,
        64'h0000000080008009,
        64'h000000008000000A,

        64'h000000008000808B,
        64'h800000000000008B,
        64'h8000000000008089,
        64'h8000000000008003,

        64'h8000000000008002,
        64'h8000000000000080,
        64'h000000000000800A,
        64'h800000008000000A,

        64'h8000000080008081,
        64'h8000000000008080,
        64'h0000000080000001,
        64'h8000000080008008
    };

    localparam P_RND_OFFSET = 12 + 2 * $clog2(P_LANE_WIDTH - 1) - 1;

    logic [P_LANE_WIDTH-1:0] round_constant;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Compute iota
    ///////////////////////////////////////////////////////////////////////////////////////////////

    always_comb
    begin
        round_constant = P_ROUND_CONSTANTS[(P_RND_OFFSET - round_nr) % (P_RND_OFFSET+1)][P_LANE_WIDTH-1:0];
    end;

    assign lane_out = lane_in ^ round_constant[P_LANE_WIDTH-1:0];


endmodule
