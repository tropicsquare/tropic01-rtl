/**************************************************************************************************
* Tree from 2 input multiplexor (not delay balanced!)
*
* 'sel' binary encodes index of clock selected!
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module gate_mux_2_tree #(
        // Must be powr of two!
        parameter int                           G_WIDTH = 8
    )(
        input  logic [G_WIDTH-1:0]              a,
        input  logic [$clog2(G_WIDTH)-1:0]      sel,

        output logic                            y
    );

    // Not all signals from this array are used!
    logic [$clog2(G_WIDTH):0][G_WIDTH-1:0] a_muxed;

    // Stage 0 - Input clocks
    assign a_muxed[0] = a;

    // I - stage, J - Gate within stage
    genvar i,j;
    generate
        for (i=0; i<$clog2(G_WIDTH); i++) begin
            for (j=0; j<G_WIDTH/(2**(i+1)); j++) begin

               gate_mux_2 gate_mux_2_inst (
                .a      (a_muxed[i][2 * j]),
                .b      (a_muxed[i][(2 * j) + 1]),
                .sel    (sel[i]),

                // Connect to next stage
                .y      (a_muxed[i+1][j])
               );

            end
        end
    endgenerate

    assign y = a_muxed[$clog2(G_WIDTH)][0];

// synthesis translate_off
`ifndef TS_CMN_BLOCKS_SYNTHESIS

    initial
    begin
        static int res = 0;

        for (int i = 0; res < G_WIDTH; i++) begin
          res = 2**i;
        end

        if (res != G_WIDTH) begin
          $fatal({"gate_mux_2_tree: G_WIDTH must be power of 2. \n ",
                    "But G_WIDTH = %d"}, G_WIDTH);
        end

    end

`endif
// synthesis translate_on

endmodule

