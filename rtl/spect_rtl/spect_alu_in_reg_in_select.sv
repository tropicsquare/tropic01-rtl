/**************************************************************************************************
* SPECT - DTPH - ALU - DATA SELECTION - selection of input values of input register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Selects input values of ALU input register (spect_alu_in_reg) from:
*   external (dtph)
*   multiplication unit (spect_alu_multiplication)
*   result of multiplication unit (spect_alu_multiplication)
*   result of modular unit (spect_alu_mod)
*   external with mask of b (random value) for scalar blinding
*
* Protocol for operation:
* Unit is purely combinational, output is available in the same cycle.
*
**************************************************************************************************/

module spect_alu_in_reg_in_select
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic [255:0]         i_from_external_a,
    input   logic [255:0]         i_from_external_b,
    input   logic [255:0]         i_from_mod,
    input   logic [511:0]         i_from_mult_res,

    input   alu_in_reg_in_sel_t   i_select,

    output  logic [255:0]         o_in_reg_in_a,
    output  logic [255:0]         o_in_reg_in_b
);

    always_comb begin : select_proc
        case (i_select)
            sel_in_mult : begin
                o_in_reg_in_a = {1'b0, i_from_mult_res[509 : 255]};
                o_in_reg_in_b = i_from_external_b;
            end

            sel_in_mod_res : begin
                o_in_reg_in_a = i_from_external_a;
                o_in_reg_in_b = i_from_mod;
            end

            sel_in_mult_res : begin
                o_in_reg_in_a = i_from_mult_res[511 : 256];
                o_in_reg_in_b = i_from_mult_res[255 : 0];
            end

            default : begin
                o_in_reg_in_a = i_from_external_a;
                o_in_reg_in_b = i_from_external_b;
            end
        endcase
    end

endmodule