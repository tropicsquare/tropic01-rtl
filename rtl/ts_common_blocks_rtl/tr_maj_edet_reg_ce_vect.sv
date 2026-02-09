/**************************************************************************************************
** Tripple majority register vector with error detection
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tr_maj_edet_reg_ce_vect #(
        parameter       G_RESET_VALUE = 8'h00,
        parameter int   G_WIDTH       = 8
    )(
        input  logic clk,
        input  logic rst,
        input  logic clk_en,

        input  logic[G_WIDTH - 1 : 0] data_in,
        output logic[G_WIDTH - 1 : 0] data_out,
        output logic                  err_out
    );

    logic [G_WIDTH - 1 : 0] err_i;

    /**********************************************************************************************
    ** G_WIDTH instances of tr_maj_reg
    **********************************************************************************************/
    genvar i;
    generate
        for (i = 0; i < G_WIDTH; i++) begin : vect_gen
            tr_maj_edet_reg_ce #(
                .G_RESET_VALUE(G_RESET_VALUE[i])
            ) tr_maj_edet_reg_ce_inst (
                .clk(clk),
                .rst(rst),
                .clk_en(clk_en),

                .data_in(data_in[i]),
                .data_out(data_out[i]),
                .err_out(err_i[i])
            );
        end
    endgenerate

    assign err_out = |err_i;

endmodule