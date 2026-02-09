/**************************************************************************************************
* SPECT - Soft reset
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module spect_soft_reset #(
    parameter logic G_RST_VALUE = 1'b1
)(
    input  logic rst,
    input  logic clk,
    input  logic tst_en,
    input  logic d,
    output logic q
);

    logic delay_q;
    logic rst_d;

    // rst_reg module declaration must exist separately
    // with the same ports and parameter as below.

    always_ff @(posedge clk or posedge rst) begin
        if (rst)
            delay_q <= 1'b0;
        else
            delay_q <= d;
    end

    assign rst_d = delay_q | d;

    rst_reg #(
        .G_RST_VALUE(G_RST_VALUE)
    ) rst_reg_stage_1_inst (
        .clk(clk),
        .rst(rst),
        .tst_en(tst_en),
        .d(rst_d),
        .q(q)
    );

endmodule
