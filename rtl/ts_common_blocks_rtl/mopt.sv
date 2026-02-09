/**************************************************************************************************
** Metal option - Converts generic to signal value
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module mopt #(
        parameter logic G_VALUE = 1'b0
    )(
        output logic mopt_val
    );

    assign mopt_val = G_VALUE;

endmodule