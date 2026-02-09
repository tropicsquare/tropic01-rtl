/**************************************************************************************************
** Unsigned adder with carry bit
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module adder_unsigned_carry #(
        parameter int G_WIDTH = 32
    )(
        // Input operands
        input  logic [G_WIDTH-1:0]       a,
        input  logic [G_WIDTH-1:0]       b,

        // Output
        output logic [G_WIDTH-1:0]       z,

        // Carry
        output logic                     c
    );

    logic [G_WIDTH:0]   a_padded;
    logic [G_WIDTH:0]   b_padded;
    logic [G_WIDTH:0]   z_padded;

    assign a_padded = {1'b0, a};
    assign b_padded = {1'b0, b};

    assign z_padded = $unsigned(a_padded) + $unsigned(a_padded);
    assign z = z_padded[G_WIDTH-1:0];
    assign c = z_padded[G_WIDTH];

// synthesis translate_off
`ifndef TS_CMN_BLOCKS_SYNTHESIS
 
    generate
        if (G_WIDTH < 16) begin : asrt_lt_16_gen
            $error("Don't use adder_* blocks for less than 16 bit adders!");
        end
    endgenerate

 
`endif
// synthesis translate_on

endmodule