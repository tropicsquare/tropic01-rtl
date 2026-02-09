/**************************************************************************************************
* SPECT - DTPH - ALU - DATA SELECTION - selection of A input of multiplication unit
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Selects A input of multiplication unit (spect_alu_multiplication) from:
*   alu_in_reg.a
*   alu_in_reg.m
*
* Protocol for operation:
* Unit is purely combinational, output is available in the same cycle.
*
**************************************************************************************************/

module spect_alu_mult_a_select
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic [255:0]         i_a,
    input   logic [255:0]         i_m,

    input   alu_mult_a_sel_t      i_select,

    output  logic [255:0]         o_a
);

    assign o_a = (i_select == sel_m) ? i_m : i_a;

endmodule