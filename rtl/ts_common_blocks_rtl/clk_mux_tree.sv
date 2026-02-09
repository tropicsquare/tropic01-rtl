/**************************************************************************************************
** Clock multiplexor tree - Balanced delay
**
** 'sel' binary encodes index of clock selected!
**
** !!! WARNING: NOT GLITCH FREE !!!
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module clk_mux_tree #(
        // Must be powr of two!
        parameter int                               G_NUM_CLOCKS    = 8,
        parameter                                   G_FPGA_TYPE     = "LOGIC"
    )(
        input  logic [G_NUM_CLOCKS-1:0]             clk_in,
        input  logic [$clog2(G_NUM_CLOCKS)-1:0]     sel,

        output logic                                clk_out
    );

    // Not all signals from this array are used!
    logic [$clog2(G_NUM_CLOCKS):0][G_NUM_CLOCKS-1:0] clock_muxed;

    // Stage 0 - Input clocks
    assign clock_muxed[0] = clk_in;

    // I - stage, J - Gate within stage
    genvar i,j;
    generate
        for (i=0; i<$clog2(G_NUM_CLOCKS); i++) begin
            for (j=0; j<G_NUM_CLOCKS/(2**(i+1)); j++) begin

                clk_mux #(
                    .G_FPGA_TYPE    (G_FPGA_TYPE)
                ) clk_mux_gpo_2_trng_sel_2_inst (
                    .a              (clock_muxed[i][2 * j]),
                    .b              (clock_muxed[i][(2 * j) + 1]),
                    .sel            (sel[i]),

                    // Connect to next stage
                    .y              (clock_muxed[i+1][j])
               );

            end
        end
    endgenerate

    assign clk_out = clock_muxed[$clog2(G_NUM_CLOCKS)][0];

endmodule

