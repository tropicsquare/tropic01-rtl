/**************************************************************************************************
* SPECT - ALU OP Register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module spect_alu_op_reg
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input  logic         clk_sys,
    input  logic         rst,

    input  alu_op_t      i_alu_op,
    input  logic         i_alu_op_we,

    output alu_op_t      o_alu_op
);

    alu_op_t r_alu_op;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // ALU OP Register
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            r_alu_op <= alu_op_xxx;
        end else begin
            if (i_alu_op_we) begin
                r_alu_op <= i_alu_op;
            end
        end
    end

    assign o_alu_op = r_alu_op;

endmodule