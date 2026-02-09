/**************************************************************************************************
* Tropic Square Keccak - Theta rho pi
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_theta_rho_pi import ts_keccak_pkg::*; #(
        // With of line in Keccak permutation state
        parameter int P_LANE_WIDTH          = 64
    )(
        // No clock -> Combinatorial block only

        // Current Keccak state
        input  logic [P_LANE_WIDTH-1:0]     state_in[5][5],

        // Output of "Pi" part of Keccak "f" function
        output logic [P_LANE_WIDTH-1:0]     pi_out[5][5]
    );

    logic [P_LANE_WIDTH-1:0] sum_sheet[5];
    logic [P_LANE_WIDTH-1:0] theta_out[5][5];
    logic [P_LANE_WIDTH-1:0] rho_out[5][5];

    genvar y,x,i;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Compute sum of columns
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (x = 0; x < 5; x++) begin
            assign sum_sheet[x] = state_in[0][x] ^
                                  state_in[1][x] ^
                                  state_in[2][x] ^
                                  state_in[3][x] ^
                                  state_in[4][x];
        end
    endgenerate

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Compute theta
    ///////////////////////////////////////////////////////////////////////////////////////////////
    //VCS coverage off
    // pragma coverage off
    generate
        for (y = 0; y <= 4; y++) begin
            for (x = 0; x <= 4; x++) begin
                for (i = 0; i < P_LANE_WIDTH; i++) begin
                    assign theta_out[y][x][i] = state_in[y][x][i] ^
                                                sum_sheet[modulo(x - 1, 5)][i] ^
                                                sum_sheet[modulo(x + 1, 5)][modulo(i - 1, P_LANE_WIDTH)];
                end
            end
        end
    endgenerate
    //VCS coverage on
    // pragma coverage on
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Compute rho
    ///////////////////////////////////////////////////////////////////////////////////////////////
    for (i = 0; i < P_LANE_WIDTH; i++) begin

        assign rho_out[0][0][i] = theta_out[0][0][i];
        //VCS coverage off
        // pragma coverage off
        assign rho_out[0][1][i] = theta_out[0][1][modulo(i - 1,  P_LANE_WIDTH)];
        assign rho_out[0][2][i] = theta_out[0][2][modulo(i - 62, P_LANE_WIDTH)];
        assign rho_out[0][3][i] = theta_out[0][3][modulo(i - 28, P_LANE_WIDTH)];
        assign rho_out[0][4][i] = theta_out[0][4][modulo(i - 27, P_LANE_WIDTH)];

        assign rho_out[1][0][i] = theta_out[1][0][modulo(i - 36, P_LANE_WIDTH)];
        assign rho_out[1][1][i] = theta_out[1][1][modulo(i - 44, P_LANE_WIDTH)];
        assign rho_out[1][2][i] = theta_out[1][2][modulo(i - 6 , P_LANE_WIDTH)];
        assign rho_out[1][3][i] = theta_out[1][3][modulo(i - 55, P_LANE_WIDTH)];
        assign rho_out[1][4][i] = theta_out[1][4][modulo(i - 20, P_LANE_WIDTH)];

        assign rho_out[2][0][i] = theta_out[2][0][modulo(i - 3 , P_LANE_WIDTH)];
        assign rho_out[2][1][i] = theta_out[2][1][modulo(i - 10, P_LANE_WIDTH)];
        assign rho_out[2][2][i] = theta_out[2][2][modulo(i - 43, P_LANE_WIDTH)];
        assign rho_out[2][3][i] = theta_out[2][3][modulo(i - 25, P_LANE_WIDTH)];
        assign rho_out[2][4][i] = theta_out[2][4][modulo(i - 39, P_LANE_WIDTH)];

        assign rho_out[3][0][i] = theta_out[3][0][modulo(i - 41, P_LANE_WIDTH)];
        assign rho_out[3][1][i] = theta_out[3][1][modulo(i - 45, P_LANE_WIDTH)];
        assign rho_out[3][2][i] = theta_out[3][2][modulo(i - 15, P_LANE_WIDTH)];
        assign rho_out[3][3][i] = theta_out[3][3][modulo(i - 21, P_LANE_WIDTH)];
        assign rho_out[3][4][i] = theta_out[3][4][modulo(i - 8 , P_LANE_WIDTH)];

        assign rho_out[4][0][i] = theta_out[4][0][modulo(i - 18, P_LANE_WIDTH)];
        assign rho_out[4][1][i] = theta_out[4][1][modulo(i - 2 , P_LANE_WIDTH)];
        assign rho_out[4][2][i] = theta_out[4][2][modulo(i - 61, P_LANE_WIDTH)];
        assign rho_out[4][3][i] = theta_out[4][3][modulo(i - 56, P_LANE_WIDTH)];
        assign rho_out[4][4][i] = theta_out[4][4][modulo(i - 14, P_LANE_WIDTH)];
        //VCS coverage on
        // pragma coverage on
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Compute pi
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
    for (y = 0; y < 5; y++) begin
        for (x = 0; x < 5; x++) begin
            assign pi_out[(2 * x + 3 * y) % 5][0 * x + 1 * y] = rho_out[y][x];
        end
    end
    endgenerate

endmodule