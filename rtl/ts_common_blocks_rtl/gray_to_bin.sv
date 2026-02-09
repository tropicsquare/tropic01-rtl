/**************************************************************************************************
** Gray to Binary encoder
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module gray_to_bin #(
        parameter int G_WIDTH = 8
    )(
        input  logic [G_WIDTH - 1 : 0] data_in,
        output logic [G_WIDTH - 1 : 0] data_out
    );

    genvar i;
    generate
        for (i = 0; i < G_WIDTH - 1; i++) begin : gray_xor_gen
            assign data_out[i] = data_in[i] ^ data_out[i + 1];
        end
    endgenerate

    assign data_out[G_WIDTH - 1] = data_in[G_WIDTH - 1];

endmodule