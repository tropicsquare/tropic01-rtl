/**************************************************************************************************
** Metal option vector - Converts generic to signal value
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module mopt_vect #(
        parameter int                G_WIDTH  = 8,
        parameter logic[G_WIDTH-1:0] G_VALUE  = 8'h00
    )(
        output logic[G_WIDTH-1:0] mopt_val
    );

    genvar i;
    for (i=0; i < G_WIDTH; i++) begin : mopt_gen
        mopt #(
            .G_VALUE(G_VALUE[i])
        ) mopt_inst (
            .mopt_val(mopt_val[i])
        );
    end

endmodule