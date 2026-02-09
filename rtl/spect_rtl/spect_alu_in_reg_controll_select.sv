/**************************************************************************************************
* SPECT - DTPH - ALU - DATA SELECTION - selection of control signals of alu input register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Selects control signals for ALU input register (spect_alu_in_reg) from:
* external (dpth or spect controller)
* multiplication unit (spect_alu_multiplication)
* modular unit (spect_alu_mod)
* ALU controller (spect_alu_fsm)
*
* Protocol for operation:
* Unit is purely combinational, output is available in the same cycle.
*
**************************************************************************************************/

module spect_alu_in_reg_controll_select
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   alu_in_reg_we_ret_t   i_from_external,

    // control from alu controller
    input   logic                 i_from_fsm_a_we,
    input   logic                 i_from_fsm_b_we,
    input   logic                 i_from_fsm_ab_sft,

    // control from alu_mult
    input   logic                 i_from_mult_b_sft,
    input   logic                 i_from_mult_a_we,

    // control from alu_mod
    input   logic                 i_from_mod_ab_sft,

    input   alu_in_reg_ctrl_sel_t i_select,

    output  alu_in_reg_ctrl_ret_t o_in_reg_ctrl
);

    always_comb begin : select_proc
        o_in_reg_ctrl = C_CLEAR_ALU_IN_REG_CTRL; // Initialize with default values

        case (i_select)
            sel_ctrl_external : begin
                o_in_reg_ctrl.we = i_from_external;
            end

            sel_ctrl_mult : begin
                o_in_reg_ctrl.b_shift_r16 = i_from_mult_b_sft;
                o_in_reg_ctrl.we.a = i_from_mult_a_we;
            end

            sel_ctrl_mod : begin
                o_in_reg_ctrl.ab_shift_l1 = i_from_mod_ab_sft;
            end

            default : begin
                o_in_reg_ctrl.we.a = i_from_fsm_a_we;
                o_in_reg_ctrl.we.b = i_from_fsm_b_we;
                o_in_reg_ctrl.ab_shift_l1 = i_from_fsm_ab_sft;
            end
        endcase
    end

endmodule