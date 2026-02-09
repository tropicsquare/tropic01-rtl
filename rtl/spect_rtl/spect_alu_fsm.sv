/**************************************************************************************************
* SPECT - DTPH - ALU - controler FSM
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  Inputs:
*      * Gets operation on "i_alu_op" port.
*      * Receives "done" signals of multiplication, modular and hash units on "i_int_dones" port.
*      * Receives "start" signal from external system on "i_start" port.
*      * When "i_alu_ld_for_scbld" = '1', input of "spect_alu_in_reg.b" is masked with
*        "C_SCBLD_RNG_MASK" when loaded from external system.
*
*  Output control signals:
*      * Controls data flow in ALU with "o_fsm_selects".
*      * Controls ALU input register with "o_fsm_in_reg_ctrl".
*      * Sets operation for ALU subunits with "os_{mult, mod, bit_32, shift}_op"
*        and "o_mod_acm".
*      * Initialize hash unit with "o_hash_init".
*      * Controls "spect_intermediate_reg" in "spect_cpu_dtpth" with "o_alu_intr_reg_ctrl".
*
*  Operations:
*      Implements all operations described with spect_alu_pkg.vhd - alu_op_t with use of units
*      in cpu_datapath/alu folder.
*
*  Algorithms:
*      * multiplication in GF(p256) (p256 = 2^256 ? 2^224 + 2^192 + 2^96 - 1):
*          input: A, B values in GF(p256)
*          output: C = A * B (mod p256)
*           1. P = A * B               (spect_alu_multiplication)
*           2. C = d1 (mod p256)       (spect_alu_mod)
*           3. C += d2 (mod p256)      -//-
*           4. C += d3 (mod p256)      -//-
*           5. C += d4 (mod p256)      -//-
*           6. B = C                   (spect_alu_in_reg)
*           7. C = t (mod p256)        (spect_alu_mod)
*           8. C += s1 (mod p256)      -//-
*           9. C += s1 (mod p256)      -//-
*          10. C += s2 (mod p256)      -//-
*          11. C += s3 (mod p256)      -//-
*          12. C += s4 (mod p256)      -//-
*          13. C -= B (mod p256)       -//-
*          14. return C
*
*          Notes: Values d1 .. d4, t, s1 .. s4 are composed out of P with
*                 "spect_alu_red256_composer" out of P.
*                 "spect_alu_in_reg.m" must contain p256!
*
*                  In each step, one trial subtraction of p256 is done.
*                  After steps 3, 8, 9, 11 and 12 one more trial subtraction is done.
*
*      * scalar blinding:
*          input: scalar "s", random value "rng", order of the curve "#E"
*          output: s' = s + (rdn & (2^255 + 2^223)) * #E
*          1. A = s; B = rdn & (2^255 + 2^223); M = #E
*          2. P = M * B
*          3. C = P(255:0) + s
*          4. store C to "spect_intermediate_reg(255:0)"
*          5. C = P(511:256) + 0 + carry
*          6. store C to "spect_intermediate_reg(511:256)"
*          7. s' = "spect_intermediate_reg(511:0)"
*
*  Protocol for operation:
*      See protocol for operation in header of "spect_alu".
*
**************************************************************************************************/

module spect_alu_fsm
    import spect_pkg::*;
    import spect_alu_pkg::*;
    import spect_dtph_pkg::*;
(
    input  logic                          clk_sys,
    input  logic                          rst,

    input  alu_op_t                       i_alu_op,
    output alu_fsm_int_starts_ret_t       o_int_starts,
    input  alu_fsm_int_dones_ret_t        i_int_dones,

    output alu_fsm_selects_ret_t          o_fsm_selects,

    output logic                          o_fsm_in_reg_ctrl_a_we,
    output logic                          o_fsm_in_reg_ctrl_b_we,
    output logic                          o_fsm_in_reg_ctrl_ab_sft,

    output alu_mult_op_t                  o_mult_op,
    output alu_mod_op_t                   o_mod_op,
    output logic                          o_mod_acm,
    output logic                          o_hash_init,

    output intr_reg_write_mode_t          o_alu_intr_reg_ctrl_mode,
    output logic [1:0]                    o_alu_intr_reg_ctrl_write,

    input  logic                          i_fsm_start,
    output logic                          o_fsm_done,

    output alu_fsm_state_t                o_fsm_state
);

    alu_fsm_state_t curr_state;
    alu_fsm_state_t next_state;
    alu_fsm_state_t prev_state;

    logic           s_state_change;
    logic           s_p256_reduce_continue;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // State Register
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin : state_reg_proc
        if (rst) begin
            curr_state <= st_alu_idle;
        end else begin
            curr_state <= next_state;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Prev Register
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin : prev_state_reg_proc
        if (rst) begin
            prev_state <= st_alu_idle;
        end else begin
            prev_state <= curr_state;
        end
    end

    assign o_fsm_state = curr_state;

    // Catches the change of state
    assign s_state_change = (curr_state != prev_state) ? 1'b1 : 1'b0;
    assign s_p256_reduce_continue = ~s_state_change & i_int_dones.mod_done;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Next State Logic
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb begin : fsm_transition_proc
        next_state = curr_state; // Default to staying in the current state

        case (curr_state)
            st_alu_idle : begin
                if (i_alu_op == alu_noise_op) begin
                    next_state = st_alu_noise_gen;
                end
                else if (i_fsm_start) begin
                    case (i_alu_op)
                        // Shift operations (grouped)
                        alu_basic_op_lsl,
                        alu_basic_op_lsr,
                        alu_basic_op_rol,
                        alu_basic_op_rol8,
                        alu_basic_op_rolin,
                        alu_basic_op_ror,
                        alu_basic_op_ror8,
                        alu_basic_op_rorin,
                        // Basic arithmetic/logical operations (grouped)
                        alu_basic_op_sub,
                        alu_basic_op_add,
                        alu_basic_op_and256,
                        alu_basic_op_and_immd,
                        alu_basic_op_or256,
                        alu_basic_op_or_immd,
                        alu_basic_op_xor256,
                        alu_basic_op_xor_immd,
                        alu_basic_op_not256,
                        alu_basic_op_swe : begin
                            next_state = st_alu_pass_out_256;
                        end

                        alu_basic_op_set_bit,
                        alu_basic_op_clear_bit : begin
                            next_state = st_alu_bit_set_stage1;
                        end

                        alu_mod_op_add : begin
                            next_state = st_alu_mod_add_op_start;
                        end

                        alu_mod_op_sub : begin
                            next_state = st_alu_mod_sub_op_start;
                        end

                        alu_reduce_m_op : begin
                            next_state = st_alu_mod_reduc_op_start;
                        end

                        alu_mul_m_op,
                        alu_mul_256_op : begin
                            next_state = st_alu_mult_axb_start;
                        end

                        alu_mul_25519_op : begin
                            next_state = st_alu_mult_25519_start;
                        end

                        alu_scbld_op : begin
                            next_state = st_alu_mult_mxb_start;
                        end

                        alu_hash_op : begin
                            next_state = st_alu_hash_start;
                        end

                        alu_hash_init_op : begin
                            next_state = st_alu_hash_init_start;
                        end

                        alu_tmac_it_op,
                        alu_tmac_is_op,
                        alu_tmac_up_op,
                        alu_tmac_rd_op : begin
                            next_state = st_alu_tmac_start;
                        end

                        default : begin
                            next_state = st_alu_done;
                        end
                    endcase
                end
            end
            // ---------------------------------------------------------------------------------
            // NOISE GEN
            st_alu_noise_gen : begin
                if (i_alu_op != alu_noise_op) begin
                    next_state = st_alu_idle;
                end
            end

            // ---------------------------------------------------------------------------------
            // BIT SET (2 CYCLE)
            st_alu_bit_set_stage1 : begin
                next_state = st_alu_pass_out_256;
            end

            // ---------------------------------------------------------------------------------
            // MODULAR ARITHMETIC BY GENERAL MODULUS
            st_alu_mod_add_op_start : begin
                next_state = st_alu_mod_add_op_run;
            end

            st_alu_mod_sub_op_start : begin
                next_state = st_alu_mod_sub_op_run;
            end

            st_alu_mod_reduc_op_start : begin
                next_state = st_alu_mod_reduc_op_run;
            end

            st_alu_mod_add_op_run,
            st_alu_mod_sub_op_run,
            st_alu_mod_reduc_op_run : begin
                if (i_int_dones.mod_done) begin
                    next_state = st_alu_pass_out_256;
                end
            end

            // ---------------------------------------------------------------------------------
            // MULTIPLICATION A*B USED FOR MULP256 AND GENERAL MODULUS
            // first start A*B, then wait on done and decide if reduce p256 or general modulus
            st_alu_mult_axb_start : begin
                next_state = st_alu_mult_axb_run;
            end

            st_alu_mult_axb_run : begin
                if (i_int_dones.mult_done) begin
                    case (i_alu_op)
                        alu_mul_256_op  : next_state = st_alu_reduce_p256_d1p0;
                        alu_mul_m_op    : next_state = st_alu_store_axb_for_reduce;
                        default         : next_state = st_alu_idle; // Unreachable
                    endcase
                end
            end

            // store 512 bit result to input register to reduce
            st_alu_store_axb_for_reduce : begin
                next_state = st_alu_mod_reduc_op_start;
            end

            // ---------------------------------------------------------------------------------
            // REDUCTION MODULO P256
            // Moves to next state if "spect_alu_mod" is done and fsm is in the curr state
            // for more than 1 cycle. This is necessary so fsm do not reacts on "done" signal set
            // by previous addition.
            // By this approach, the calculation can be continuous and fsm do not need to wait one
            // cycle between each addition.
            st_alu_reduce_p256_d1p0 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_pd2;
                end
            end

            st_alu_reduce_p256_pd2 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_p0_0;
                end
            end

            st_alu_reduce_p256_p0_0 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_p_d3;
                end
            end

            st_alu_reduce_p256_p_d3 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_p_d4;
                end
            end

            st_alu_reduce_p256_p_d4 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_store_minuses;
                end
            end

            st_alu_reduce_p256_store_minuses : begin
                next_state = st_alu_reduce_p256_tp0;
            end

            st_alu_reduce_p256_tp0 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_ps1_0;
                end
            end

            st_alu_reduce_p256_ps1_0 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_p0_1;
                end
            end

            st_alu_reduce_p256_p0_1 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_ps1_1;
                end
            end

            st_alu_reduce_p256_ps1_1 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_p0_2;
                end
            end

            st_alu_reduce_p256_p0_2 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_ps2;
                end
            end

            st_alu_reduce_p256_ps2 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_ps3;
                end
            end

            st_alu_reduce_p256_ps3 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_p0_3;
                end
            end

            st_alu_reduce_p256_p0_3 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_ps4;
                end
            end

            st_alu_reduce_p256_ps4 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_p0_4;
                end
            end

            st_alu_reduce_p256_p0_4 : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_reduce_p256_mb;
                end
            end

            st_alu_reduce_p256_mb : begin
                if (s_p256_reduce_continue) begin
                    next_state = st_alu_pass_out_256;
                end
            end
            // End of P256 reduction

            // ---------------------------------------------------------------------------------
            // SCALAR BLINDING
            // first do rng * q (B*M), then wait on done from "spect_alu_multiplication",
            // then add the result to A in two cycles and store the 512 bit result to
            // "spect_intermediate_reg"
            st_alu_mult_mxb_start : begin
                next_state = st_alu_mult_mxb_run;
            end

            st_alu_mult_mxb_run : begin
                if (i_int_dones.mult_done) begin
                    next_state = st_alu_scbld_add_scalar_1_start;
                end
            end

            st_alu_scbld_add_scalar_1_start : begin
                next_state = st_alu_scbld_add_scalar_1_run;
            end

            st_alu_scbld_add_scalar_1_run : begin
                if (i_int_dones.mod_done) begin
                    next_state = st_alu_scbld_add_scalar_2_start;
                end
            end

            st_alu_scbld_add_scalar_2_start : begin
                next_state = st_alu_scbld_add_scalar_2_run;
            end

            st_alu_scbld_add_scalar_2_run : begin
                if (i_int_dones.mod_done) begin
                    next_state = st_alu_scbld_store_final;
                end
            end

            st_alu_scbld_store_final : begin
                next_state = st_alu_done;
            end

            // ---------------------------------------------------------------------------------
            // MULTIPLICATION IN GF(p25519)
            // first start the operation in "spect_alu_multiplication", then wait on done
            // then reduce the result by 1*P once more by "spect_alu_mod"
            st_alu_mult_25519_start : begin
                next_state = st_alu_mult_25519_run;
            end

            st_alu_mult_25519_run : begin
                if (i_int_dones.mult_done) begin
                    next_state = st_alu_mult_25519_final_reduce_start;
                end
            end

            st_alu_mult_25519_final_reduce_start : begin
                next_state = st_alu_mult_25519_final_reduce_run;
            end

            st_alu_mult_25519_final_reduce_run : begin
                if (i_int_dones.mod_done) begin
                    next_state = st_alu_pass_out_256;
                end
            end

            // ---------------------------------------------------------------------------------
            // HASH INITIALIZATION
            st_alu_hash_init_start : begin
                next_state = st_alu_hash_init_run;
            end

            st_alu_hash_init_run : begin
                // `hash_done` active low
                if (!i_int_dones.hash_done) begin
                    next_state = st_alu_done;
                end
            end

            // ---------------------------------------------------------------------------------
            // HASH SHA-512
            // first start the operation, then wait on done,
            // then store the 512 bit result to inter reg
            st_alu_hash_start : begin
                next_state = st_alu_hash_run;
            end

            st_alu_hash_run : begin
                // `hash_done` active low
                if (!i_int_dones.hash_done) begin
                    next_state = st_alu_pass_out_512;
                end
            end

            st_alu_pass_out_512 : begin
                next_state = st_alu_done;
            end

            // ---------------------------------------------------------------------------------
            // TMAC
            // Start the operation and wait for tmac_busy = 1
            // Then wait on tmac_busy = 0
            st_alu_tmac_start : begin
                if (i_int_dones.tmac_busy) begin
                    next_state = st_alu_tmac_run;
                end
            end

            st_alu_tmac_run : begin
                if (!i_int_dones.tmac_busy) begin
                    if (i_alu_op == alu_tmac_rd_op) begin
                        next_state = st_alu_pass_out_256;
                    end else begin
                        next_state = st_alu_done;
                    end
                end
            end

            st_alu_pass_out_256 : begin
                next_state = st_alu_done;
            end

            st_alu_done : begin
                next_state = st_alu_idle;
            end

            default : begin
                next_state = st_alu_idle;
            end
        endcase
    end


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Output Logic (based on current state)
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb begin : fsm_output_proc
        o_int_starts                = C_CLEAR_ALU_FSM_INT_STARTS;
        o_fsm_selects               = C_CLEAR_ALU_FSM_SELECTS;
        o_mult_op                   = alu_multiplier_op_256x256;
        o_mod_op                    = alu_modular_op_add;
        o_alu_intr_reg_ctrl_mode    = irwm_256;
        o_alu_intr_reg_ctrl_write   = 2'b00;

        o_fsm_in_reg_ctrl_b_we      = 1'b0;
        o_fsm_in_reg_ctrl_a_we      = 1'b0;
        o_fsm_in_reg_ctrl_ab_sft    = 1'b0;

        o_mod_acm                   = 1'b0;
        o_hash_init                 = 1'b0;

        o_fsm_done                  = 1'b0;


        case (curr_state)
            // IDLE ... let external load the input values to alu_in_reg
            st_alu_idle : begin
                o_fsm_selects.in_reg_in     = sel_in_external;
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_external;
            end

            // NOISE GEN
            st_alu_noise_gen : begin
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_ctrl;
                o_fsm_in_reg_ctrl_ab_sft    = 1'b1;
                o_mult_op                   = alu_multiplier_op_noise;
            end

            // BIT SETs
            st_alu_bit_set_stage1 : begin
                // No explicit outputs set
            end

            // ADDITION MOD GENERAL MODULUS
            st_alu_mod_add_op_start : begin
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_a_b;                      // pass "spect_alu_in_reg.a/b" values as a, b input of "spect_alu_mod"
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mod;                 // give "spect_alu_mod" control access in to "spect_alu_in_reg"
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            st_alu_mod_add_op_run : begin // hold control signals set in "st_alu_mod_add_op_start" state and shut down start signal
                o_mod_op                    = alu_modular_op_add;
                o_fsm_selects.mod_in        = sel_a_b;
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mod;
            end

            // SUBTRACTION MOD GENERAL MODULUS
            st_alu_mod_sub_op_start : begin
                o_mod_op                    = alu_modular_op_sub;           // set op for "spect_alu_mod" to modular subtraction
                o_fsm_selects.mod_in        = sel_a_b;                      // pass "spect_alu_in_reg.a/b" values as a, b input of "spect_alu_mod"
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mod;                 // give "spect_alu_mod" control access in to "spect_alu_in_reg"
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            st_alu_mod_sub_op_run : begin // hold control signals set in "st_alu_mod_sub_op_start" state and shut down start signal
                o_mod_op                    = alu_modular_op_sub;
                o_fsm_selects.mod_in        = sel_a_b;
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mod;
            end

            // REDUCTION MODULO GENERAL MODULUS
            st_alu_mod_reduc_op_start : begin
                o_mod_op                    = alu_modular_op_reduce;        // set op for "spect_alu_mod" to modular reduction
                o_fsm_selects.mod_in        = sel_a_b;                      // pass "spect_alu_in_reg.a/b" values as a, b input of "spect_alu_mod"
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mod;                 // give "spect_alu_mod" control access in to "spect_alu_in_reg"
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            st_alu_mod_reduc_op_run : begin // hold control signals set in "st_alu_mod_reduc_op_start" state and shut down start signal
                o_mod_op                    = alu_modular_op_reduce;
                o_fsm_selects.mod_in        = sel_a_b;
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mod;
            end

            // MULTIPLICATION A * B
            st_alu_mult_axb_start : begin
                o_mult_op                   = alu_multiplier_op_256x256;    // set op for "spect_alu_multiplication" to non-modular 256x256 multiplication
                o_fsm_selects.mult_a        = sel_a;                        // set input a of "spect_alu_multiplication" as "spect_alu_in_reg.a"
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mult;                // give "spect_alu_multiplication" control access in to "spect_alu_in_reg"
                o_fsm_selects.in_reg_in     = sel_in_mult;                  // set input of "spect_alu_in_reg" as value from "spect_alu_multiplication" (port "o_in_reg_in")
                o_int_starts.mult_start     = 1'b1;                         // start "spect_alu_multiplication"
            end

            st_alu_mult_axb_run : begin // hold control signals set in "st_alu_mult_axb_start" state and shut down start signal
                o_mult_op                   = alu_multiplier_op_256x256;
                o_fsm_selects.mult_a        = sel_a;
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mult;
                o_fsm_selects.in_reg_in     = sel_in_mult;
            end

            // STORE THE RESULT OF A * B TO INPUT REGISTER
            st_alu_store_axb_for_reduce : begin
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_ctrl;                // take control access in to "spect_alu_in_reg"
                o_fsm_selects.in_reg_in     = sel_in_mult_res;              // set input of "spect_alu_in_reg" as result of "spect_alu_multiplication"
                o_fsm_in_reg_ctrl_a_we      = 1'b1;                         // write the result in to "spect_alu_in_reg"
                o_fsm_in_reg_ctrl_b_we      = 1'b1;
            end

            st_alu_mult_mxb_start : begin
                o_mult_op                   = alu_multiplier_op_256x256;    // set op for "spect_alu_multiplication" to non-modular 256x256 multiplication
                o_fsm_selects.mult_a        = sel_m;                        // set input a of "spect_alu_multiplication" as "spect_alu_in_reg.m"
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mult;                // give "spect_alu_multiplication" control access in to "spect_alu_in_reg"
                o_fsm_selects.in_reg_in     = sel_in_mult;                  // set input of "spect_alu_in_reg" as value from "spect_alu_multiplication" (port "o_in_reg_in")
                o_int_starts.mult_start     = 1'b1;                         // start "spect_alu_multiplication"
            end

            st_alu_mult_mxb_run : begin // hold control signals set in "st_alu_mult_mxb_start" state and shut down start signal
                o_mult_op                   = alu_multiplier_op_256x256;
                o_fsm_selects.mult_a        = sel_m;
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mult;
                o_fsm_selects.in_reg_in     = sel_in_mult;
            end

            // MULTIPLICATION IN GF(p25519)
            st_alu_mult_25519_start : begin
                o_mult_op                   = alu_multiplier_op_25519;      // set op for "spect_alu_multiplication" to multiplication in GF(p25519)
                o_fsm_selects.mult_a        = sel_a;                        // set input a of "spect_alu_multiplication" as "spect_alu_in_reg.a"
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mult;                // give "spect_alu_multiplication" control access in to "spect_alu_in_reg"
                o_fsm_selects.in_reg_in     = sel_in_mult;                  // set input of "spect_alu_in_reg" as value from "spect_alu_multiplication" (port "o_in_reg_in")
                o_int_starts.mult_start     = 1'b1;                         // start "spect_alu_multiplication"
            end

            st_alu_mult_25519_run : begin // hold control signals set in "st_alu_mult_25519_start" state and shut down start signal
                o_mult_op                   = alu_multiplier_op_25519;
                o_fsm_selects.mult_a        = sel_a;
                o_fsm_selects.in_reg_ctrl   = sel_ctrl_mult;
                o_fsm_selects.in_reg_in     = sel_in_mult;
            end

            st_alu_mult_25519_final_reduce_start : begin
                o_mod_op                    = alu_modular_op_reduce_once;   // set op for "spect_alu_mod" to reduce once
                o_fsm_selects.red256_compose= sel_low;                      // compose "low" from "spect_alu_multiplication" result
                o_fsm_selects.mod_in        = sel_red256_0;                 // pass "spect_alu_red256_composer" output and 0 as a, b input of "spect_alu_mod"
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            st_alu_mult_25519_final_reduce_run : begin // hold control signals set in "st_alu_mult_25519_final_reduce_start" state and shut down start signal
                o_mod_op                    = alu_modular_op_reduce_once;
                o_fsm_selects.red256_compose= sel_low;
                o_fsm_selects.mod_in        = sel_red256_0;
            end

            // REDUCTION MODULO p256
            // C = d1 (mod p256)
            st_alu_reduce_p256_d1p0 : begin
                o_fsm_selects.red256_compose= sel_d1;                       // compose d1 with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_red256_0;                 // pass d1, 0 as a, b input of "spect_alu_mod"
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // C += d2 (mod p256)
            st_alu_reduce_p256_pd2 : begin
                o_fsm_selects.red256_compose= sel_d2;                       // compose d2 with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_a_red256;                 // pass d2 as b input of "spect_alu_mod" (a input does not matter)
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // one more trial subtraction of p256 after step 3
            st_alu_reduce_p256_p0_0 : begin
                o_mod_op                    = alu_modular_op_reduce_once;   // set op for "spect_alu_mod" to reduce once
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // C += d3 (mod p256)
            st_alu_reduce_p256_p_d3 : begin
                o_fsm_selects.red256_compose= sel_d3;                       // compose d3 with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_a_red256;                 // pass d3 as b input of "spect_alu_mod" (a input does not matter)
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // C += d4 (mod p256)
            st_alu_reduce_p256_p_d4 : begin
                o_fsm_selects.red256_compose= sel_d4;                       // compose d4 with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_a_red256;                 // pass d4 as b input of "spect_alu_mod" (a input does not matter)
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // B = C
            st_alu_reduce_p256_store_minuses : begin
                o_fsm_in_reg_ctrl_b_we      = 1'b1;                         // write enable on "spect_alu_in_reg.b"
                o_fsm_selects.in_reg_in     = sel_in_mod_res;               // set "spect_alu_in_reg" input as result of "spect_alu_mod"
            end
            // C = t1 (mod p256)
            st_alu_reduce_p256_tp0 : begin
                o_fsm_selects.red256_compose= sel_t1;                       // compose t with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_red256_0;                 // pass d1, 0 as a, b input of "spect_alu_mod"
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // C += s1 (mod p256)
            st_alu_reduce_p256_ps1_0 : begin
                o_fsm_selects.red256_compose= sel_s1;                       // compose s1 with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_a_red256;                 // pass s1 as b input of "spect_alu_mod" (a input does not matter)
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            st_alu_reduce_p256_p0_1 : begin
                o_mod_op                    = alu_modular_op_reduce_once;   // set op for "spect_alu_mod" to reduce once
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // C += s1 (mod p256)
            st_alu_reduce_p256_ps1_1 : begin
                o_fsm_selects.red256_compose= sel_s1;                       // compose s1 with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_a_red256;                 // pass s1 as b input of "spect_alu_mod" (a input does not matter)
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            st_alu_reduce_p256_p0_2 : begin
                o_mod_op                    = alu_modular_op_reduce_once;   // set op for "spect_alu_mod" to reduce once
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // C += s2 (mod p256)
            st_alu_reduce_p256_ps2 : begin
                o_fsm_selects.red256_compose= sel_s2;                       // compose s2 with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_a_red256;                 // pass s2 as b input of "spect_alu_mod" (a input does not matter)
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // C += s3 (mod p256)
            st_alu_reduce_p256_ps3 : begin
                o_fsm_selects.red256_compose= sel_s3;                       // compose s3 with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_a_red256;                 // pass s3 as b input of "spect_alu_mod" (a input does not matter)
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            st_alu_reduce_p256_p0_3 : begin
                o_mod_op                    = alu_modular_op_reduce_once;   // set op for "spect_alu_mod" to reduce once
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // C += s4 (mod p256)
            st_alu_reduce_p256_ps4 : begin
                o_fsm_selects.red256_compose= sel_s4;                       // compose s4 with "spect_alu_red256_composer" out of P
                o_mod_op                    = alu_modular_op_add;           // set op for "spect_alu_mod" to modular addition
                o_fsm_selects.mod_in        = sel_a_red256;                 // pass s4 as b input of "spect_alu_mod" (a input does not matter)
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            st_alu_reduce_p256_p0_4 : begin
                o_mod_op                    = alu_modular_op_reduce_once;   // set op for "spect_alu_mod" to reduce once
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end
            // C -= B
            st_alu_reduce_p256_mb : begin
                o_mod_op                    = alu_modular_op_sub;           // set op for "spect_alu_mod" to modular subtraction
                o_fsm_selects.mod_in        = sel_0_b;                      // set "spect_alu_in_reg.b" as b input of "spect_alu_mod"
                o_mod_acm                   = 1'b1;                         // set "spect_alu_mod" to behave as accumulator
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            // ADDITION OF SCALAR IN SCALAR BLINDING
            // C = P(255:0) + s
            st_alu_scbld_add_scalar_1_start : begin
                o_fsm_selects.red256_compose= sel_low;                      // compose "low" from "spect_alu_multiplication" result
                o_fsm_selects.mod_in        = sel_a_red256;                 // pass a, low as a, b input of "spect_alu_mod"
                o_mod_op                    = alu_modular_op_nm_add;        // set op for "spect_alu_mod" to non-modular addition
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"
            end

            st_alu_scbld_add_scalar_1_run : begin // hold control signals set in "st_alu_scbld_add_scalar_1_start" state and shut down start signal
                o_fsm_selects.red256_compose= sel_low;
                o_fsm_selects.mod_in        = sel_a_red256;
                o_mod_op                    = alu_modular_op_nm_add;
            end
            // C = P(511:256) + 0 + carry
            st_alu_scbld_add_scalar_2_start : begin
                o_fsm_selects.red256_compose= sel_high;                     // compose "high" from "spect_alu_multiplication" result
                o_fsm_selects.mod_in        = sel_red256_0;                 // sel high, 0 as a, b input of "spect_alu_mod"
                o_mod_op                    = alu_modular_op_nm_add_c;      // set op for "spect_alu_mod" to non-modular addition with carry
                o_int_starts.mod_start      = 1'b1;                         // start "spect_alu_mod"

                o_alu_intr_reg_ctrl_mode    = irwm_256;
                o_alu_intr_reg_ctrl_write   = 2'b01;
            end

            st_alu_scbld_add_scalar_2_run : begin // hold control signals set in "st_alu_scbld_add_scalar_2_start" state and shut down start signal
                o_fsm_selects.red256_compose= sel_high;
                o_fsm_selects.mod_in        = sel_red256_0;
                o_mod_op                    = alu_modular_op_nm_add_c;
            end

            st_alu_scbld_store_final : begin
                o_alu_intr_reg_ctrl_mode    = irwm_256;
                o_alu_intr_reg_ctrl_write   = 2'b10;
            end

            // HASH FUNCTION
            st_alu_hash_init_start : begin
                o_hash_init                 = 1'b1;                         // set "spect_hash_unit" to initialize
            end

            st_alu_hash_init_run : begin
                // nothing needs to be set, waiting on "spect_hash_unit"
            end

            st_alu_hash_start : begin
                o_int_starts.hash_start     = 1'b1;                         // start "spect_hash_unit"
            end

            st_alu_hash_run : begin
                // nothing needs to be set, waiting on "spect_hash_unit"
            end

            st_alu_pass_out_512 : begin
                o_alu_intr_reg_ctrl_mode    = irwm_512;
                o_alu_intr_reg_ctrl_write   = 2'b01;
            end

            // TMAC
            st_alu_tmac_start : begin
                o_int_starts.tmac_req       = 1'b1;
            end

            st_alu_tmac_run : begin
                // nothing needs to be set, waiting on TMAC
            end

            st_alu_pass_out_256 : begin
                o_alu_intr_reg_ctrl_mode    = irwm_256;
                o_alu_intr_reg_ctrl_write   = 2'b01;
            end

            st_alu_done : begin
                o_fsm_done                  = 1'b1;
            end
        endcase
    end

endmodule