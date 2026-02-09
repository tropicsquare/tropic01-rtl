/**************************************************************************************************
** Multiplexor gate - 2 inputs
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module gate_mux_2 (
        input  logic    a,
        input  logic    b,
        input  logic    sel,

        output logic    y
    );

    assign y = sel ? b : a ;

endmodule