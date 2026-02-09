/**************************************************************************************************
** Clock invertor
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module clk_inv (
        input  logic a,

        output logic y
    );

    // Note: This mux is not intended to be synthesized on ASIC. Instead,
    //       technology specific clock mux cell shall be placed!!

    assign y = !a;

endmodule