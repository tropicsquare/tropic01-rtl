/**************************************************************************************************
* Tropic Square Keccak - Keccak round with 3 shares
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_round_shared #(
        // With of lane in Keccak state [bits]
        parameter int P_LANE_WIDTH          = 64,

        // Number of Keccak rounds
        parameter int P_NUM_ROUNDS          = 12 + 2 * $clog2(P_LANE_WIDTH - 1)
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        guards_pload,
        input  logic                        guards_ce,

        input  logic [4:0]                  round_nr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////

        input  logic [3:0]                  guards_in,

        // State input
        input  logic [P_LANE_WIDTH-1:0]     state_a_cube[5][5],
        input  logic [P_LANE_WIDTH-1:0]     state_b_cube[5][5],
        input  logic [P_LANE_WIDTH-1:0]     state_c_cube[5][5],

        // Round output
        output logic [P_LANE_WIDTH-1:0]     round_a_cube[5][5],
        output logic [P_LANE_WIDTH-1:0]     round_b_cube[5][5],
        output logic [P_LANE_WIDTH-1:0]     round_c_cube[5][5]
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // 3 x output of Pi func
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_LANE_WIDTH-1:0]    pi_out_a[5][5];
    logic [P_LANE_WIDTH-1:0]    pi_out_b[5][5];
    logic [P_LANE_WIDTH-1:0]    pi_out_c[5][5];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Guards signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Pi out - Plane 3 and 4
    logic [P_LANE_WIDTH-1:0]    pi_out_b_3[5];
    logic [P_LANE_WIDTH-1:0]    pi_out_b_4[5];

    logic [P_LANE_WIDTH-1:0]    pi_out_c_3[5];
    logic [P_LANE_WIDTH-1:0]    pi_out_c_4[5];

    // Chi outputs - Planes 3 and 4
    logic [P_LANE_WIDTH-1:0]    chi_out_a_3[5];
    logic [P_LANE_WIDTH-1:0]    chi_out_b_3[5];
    logic [P_LANE_WIDTH-1:0]    chi_out_c_3[5];

    logic [P_LANE_WIDTH-1:0]    chi_out_a_4[5];
    logic [P_LANE_WIDTH-1:0]    chi_out_b_4[5];
    logic [P_LANE_WIDTH-1:0]    chi_out_c_4[5];

    // Guard outputs - Planes 3 and 4
    logic [P_LANE_WIDTH-1:0]    after_guards_a_3[5];
    logic [P_LANE_WIDTH-1:0]    after_guards_b_3[5];
    logic [P_LANE_WIDTH-1:0]    after_guards_c_3[5];

    logic [P_LANE_WIDTH-1:0]    after_guards_a_4[5];
    logic [P_LANE_WIDTH-1:0]    after_guards_b_4[5];
    logic [P_LANE_WIDTH-1:0]    after_guards_c_4[5];

    // Guards applied
    logic [P_LANE_WIDTH-1:0]    after_guards_a[5][5];
    logic [P_LANE_WIDTH-1:0]    after_guards_b[5][5];
    logic [P_LANE_WIDTH-1:0]    after_guards_c[5][5];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // 3 x output of Chi func
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_LANE_WIDTH-1:0]    chi_out_a[5][5];
    logic [P_LANE_WIDTH-1:0]    chi_out_b[5][5];
    logic [P_LANE_WIDTH-1:0]    chi_out_c[5][5];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Lane with round constant XORed
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_LANE_WIDTH-1:0]    lane_with_round_const;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output of Iota function (only state A)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_LANE_WIDTH-1:0]    iota_out_a[5][5];

    genvar y,x,i;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Theta-Rho-Pi calculations
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_theta_rho_pi #(
        .P_LANE_WIDTH       (P_LANE_WIDTH)
    ) ts_keccak_theta_rho_pi_a_inst (
        .state_in           (state_a_cube),
        .pi_out             (pi_out_a)
    );

    ts_keccak_theta_rho_pi #(
        .P_LANE_WIDTH       (P_LANE_WIDTH)
    ) ts_keccak_theta_rho_pi_b_inst (
        .state_in           (state_b_cube),
        .pi_out             (pi_out_b)
    );

    ts_keccak_theta_rho_pi #(
        .P_LANE_WIDTH       (P_LANE_WIDTH)
    ) ts_keccak_theta_rho_pi_c_inst (
        .state_in           (state_c_cube),
        .pi_out             (pi_out_c)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // 3 x Chi-Shared
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_chi_shared #(
        .P_LANE_WIDTH       (P_LANE_WIDTH)
    ) ts_keccak_chi_shared_a_inst (
        .state_1            (pi_out_b),
        .state_2            (pi_out_c),

        .state_out          (chi_out_a)
    );

    ts_keccak_chi_shared #(
        .P_LANE_WIDTH       (P_LANE_WIDTH)
    ) ts_keccak_chi_shared_b_inst (
        .state_1            (pi_out_c),
        .state_2            (pi_out_a),

        .state_out          (chi_out_b)
    );

    ts_keccak_chi_shared #(
        .P_LANE_WIDTH       (P_LANE_WIDTH)
    ) ts_keccak_chi_shared_c_inst (
        .state_1            (pi_out_a),
        .state_2            (pi_out_b),

        .state_out          (chi_out_c)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Guards calculation
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Pick-up only planes 3 and 4 to input of guards
    generate
        for (i = 0; i < 5; i++) begin
            // Pi out
            assign pi_out_b_3[i] = pi_out_b[i][3];
            assign pi_out_b_4[i] = pi_out_b[i][4];

            assign pi_out_c_3[i] = pi_out_c[i][3];
            assign pi_out_c_4[i] = pi_out_c[i][4];

            // Chi outputs
            assign chi_out_a_3[i] = chi_out_a[i][3];
            assign chi_out_b_3[i] = chi_out_b[i][3];
            assign chi_out_c_3[i] = chi_out_c[i][3];

            assign chi_out_a_4[i] = chi_out_a[i][4];
            assign chi_out_b_4[i] = chi_out_b[i][4];
            assign chi_out_c_4[i] = chi_out_c[i][4];
        end
    endgenerate

    // Guard implementation
    ts_keccak_guards #(
        .P_LANE_WIDTH       (P_LANE_WIDTH)
    ) ts_keccak_guards_inst (
        // Clock and synchronized reset
        .clk                (clk),

        // Control signals
        .guards_pload       (guards_pload),
        .guards_ce          (guards_ce),

        // Datapath connection
        .pi_out_b_3         (pi_out_b_3),
        .pi_out_b_4         (pi_out_b_4),
        .pi_out_c_3         (pi_out_c_3),
        .pi_out_c_4         (pi_out_c_4),

        // Chi outputs - Planes 3 and 4
        .chi_out_a_3        (chi_out_a_3),
        .chi_out_b_3        (chi_out_b_3),
        .chi_out_c_3        (chi_out_c_3),
        .chi_out_a_4        (chi_out_a_4),
        .chi_out_b_4        (chi_out_b_4),
        .chi_out_c_4        (chi_out_c_4),

        // Guard outputs - Planes 3 and 4
        .after_guards_a_3   (after_guards_a_3),
        .after_guards_b_3   (after_guards_b_3),
        .after_guards_c_3   (after_guards_c_3),
        .after_guards_a_4   (after_guards_a_4),
        .after_guards_b_4   (after_guards_b_4),
        .after_guards_c_4   (after_guards_c_4),

        // Data input (for loading the guard)
        .guards_in          (guards_in)
    );

    // Guard outputs - Connect planes 3 and 4 to whole state,  planes 1 and 2 from Chi output
    generate
        for (y = 0; y < 5; y++) begin
            for (x = 0; x < 5; x++) begin
                if (x < 3) begin
                    assign after_guards_a[y][x] = chi_out_a[y][x];
                    assign after_guards_b[y][x] = chi_out_b[y][x];
                    assign after_guards_c[y][x] = chi_out_c[y][x];
                end else if (x == 3) begin
                    assign after_guards_a[y][3] = after_guards_a_3[y];
                    assign after_guards_b[y][3] = after_guards_b_3[y];
                    assign after_guards_c[y][3] = after_guards_c_3[y];
                end else if (x == 4) begin
                    assign after_guards_a[y][4] = after_guards_a_4[y];
                    assign after_guards_b[y][4] = after_guards_b_4[y];
                    assign after_guards_c[y][4] = after_guards_c_4[y];
                end
            end
        end
    endgenerate

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Round constant
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_round_const #(
        .P_LANE_WIDTH       (P_LANE_WIDTH),
        .P_NUM_ROUNDS       (P_NUM_ROUNDS)
    ) ts_keccak_round_const_inst (
        .lane_in            (after_guards_a[0][0]),
        .round_nr           ({3'b000, round_nr}),

        .lane_out           (lane_with_round_const)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Iota -> Mostly rewiring, don't place in a sub-block to avoid feedthrough LINTs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (y = 0; y < 5; y++) begin
            for (x = 0; x < 5; x++) begin
                if (x == 0 && y == 0) begin
                    assign iota_out_a[y][x] = lane_with_round_const;
                end else begin
                    assign iota_out_a[y][x] = after_guards_a[y][x];
                end
            end
        end
    endgenerate

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output of Round A, B, C
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign round_a_cube = iota_out_a;
    assign round_b_cube = after_guards_b;
    assign round_c_cube = after_guards_c;

endmodule