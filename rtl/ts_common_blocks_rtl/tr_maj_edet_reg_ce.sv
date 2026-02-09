/**************************************************************************************************
** Tripple majority register with clock enable and error detection
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tr_maj_edet_reg_ce #(
        parameter logic G_RESET_VALUE = 1'b0
    )(
        input  logic clk,
        input  logic rst,
        input  logic clk_en,

        input  logic data_in,
        output logic data_out,
        output logic err_out
    );

    logic [2 : 0] reg_q;
    logic [2 : 0] reg_q_inv;

    /**********************************************************************************************
    ** Tripple register
    **********************************************************************************************/
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            reg_q <= {G_RESET_VALUE, !G_RESET_VALUE, G_RESET_VALUE};
        end else if (clk_en == 1'b1) begin
            reg_q[0] <= data_in;
            reg_q[1] <= !data_in;
            reg_q[2] <= data_in;
        end
    end

    /**********************************************************************************************
    ** Invert middle bit
    **********************************************************************************************/
    assign reg_q_inv[0] = reg_q[0];
    assign reg_q_inv[1] = !reg_q[1];
    assign reg_q_inv[2] = reg_q[2];

    /**********************************************************************************************
    ** Majority selection out of 3
    **********************************************************************************************/    
    tr_maj_sel tr_maj_sel_inst (
        .data_in(reg_q_inv),
        .data_out(data_out)
    );

    /**********************************************************************************************
    ** Error detection
    **********************************************************************************************/
    always_comb
    begin
        if (reg_q_inv == 3'b000 || reg_q_inv == 3'b111) begin
            err_out = 1'b0;
        end else begin
            err_out = 1'b1;
        end
    end

endmodule