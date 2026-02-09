/**************************************************************************************************
* SPECT - ALU - Clock Controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module spect_alu_clk_ctrl
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic                   clk_sys,
    input   logic                   scan_mode,

    input   alu_fsm_state_t         i_fsm_state,
    input   alu_in_reg_ctrl_ret_t   i_in_reg_ctrl,

    output  logic                   o_mod_clk,
    output  logic                   o_mult_clk,
    output  logic                   o_hash_clk,
    output  logic                   o_tmac_clk,
    output  logic                   o_in_reg_clk
);

    logic   mod_clk_en;
    logic   mult_clk_en;
    logic   hash_clk_en;
    logic   tmac_clk_en;
    logic   in_reg_clk_en;

    // CLOCK ENABLING
    always_comb begin : mod_clk_en_proc
        case (i_fsm_state)
            st_alu_mod_add_op_start,
            st_alu_mod_add_op_run,
            st_alu_mod_sub_op_start,
            st_alu_mod_sub_op_run,
            st_alu_mod_reduc_op_start,
            st_alu_mod_reduc_op_run,
            st_alu_mult_25519_final_reduce_start,
            st_alu_mult_25519_final_reduce_run,
            st_alu_reduce_p256_d1p0,
            st_alu_reduce_p256_pd2,
            st_alu_reduce_p256_p0_0,
            st_alu_reduce_p256_p_d3,
            st_alu_reduce_p256_p_d4,
            st_alu_reduce_p256_store_minuses,
            st_alu_reduce_p256_tp0,
            st_alu_reduce_p256_ps1_0,
            st_alu_reduce_p256_p0_1,
            st_alu_reduce_p256_ps1_1,
            st_alu_reduce_p256_p0_2,
            st_alu_reduce_p256_ps2,
            st_alu_reduce_p256_ps3,
            st_alu_reduce_p256_p0_3,
            st_alu_reduce_p256_ps4,
            st_alu_reduce_p256_p0_4,
            st_alu_reduce_p256_mb,
            st_alu_scbld_add_scalar_1_start,
            st_alu_scbld_add_scalar_1_run,
            st_alu_scbld_add_scalar_2_start,
            st_alu_scbld_add_scalar_2_run,
            st_alu_scbld_store_final : begin
                mod_clk_en = 1'b1;
            end
            default : begin
                mod_clk_en = 1'b0;
            end
        endcase
    end

    always_comb begin : mult_clk_en_proc
        case (i_fsm_state)
            st_alu_mult_axb_start,
            st_alu_mult_axb_run,
            st_alu_store_axb_for_reduce,
            st_alu_mult_mxb_start,
            st_alu_mult_mxb_run,
            st_alu_mult_25519_start,
            st_alu_mult_25519_run,
            st_alu_noise_gen : begin
                mult_clk_en = 1'b1;
            end
            default : begin
                mult_clk_en = 1'b0;
            end
        endcase
    end

    always_comb begin : hash_clk_en_proc
        case (i_fsm_state)
            st_alu_hash_init_start,
            st_alu_hash_init_run,
            st_alu_hash_start,
            st_alu_hash_run : begin
                hash_clk_en = 1'b1;
            end
            default : begin
                hash_clk_en = 1'b0;
            end
        endcase
    end

    always_comb begin : tmac_clk_en_proc
        case (i_fsm_state)
            st_alu_tmac_start,
            st_alu_tmac_run : begin
                tmac_clk_en = 1'b1;
            end
            default : begin
                tmac_clk_en = 1'b0;
            end
        endcase
    end

    assign in_reg_clk_en = i_in_reg_ctrl.we.a
                         | i_in_reg_ctrl.we.b
                         | i_in_reg_ctrl.we.m
                         | i_in_reg_ctrl.we.h
                         | i_in_reg_ctrl.b_shift_r16
                         | i_in_reg_ctrl.ab_shift_l1;

    // CLOCK GATEING
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE ("BYPASS")
    ) mod_clk_gate_inst (
        .clk_en  (mod_clk_en),
        .clk_in  (clk_sys),
        .tst_en  (scan_mode),
        .clk_out (o_mod_clk)
    );

    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE ("BYPASS")
    ) mult_clk_gate_inst (
        .clk_en  (mult_clk_en),
        .clk_in  (clk_sys),
        .tst_en  (scan_mode),
        .clk_out (o_mult_clk)
    );

    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE ("BYPASS")
    ) hash_clk_gate_inst (
        .clk_en  (hash_clk_en),
        .clk_in  (clk_sys),
        .tst_en  (scan_mode),
        .clk_out (o_hash_clk)
    );

    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE ("BYPASS")
    ) tmac_clk_gate_inst (
        .clk_en  (tmac_clk_en),
        .clk_in  (clk_sys),
        .tst_en  (scan_mode),
        .clk_out (o_tmac_clk)
    );

    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE ("BYPASS")
    ) in_reg_clk_gate_inst (
        .clk_en  (in_reg_clk_en),
        .clk_in  (clk_sys),
        .tst_en  (scan_mode),
        .clk_out (o_in_reg_clk)
    );

endmodule