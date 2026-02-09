/**************************************************************************************************
** Signed adder
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module adder_signed #(
        parameter int G_WIDTH = 32
    )(
        // Input operands
        input  logic [G_WIDTH-1:0]       a,
        input  logic [G_WIDTH-1:0]       b,

        // Output
        output logic [G_WIDTH-1:0]       z
    );

    assign z = $signed(a) + $signed(b);

// synthesis translate_off
`ifndef TS_CMN_BLOCKS_SYNTHESIS

    // Don't use this block on small additions, no need to put into separate module!
    generate
        if (G_WIDTH < 16) begin : asrt_lt_16_gen
            $error("Don't use adder_* blocks for less than 16 bit adders!");
        end
    endgenerate

`endif
// synthesis translate_on

endmodule