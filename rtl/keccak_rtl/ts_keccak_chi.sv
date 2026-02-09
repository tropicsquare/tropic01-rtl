/**************************************************************************************************
* Tropic Square Keccak - Chi plain
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_chi #(
        // With of line in Keccak permutation state
        parameter int P_LANE_WIDTH          = 64
    )(
        // No clock -> Combinatorial block only

        // Output of "Pi" part of Keccak "f" function
        input  logic [P_LANE_WIDTH-1:0]     pi_out[5][5],

        // Output of "Chi" part of Keccak "f" function
        output logic [P_LANE_WIDTH-1:0]     chi_out[5][5]
    );

    genvar y,x,z;
    generate
        for (y = 0; y < 5; y++) begin
            for (x = 0; x < 5; x++) begin
                for (z = 0; z < P_LANE_WIDTH; z++) begin
                    assign chi_out[y][x][z] = pi_out[y][x][z] ^
                                              ( (pi_out[y][(x + 1) % 5][z] ^ 1'b1) &
                                                (pi_out[y][(x + 2) % 5][z]));

                end
            end
        end
    endgenerate

endmodule