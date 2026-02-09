/**************************************************************************************************
* SPECT - DTPH - ALU - DATA SELECTION - selection of input of modular unit (spect_alu_mod)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Selects input (a, b) of modular unit (spect_alu_mod) from:
*   (        alu_in_reg.a,         alu_in_reg.b)
*   (                   0,         alu_in_reg.b)
*   (alu_redp256_composer,                    0)
*   (        alu_in_reg.a, alu_redp256_composer)
*
* Input m of spect_alu_mod is always the same and is passed right from alu_in_reg on alu.
*
* Protocol for operation:
* Unit is purely combinational, output is available in the same cycle.
*
**************************************************************************************************/

module spect_alu_mod_in_select
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic [255:0]         i_from_in_reg_a,
    input   logic [255:0]         i_from_in_reg_b,
    input   logic [255:0]         i_from_red256,

    input   alu_mod_in_sel_t      i_select,

    output  logic [255:0]         o_mod_in_a,
    output  logic [255:0]         o_mod_in_b
);

    always_comb begin : select_proc
        case (i_select)
            sel_a_b : begin
                o_mod_in_a = i_from_in_reg_a;
                o_mod_in_b = i_from_in_reg_b;
            end

            sel_0_b : begin
                o_mod_in_a = 256'h0;
                o_mod_in_b = i_from_in_reg_b;
            end

            sel_red256_0 : begin
                o_mod_in_a = i_from_red256;
                o_mod_in_b = 256'h0;
            end

            sel_a_red256 : begin
                o_mod_in_a = i_from_in_reg_a;
                o_mod_in_b = i_from_red256;
            end

            default : begin
                o_mod_in_a = i_from_in_reg_a;
                o_mod_in_b = i_from_in_reg_b;
            end
        endcase
    end

endmodule