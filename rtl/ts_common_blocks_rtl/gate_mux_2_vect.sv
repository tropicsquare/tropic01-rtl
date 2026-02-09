/**************************************************************************************************
** Multiplexor gate vector - 2 inputs
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module gate_mux_2_vect #(
        parameter int G_WIDTH = 4
    )(
        input  logic [G_WIDTH-1 : 0]    a,
        input  logic [G_WIDTH-1 : 0]    b,
        input  logic                    sel,

        output logic [G_WIDTH-1 : 0]    y
    );

    genvar i;
    generate
        for (i=0; i<G_WIDTH; i++) begin : g_vect
            gate_mux_2 gate_mux_2_inst (
                .a    (a[i]),
                .b    (b[i]),
                .sel  (sel),

                .y    (y[i])
            );
        end
    endgenerate;

endmodule