/**************************************************************************************************
* Tropic Square Keccak - Guards chaning
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_guards #(
        // With of line in Keccak permutation state
        parameter int P_LANE_WIDTH          = 64
    )(
        //////////////////////////////////////////////////////////////////////////////////////
        // Clock
        //////////////////////////////////////////////////////////////////////////////////////
        input logic                         clk,

        //////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        //////////////////////////////////////////////////////////////////////////////////////
        // Preload the Guards
        input logic                         guards_pload,

        // Clock enable for guards
        input logic                         guards_ce,

        //////////////////////////////////////////////////////////////////////////////////////
        // Datapath connection
        //////////////////////////////////////////////////////////////////////////////////////

        // Pi outputs - Planes 3 and 4
        input  logic [P_LANE_WIDTH-1:0]     pi_out_b_3[5],
        input  logic [P_LANE_WIDTH-1:0]     pi_out_b_4[5],

        input  logic [P_LANE_WIDTH-1:0]     pi_out_c_3[5],
        input  logic [P_LANE_WIDTH-1:0]     pi_out_c_4[5],

        // Chi outputs - Planes 3 and 4
        input  logic [P_LANE_WIDTH-1:0]     chi_out_a_3[5],
        input  logic [P_LANE_WIDTH-1:0]     chi_out_b_3[5],
        input  logic [P_LANE_WIDTH-1:0]     chi_out_c_3[5],

        input  logic [P_LANE_WIDTH-1:0]     chi_out_a_4[5],
        input  logic [P_LANE_WIDTH-1:0]     chi_out_b_4[5],
        input  logic [P_LANE_WIDTH-1:0]     chi_out_c_4[5],

        // Guard outputs - Planes 3 and 4
        output logic [P_LANE_WIDTH-1:0]     after_guards_a_3[5],
        output logic [P_LANE_WIDTH-1:0]     after_guards_b_3[5],
        output logic [P_LANE_WIDTH-1:0]     after_guards_c_3[5],

        output logic [P_LANE_WIDTH-1:0]     after_guards_a_4[5],
        output logic [P_LANE_WIDTH-1:0]     after_guards_b_4[5],
        output logic [P_LANE_WIDTH-1:0]     after_guards_c_4[5],

        // Data input (for loading the guard)
        input  logic [3:0]                  guards_in
    );

    // Current guards
    logic [3:0]                     guards_d;
    logic [3:0]                     guards_q;

    // Guards -> Unrolled to whole state
    logic [P_LANE_WIDTH-1:0]        guards_share_b[5][5];
    logic [P_LANE_WIDTH-1:0]        guards_share_c[5][5];


    //////////////////////////////////////////////////////////////////////////////////////////////
    // Get guard input
    //////////////////////////////////////////////////////////////////////////////////////////////
    assign guards_share_b[0][3][P_LANE_WIDTH - 1] = guards_q[0];
    assign guards_share_b[0][4][P_LANE_WIDTH - 1] = guards_q[1];
    assign guards_share_c[0][3][P_LANE_WIDTH - 1] = guards_q[2];
    assign guards_share_c[0][4][P_LANE_WIDTH - 1] = guards_q[3];

    genvar y,x,i;

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Get the bits that would be used as guards
    //////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (i = 0; i < P_LANE_WIDTH - 1; i++) begin
            assign guards_share_b[0][3][i] = pi_out_b_3[0][(i + 1) % P_LANE_WIDTH];
            assign guards_share_b[0][4][i] = pi_out_b_4[0][(i + 1) % P_LANE_WIDTH];
            assign guards_share_c[0][3][i] = pi_out_c_3[0][(i + 1) % P_LANE_WIDTH];
            assign guards_share_c[0][4][i] = pi_out_c_4[0][(i + 1) % P_LANE_WIDTH];
        end
    endgenerate

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Calculate guards B,C
    //////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (y = 1; y < 5; y++) begin
            assign guards_share_b[y][3][P_LANE_WIDTH - 1] = pi_out_b_3[y - 1][0];
            assign guards_share_b[y][4][P_LANE_WIDTH - 1] = pi_out_b_4[y - 1][0];

            assign guards_share_c[y][3][P_LANE_WIDTH - 1] = pi_out_c_3[y - 1][0];
            assign guards_share_c[y][4][P_LANE_WIDTH - 1] = pi_out_c_4[y - 1][0];

            for (i = 0; i < P_LANE_WIDTH - 1; i++) begin
                assign guards_share_b[y][3][i] = pi_out_b_3[y][(i + 1) % P_LANE_WIDTH];
                assign guards_share_b[y][4][i] = pi_out_b_4[y][(i + 1) % P_LANE_WIDTH];

                assign guards_share_c[y][3][i] = pi_out_c_3[y][(i + 1) % P_LANE_WIDTH];
                assign guards_share_c[y][4][i] = pi_out_c_4[y][(i + 1) % P_LANE_WIDTH];
            end
        end
    endgenerate

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Rest guards are zero
    //////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (y = 0; y < 5; y++) begin
            for (x = 0; x < 3; x++) begin
                assign guards_share_b[y][x] = {P_LANE_WIDTH{1'b0}};
                assign guards_share_c[y][x] = {P_LANE_WIDTH{1'b0}};
            end
        end
    endgenerate

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Apply guards
    //////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (y = 0; y < 5; y++) begin
            assign after_guards_a_3[y] = chi_out_a_3[y] ^ guards_share_b[y][3] ^ guards_share_c[y][3];
            assign after_guards_b_3[y] = chi_out_b_3[y] ^ guards_share_c[y][3];
            assign after_guards_c_3[y] = chi_out_c_3[y] ^ guards_share_b[y][3];
            assign after_guards_a_4[y] = chi_out_a_4[y] ^ guards_share_b[y][4] ^ guards_share_c[y][4];
            assign after_guards_b_4[y] = chi_out_b_4[y] ^ guards_share_c[y][4];
            assign after_guards_c_4[y] = chi_out_c_4[y] ^ guards_share_b[y][4];
        end
    endgenerate

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Guards register
    //////////////////////////////////////////////////////////////////////////////////////////////

    always_comb
    begin
        if (guards_pload) begin
            guards_d = guards_in;
        end else begin
            guards_d[0] = pi_out_b_3[4][0];
            guards_d[1] = pi_out_b_4[4][0];
            guards_d[2] = pi_out_c_3[4][0];
            guards_d[3] = pi_out_c_4[4][0];
        end
    end

    always_ff @(posedge clk)
    begin : guards_reg
        if (guards_ce) begin
            guards_q <= guards_d;
        end
    end


endmodule