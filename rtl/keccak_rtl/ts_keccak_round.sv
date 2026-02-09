/**************************************************************************************************
* Tropic Square Keccak - Keccak round simple
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_round #(
        // With of lane in Keccak state [bits]
        parameter int P_LANE_WIDTH          = 64,

        // Number of Keccak rounds
        parameter int P_NUM_ROUNDS          = 12 + 2 * $clog2(P_LANE_WIDTH - 1)
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [7:0]                  round_nr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////

        // State input
        input  logic [P_LANE_WIDTH-1:0]     state_cube[5][5],

        // Round output
        output logic [P_LANE_WIDTH-1:0]     round_cube[5][5]
    );

    // Output of Pi func
    logic [P_LANE_WIDTH-1:0]    pi_out[5][5];

    // 3 x output of Chi func
    logic [P_LANE_WIDTH-1:0]    chi_out[5][5];

    // Lane with round constant XORed
    logic [P_LANE_WIDTH-1:0]    lane_with_round_const;

    // Output of Iota function (only state A)
    logic [P_LANE_WIDTH-1:0]    iota_out[5][5];

    genvar y,x,i;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Theta-Rho-Pi calculations
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_theta_rho_pi #(
        .P_LANE_WIDTH       (P_LANE_WIDTH)
    ) ts_keccak_theta_rho_pi_a_inst (
        .state_in           (state_cube),
        .pi_out             (pi_out)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Chi
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_chi #(
        .P_LANE_WIDTH       (P_LANE_WIDTH)
    ) ts_keccak_chi_inst (
        .pi_out             (pi_out),
        .chi_out            (chi_out)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Round constant
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_round_const #(
        .P_LANE_WIDTH       (P_LANE_WIDTH),
        .P_NUM_ROUNDS       (P_NUM_ROUNDS)
    ) ts_keccak_round_const_inst (
        .lane_in            (chi_out[0][0]),
        .round_nr           (round_nr),

        .lane_out           (lane_with_round_const)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Iota -> Mostly rewiring, don't place in a sub-block to avoid feedthrough LINTs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (y = 0; y < 5; y++) begin
            for (x = 0; x < 5; x++) begin
                if (x == 0 && y == 0) begin
                    assign iota_out[y][x] = lane_with_round_const;
                end else begin
                    assign iota_out[y][x] = chi_out[y][x];
                end
            end
        end
    endgenerate

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output of Round A, B, C
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign round_cube = iota_out;

endmodule
