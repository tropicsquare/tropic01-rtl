/**************************************************************************************************
* Tropic Square Keccak - Chi with 3 shares
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_chi_shared #(
        // With of line in Keccak permutation state
        parameter int P_LANE_WIDTH          = 64
    )(
        // No clock -> Combinatorial block only

        // State inputs
        input  logic [P_LANE_WIDTH-1:0]     state_1[5][5],
        input  logic [P_LANE_WIDTH-1:0]     state_2[5][5],

        // Output of "Pi" part of Keccak "f" function
        output logic [P_LANE_WIDTH-1:0]     state_out[5][5]
    );

    genvar y,x,i;
    generate
        for (y = 0; y < 5; y++) begin
            for (x = 0; x < 5; x++) begin
                assign state_out[y][x] =
                            state_1[y][x] ^
                            state_1[y][(x + 2) % 5] ^
                            (state_1[y][(x + 2) % 5] & state_1[y][(x + 1) % 5]) ^
                            (state_1[y][(x + 2) % 5] & state_2[y][(x + 1) % 5]) ^
                            (state_2[y][(x + 2) % 5] & state_1[y][(x + 1) % 5]);
            end
        end
    endgenerate

endmodule