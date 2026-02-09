/**************************************************************************************************
* SPECT - DTPH - Arithmetic Unit
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Consists of 14 components:
* Calculation components
*   * 32 bit ALU "spect_alu_bit_32"
*     Basic 32 bit arithmetic and logic operations.
*   * shift unit "spect_alu_shift"
*     256 bit shift.
*   * Multiplication unit "spect_alu_multiplication"
*     256 bit multiplication + following fast p25519 reduction.
*   * Modular unit "spect_alu_mod"
*     256 bit modular addition and subtraction. Reduction by general modulus of up to 512 bit
*     value. Other minor operations supporting necessary algorithms.
*   * Hash unit "spect_hash_unit"
*     SHA512 hash algorithm as given by FIPS PUB 180-4.
*     Selection components
*     Takes care of data flow within the ALU.
*     See files in TS_REPO_ROOT/rtl/cpu_datapath/alu/data_selection
*
* Other
*   * Input Register "spect_alu_in_reg"
*     Common input register for all units within the ALU.
*   * Controller "spect_alu_fsm"
*     Controller implemented as FSM. Controls the ALU and implements additional algorithms
*     with use of previously described components, e. g., fast p256 reduction.
*
* Inputs:
*   * Gets 256 bit input from external system on "i_alu_in" port.
*   * Gets operation to perform on "i_alu_op" port.
*   * Gets control signals for "spect_alu_in_reg" on "i_alu_in_reg_ctrl" port.
*   * When "i_alu_ld_for_scbld" = '1', input of "spect_alu_in_reg.b" is masked with
*     "C_SCBLD_RNG_MASK" when loaded from external system.
*
* Outputs:
*   * 512 bit result on "o_alu_res" port.
*   * Control signals for "spect_intermediate_reg" on "o_alu_intr_reg_ctrl" port.
*   * Flags values and control signal for flag register on "o_alu_flags" and "o_alu_flags_we" ports.
*
* Operations:
*   All operations described in spect_alu_pkg.vhd - alu_op_t.
*
* Algorithms:
* For used algorithms see headers in ALU subunits:
*   spect_alu_mod.vhd:
*       * addition mod M
*       * subtraction mod M
*       * reduction mod M
*   spect_alu_multiplication.vhd:
*       * non-modular 256x256 bit multiplication
*       * multiplication in GF(p25519)
*   spect_alu_fsm.vhd:
*       * multiplication in GF(p256)
*       * scalar blinding
*
* Protocol for operation:
*   1. External system (spect controller) writes operation code (alu_op_t) of operation
*      to perform to "spect_alu_op_reg".
*   2. External system loads values into "spect_alu_in_reg". "spect_alu_fsm" is in "st_idle"
*      state and external system has full write access into input register.
*   3. External system gives ALU full write access into "spect_intermediate_reg"
*      and sets "i_alu_start" = '1'.
*   4. As reaction to active "i_alu_start" signal, "spect_alu_fsm" starts operating. Now external
*      system cannot write into "spect_alu_in_reg". The operation is determined by current
*      value of "spect_alu_op_reg" and is performed on values in "spect_alu_in_reg". Unit
*      assumes that value in "spect_alu_op_reg" is stable until the operation is done.
*   5. When operation is done, ALU stores the result into "spect_intermediate_reg", sets
*      "o_alu_done" = '1' and "spect_alu_fsm" moves back to "st_idle" state.
*   6. In the same cycle when "o_alu_done" = '1', "spect_intermediate_reg" contains the result.
*
* Notes:
* The write access into "spect_alu_in_reg" is driven by "spect_alu_fsm". External system
* can write input data only if "spect_alu_fsm" is in "st_idle" state.
*
* The unit assumes that it can write into "spect_intermediate_reg" when it is running.
* It is responsibility of external system to ensure this condition is fulfilled.
*
**************************************************************************************************/

module spect_alu
    import spect_pkg::*;
    import spect_alu_pkg::*;
    import spect_dtph_pkg::*;
(
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                                clk_sys                     ,
    input  logic                                rst                         ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // ALU Inputs and Control
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  alu_in_reg_values_ret_t              i_alu_in                    ,
    input  alu_op_t                             i_alu_op                    ,
    input  logic                                i_alu_op_we                 ,
    input  logic                                i_alu_start                 ,
    output logic                                o_alu_done                  ,

    // Input Register Control
    input  alu_in_reg_we_ret_t                  i_alu_in_reg_ctrl_we        ,
    input  alu_in_reg_we_ret_t                  i_alu_in_reg_prchg_en       ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Flags and Result
    ///////////////////////////////////////////////////////////////////////////////////////////
    output logic                                o_alu_flag_c                ,
    output logic                                o_alu_flag_z                ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Intermediate Register Control from ALU
    ///////////////////////////////////////////////////////////////////////////////////////////
    output intr_reg_write_mode_t                o_alu_intr_reg_ctrl_mode    ,
    output logic [1:0]                          o_alu_intr_reg_ctrl_write   ,
    output logic [511:0]                        o_alu_res                   ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Other
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                                scan_mode                   ,
    output logic                                bit_flip_error              ,
    input  logic [31:0]                         rubbish
);

    alu_in_reg_values_ret_t     in_reg_in;
    alu_in_reg_values_ret_t     in_reg_out;

    logic [255:0]               mult_a;
    alu_mod_in_ret_t            mod_in;
    logic [1023:0]              hash_in;

    alu_fsm_selects_ret_t       fsm_selects;

    logic [255:0]               basic_res;
    logic [255:0]               bit_set_res;
    logic [255:0]               shift_res;
    logic [255:0]               mod_res;
    logic [511:0]               mult_res;
    logic [511:0]               hash_res;

    logic [255:0]               red256_compose;

    alu_op_t                    alu_op;

    alu_mod_op_t                mod_op;
    logic                       mod_acm;
    alu_mult_op_t               mult_op;
    logic                       hash_init;

    logic                       mod_in_reg_ctrl_ab_sft;

    logic                       mult_in_reg_ctrl_b_sft;
    logic                       mult_in_reg_ctrl_a_we;

    logic                       fsm_in_reg_ctrl_a_we;
    logic                       fsm_in_reg_ctrl_b_we;
    logic                       fsm_in_reg_ctrl_ab_sft;

    alu_in_reg_ctrl_ret_t       in_reg_ctrl;

    alu_fsm_int_starts_ret_t    int_starts;
    alu_fsm_int_dones_ret_t     int_dones;

    alu_tmac_ifc_ret_t          tmac_ifc;

    logic                       hash_bit_flip_err;

    alu_fsm_state_t             fsm_state;

    logic                       mod_clk;
    logic                       mult_clk;
    logic                       hash_clk;
    logic                       tmac_clk;
    logic                       in_reg_clk;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // ALU OP REGISTER
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_alu_op_reg alu_op_reg_inst (
        .clk_sys             (clk_sys),
        .rst                 (rst),
        .i_alu_op            (i_alu_op),
        .i_alu_op_we         (i_alu_op_we),
        .o_alu_op            (alu_op)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // BASIC ALU
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_alu_basic alu_basic_inst (
        .i_alu_basic_a       (in_reg_out.a),
        .i_alu_basic_b       (in_reg_out.b),
        .i_alu_basic_op      (alu_op),
        .o_alu_basic_res     (basic_res),
        .o_alu_basic_zero    (o_alu_flag_z)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SHIFT ALU
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_alu_shift alu_shift_inst (
        .i_alu_shift_a       (in_reg_out.a),
        .i_alu_shift_b_l     (in_reg_out.b[7:0]),
        .i_alu_shift_b_h     (in_reg_out.b[255:248]),
        .i_alu_shift_op      (alu_op),
        .o_alu_shift_res     (shift_res),
        .o_alu_shift_carry   (o_alu_flag_c)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // BIT SET
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_alu_bit_set alu_bit_set_inst (
        .clk_sys             (clk_sys),
        .rst                 (rst),
        .i_alu_bit_set_a     (in_reg_out.a),
        .i_alu_bit_set_b     (in_reg_out.b[7:0]),
        .i_alu_bit_set_op    (alu_op),
        .o_alu_bit_set_res   (bit_set_res)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Modular Unit
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_alu_mod alu_mod_inst (
        .clk_sys                    (mod_clk),
        .rst                        (rst),
        .i_mod_in                   (mod_in),
        .i_mod_op                   (mod_op),
        .i_mod_acm                  (mod_acm),
        .o_mod_res                  (mod_res),
        .o_mod_in_reg_ctrl_ab_sft   (mod_in_reg_ctrl_ab_sft),
        .i_mod_start                (int_starts.mod_start),
        .o_mod_done                 (int_dones.mod_done),
        .scan_mode                  (scan_mode)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // MULTIPLICATION UNIT
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_alu_mult alu_mult_inst (
        .clk_sys                     (mult_clk),
        .rst                         (rst),
        .i_mult_a                    (mult_a),
        .i_mult_b                    (in_reg_out.b[15:0]),
        .i_mult_op                   (mult_op),
        .o_mult_res                  (mult_res),
        .o_mult_in_reg_ctrl_b_sft    (mult_in_reg_ctrl_b_sft),
        .o_mult_in_reg_ctrl_a_we     (mult_in_reg_ctrl_a_we),
        .i_mult_start                (int_starts.mult_start),
        .o_mult_done                 (int_dones.mult_done),
        .scan_mode                   (scan_mode)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // HASH UNIT
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign hash_in = {in_reg_out.h, in_reg_out.m, in_reg_out.b, in_reg_out.a};

    ts_sha_512_top alu_hash_inst (
        .clk                 (hash_clk),
        .rst                 (rst),
        .compute_round       (int_starts.hash_start),
        .busy                (int_dones.hash_done),
        .hash_init           (hash_init),
        .message             (hash_in),
        .hash_val            (hash_res),
        .scan_mode           (scan_mode),
        .bit_flip_err        (hash_bit_flip_err)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // TMAC UNIT
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign tmac_ifc.data_in            = hash_in[815:0];
    assign tmac_ifc.init               = (alu_op == alu_tmac_it_op) ? 1'b1 : 1'b0;
    assign tmac_ifc.compute_initstr    = (alu_op == alu_tmac_is_op) ? 1'b1 : 1'b0;
    assign tmac_ifc.update             = (alu_op == alu_tmac_up_op) ? 1'b1 : 1'b0;
    assign tmac_ifc.get_output         = (alu_op == alu_tmac_rd_op) ? 1'b1 : 1'b0;
    assign tmac_ifc.req                = int_starts.tmac_req;
    assign int_dones.tmac_busy         = tmac_ifc.busy;

    ts_tmac_top ts_tmac_top_inst (
        .clk                    (tmac_clk),
        .rst                    (rst),
        .scan_mode              (scan_mode),
        .req                    (tmac_ifc.req),
        .init                   (tmac_ifc.init),
        .compute_initstr        (tmac_ifc.compute_initstr),
        .update                 (tmac_ifc.update),
        .get_output             (tmac_ifc.get_output),
        .busy                   (tmac_ifc.busy),
        .data_in                (tmac_ifc.data_in),
        .data_out               (tmac_ifc.data_out),
        .kck_data_out_a         (tmac_ifc.kck_data_out_a),
        .kck_data_out_b         (tmac_ifc.kck_data_out_b),
        .kck_data_out_c         (tmac_ifc.kck_data_out_c),
        .bit_flip_err           (tmac_ifc.bit_flip_err)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SELECTS
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_alu_in_reg_controll_select select_in_reg_ctrl_inst (
        .i_from_external        (i_alu_in_reg_ctrl_we),
        .i_from_fsm_a_we        (fsm_in_reg_ctrl_a_we),
        .i_from_fsm_b_we        (fsm_in_reg_ctrl_b_we),
        .i_from_fsm_ab_sft      (fsm_in_reg_ctrl_ab_sft),
        .i_from_mult_b_sft      (mult_in_reg_ctrl_b_sft),
        .i_from_mult_a_we       (mult_in_reg_ctrl_a_we),
        .i_from_mod_ab_sft      (mod_in_reg_ctrl_ab_sft),
        .i_select               (fsm_selects.in_reg_ctrl),
        .o_in_reg_ctrl          (in_reg_ctrl)
    );

    spect_alu_in_reg_in_select select_in_reg_in_inst (
        .i_from_external_a      (i_alu_in.a),
        .i_from_external_b      (i_alu_in.b),
        .i_from_mod             (mod_res),
        .i_from_mult_res        (mult_res),
        .i_select               (fsm_selects.in_reg_in),
        .o_in_reg_in_a          (in_reg_in.a),
        .o_in_reg_in_b          (in_reg_in.b)
    );

    assign in_reg_in.m = i_alu_in.m;
    assign in_reg_in.h = i_alu_in.h;

    spect_alu_mod_in_select select_to_alu_mod_inst (
        .i_from_in_reg_a        (in_reg_out.a),
        .i_from_in_reg_b        (in_reg_out.b),
        .i_from_red256          (red256_compose),
        .i_select               (fsm_selects.mod_in),
        .o_mod_in_a             (mod_in.a),
        .o_mod_in_b             (mod_in.b)
    );

    assign mod_in.m = in_reg_out.m;

    spect_alu_mult_a_select select_mult_a_inst (
        .i_a                    (in_reg_out.a),
        .i_m                    (in_reg_out.m),
        .i_select               (fsm_selects.mult_a),
        .o_a                    (mult_a)
    );

    spect_alu_res_select select_alu_res_inst (
        .i_from_basic           (basic_res),
        .i_from_shift           (shift_res),
        .i_from_mod             (mod_res),
        .i_from_hash            (hash_res),
        .i_from_bit_set         (bit_set_res),
        .i_from_tmac            (tmac_ifc.data_out),
        .i_select               (alu_op),
        .o_alu_res              (o_alu_res)
    );

    spect_alu_red256_composer red256_composer_inst (
        .i_val                  (mult_res),
        .i_select               (fsm_selects.red256_compose),
        .o_val                  (red256_compose)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // INPUT REGISTER
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_alu_in_reg input_register_inst (
        .clk_sys                (in_reg_clk),
        .rst                    (rst),
        .i_in_reg_in            (in_reg_in),
        .i_in_reg_ctrl          (in_reg_ctrl),
        .o_in_reg_out           (in_reg_out),
        .i_in_reg_prchg_en      (i_alu_in_reg_prchg_en),
        .rubbish                (rubbish)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // ALU FSM
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_alu_fsm controller_inst (
        .clk_sys                     (clk_sys),
        .rst                         (rst),
        .i_alu_op                    (alu_op),
        .o_int_starts                (int_starts),
        .i_int_dones                 (int_dones),
        .o_fsm_selects               (fsm_selects),
        .o_fsm_in_reg_ctrl_a_we      (fsm_in_reg_ctrl_a_we),
        .o_fsm_in_reg_ctrl_b_we      (fsm_in_reg_ctrl_b_we),
        .o_fsm_in_reg_ctrl_ab_sft    (fsm_in_reg_ctrl_ab_sft),
        .o_mult_op                   (mult_op),
        .o_mod_op                    (mod_op),
        .o_mod_acm                   (mod_acm),
        .o_hash_init                 (hash_init),
        .o_alu_intr_reg_ctrl_mode    (o_alu_intr_reg_ctrl_mode),
        .o_alu_intr_reg_ctrl_write   (o_alu_intr_reg_ctrl_write),
        .i_fsm_start                 (i_alu_start),
        .o_fsm_done                  (o_alu_done),
        .o_fsm_state                 (fsm_state)
    );

    spect_alu_clk_ctrl spect_clk_ctrl_inst (
        .clk_sys             (clk_sys),
        .scan_mode           (scan_mode),
        .i_fsm_state         (fsm_state),
        .i_in_reg_ctrl       (in_reg_ctrl),
        .o_mod_clk           (mod_clk),
        .o_mult_clk          (mult_clk),
        .o_hash_clk          (hash_clk),
        .o_tmac_clk          (tmac_clk),
        .o_in_reg_clk        (in_reg_clk)
    );

    assign bit_flip_error = hash_bit_flip_err | tmac_ifc.bit_flip_err;

endmodule
