/**************************************************************************************************
* TSMBIST - Clock Controller
*
*   -   Enables clock for channels selected for the test.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_clock_ctrl #(
        parameter   int                             G_NUM_CHANNELS
    )(
        input       logic                           clk_sys,
        input       logic [G_NUM_CHANNELS-1 : 0]    i_channel_sel,
        input       logic                           i_en,
        output      logic [G_NUM_CHANNELS-1 : 0]    o_clk
    );

    logic [G_NUM_CHANNELS-1 : 0] en;

    genvar chnl;
    generate
        for ( chnl = 0; chnl < G_NUM_CHANNELS; chnl++ ) begin : generate_clk_gate_latch_and
            assign en[chnl] = i_channel_sel[chnl] & i_en;
            clk_gate_latch_and #(
                .G_FPGA_TYPE("BYPASS")
            ) clk_gate_latch_and_inst (
                .clk_in     (clk_sys),
                .clk_en     (en[chnl]),
                .clk_out    (o_clk[chnl])
            );
        end
    endgenerate

endmodule