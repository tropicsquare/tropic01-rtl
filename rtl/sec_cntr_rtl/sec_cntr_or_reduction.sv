/**************************************************************************************************
* Security Center - Rubbish generator
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_or_reduction #(
        parameter int G_WIDTH
    )(
        (* dont_touch *) input  logic [G_WIDTH-1:0]                      a,
        (* dont_touch *) output logic                                    z
    );

   assign z = |a;

endmodule