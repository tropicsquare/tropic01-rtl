/**************************************************************************************************
* TSMBIST - Data Wider
*
*   -   Widens byte of data to G_WIDTH, so every byte of the widend data = the input byte.
*
*   -   If G_WIDTH is not multiple of 8, the last bits are LSBs of the input byte.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

`include "mbist_macros.svh"

module mbist_data_wider #(
        parameter   int                                 G_WIDTH
    )(
        input       logic [7:0]                         i_data_byte,
        output      logic [G_WIDTH-1 : 0]               o_data_wide
    );

    localparam last_l_idx = `low_multiple8(G_WIDTH);

    genvar idx;
    generate
        for ( idx = 0; idx*8 < last_l_idx; idx++ ) begin
            assign o_data_wide[(idx*8) +: 8] = i_data_byte;
        end
    endgenerate

    assign o_data_wide[G_WIDTH-1:last_l_idx] = i_data_byte[G_WIDTH-last_l_idx-1:0];

endmodule