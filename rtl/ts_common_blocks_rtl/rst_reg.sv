/**************************************************************************************************
** Register which can drive async reset/set of another flip-flop.
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module rst_reg #(
        parameter logic G_RST_VALUE = 1'b1
    )(
        input  logic     rst,
        input  logic     clk,

        input  logic     tst_en,

        input  logic     d,
        output logic     q
    );

    logic reg_q;
    logic scan_rst;

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            reg_q <= G_RST_VALUE;
        end else begin
            reg_q <= d;
        end
    end

    generate
        if (G_RST_VALUE) begin : gen_pos_polarity
            assign scan_rst = rst;
        end else begin : gen_neg_polarity
            assign scan_rst = !rst;
        end
    endgenerate;

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_inst (
        .a      (reg_q),
        .b      (scan_rst),

        .sel    (tst_en),

        .y      (q)
    );

endmodule
