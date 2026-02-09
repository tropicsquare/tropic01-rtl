/**************************************************************************************************
* SPECT ALU package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  This package contains:
*      * Enumerated types for operations of ALU and its sub-units and selections within ALU
*      * Record types for communication between sub-units within ALU, e. g. control signals
*        of Input Register
*      * Constants of default values of some of the record types to help separate the actual
*        structure of them from the implementation.
*      * Some other constants.
*
**************************************************************************************************/

package spect_alu_pkg;

    typedef enum logic [5:0] {
        st_alu_idle,
        st_alu_noise_gen,
        st_alu_bit_set_stage1,
        // modular addition, subtraction and reduction
        st_alu_mod_add_op_start,
        st_alu_mod_add_op_run,
        st_alu_mod_sub_op_start,
        st_alu_mod_sub_op_run,
        st_alu_mod_reduc_op_start,
        st_alu_mod_reduc_op_run,
        // multiplications 256x256 and 25519
        st_alu_mult_axb_start,
        st_alu_mult_axb_run,
        st_alu_store_axb_for_reduce,
        st_alu_mult_mxb_start,
        st_alu_mult_mxb_run,
        st_alu_mult_25519_start,
        st_alu_mult_25519_run,
        st_alu_mult_25519_final_reduce_start,
        st_alu_mult_25519_final_reduce_run,
        // P-256 reduction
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
        // scalar blinding
        st_alu_scbld_add_scalar_1_start,
        st_alu_scbld_add_scalar_1_run,
        st_alu_scbld_add_scalar_2_start,
        st_alu_scbld_add_scalar_2_run,
        st_alu_scbld_store_final,
        // hash
        st_alu_hash_init_start,
        st_alu_hash_init_run,
        st_alu_hash_start,
        st_alu_hash_run,
        // TMAC
        st_alu_tmac_start,
        st_alu_tmac_run,
        // output passing out
        st_alu_pass_out_256,
        st_alu_pass_out_512,
        // computation done
        st_alu_done
    } alu_fsm_state_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // OPERATION TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////
    typedef enum logic [5:0] {
        alu_basic_op_lsl,       // logic left shift (1 bit)
        alu_basic_op_lsr,       // logic right shift (1 bit)
        alu_basic_op_rol,       // rotate left (1 bit)
        alu_basic_op_ror,       // rotate right (1 bit)
        alu_basic_op_rol8,      // rotate left (8 bit)
        alu_basic_op_ror8,      // rotate right (8 bit)
        alu_basic_op_rolin,     // rotate left in (8 bit)
        alu_basic_op_rorin,     // rotate right in (8 bit)
        alu_basic_op_swe,       // switch byte endianity

        alu_basic_op_add,       // 32 bit addition
        alu_basic_op_sub,       // 32 bit subtraction
        alu_basic_op_and256,    // 256 bit and
        alu_basic_op_and_immd,  // Immd. and
        alu_basic_op_or256,     // 256 bit or
        alu_basic_op_or_immd,   // Immd. bit or
        alu_basic_op_xor256,    // 256 bit xor
        alu_basic_op_xor_immd,  // Immd. bit xor
        alu_basic_op_not256,    // 256 bit not

        alu_basic_op_set_bit,   // set bit
        alu_basic_op_clear_bit, // clear bit

        alu_mod_op_add,         // 256 bit modular addition
        alu_mod_op_sub,         // 256 bit modular subtraction

        alu_reduce_m_op,        // modular reduction of up to 512 bit value by up to 256 bit modulus

        alu_mul_m_op,           // 256 bit modular multiplication
        alu_mul_256_op,         // multiplication in GF(p256)
        alu_mul_25519_op,       // multiplication in GF(p25519)

        alu_scbld_op,           // scalar blinding as described in header of spect_alu_fsm.vhd

        alu_hash_init_op,       // initialize hash unit
        alu_hash_op,            // SHA-512

        alu_tmac_it_op,         // TMAC Init
        alu_tmac_is_op,         // TMAC Init String
        alu_tmac_up_op,         // TMAC Update
        alu_tmac_rd_op,         // TMAC Read

        alu_noise_op,

        alu_op_xxx              // default value, no op
    } alu_op_t;

    // OPARATIONS OF MODULAR UNIT
    // see header of spect_alu_mod.sv
    typedef enum logic [2:0] {
        alu_modular_op_add,
        alu_modular_op_sub,
        alu_modular_op_reduce,
        alu_modular_op_reduce_once,
        alu_modular_op_nm_add,
        alu_modular_op_nm_add_c
    } alu_mod_op_t;

    // OPARATIONS OF MULTIPLICATION UNIT
    // see header of spect_alu_multiplication.sv
    typedef enum logic [1:0] {
        alu_multiplier_op_256x256,
        alu_multiplier_op_25519,
        alu_multiplier_op_noise
    } alu_mult_op_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // DATA SELECT TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    // select INPUT of INPUT REGISTER
    typedef enum logic [1:0] {
        sel_in_external,
        sel_in_mult,
        sel_in_mod_res,
        sel_in_mult_res
    } alu_in_reg_in_sel_t;

    // select CONTROL SIGNALS of INPUT REGISTER
    typedef enum logic [1:0] {
        sel_ctrl_external,
        sel_ctrl_ctrl,
        sel_ctrl_mult,
        sel_ctrl_mod
    } alu_in_reg_ctrl_sel_t;

    // select INPUT of MULTIPLICATION UNIT
    typedef enum logic {
        sel_a,
        sel_m
    } alu_mult_a_sel_t;

    // select VALUE TO COMPOSE in RED256 COMPOSER
    typedef enum logic [3:0] {
        sel_t1,
        sel_s1,
        sel_s2,
        sel_s3,
        sel_s4,
        sel_d1,
        sel_d2,
        sel_d3,
        sel_d4,
        sel_high,
        sel_low
    } alu_red256_compose_sel_t;

    // select INPUT of MODULAR UNIT
    typedef enum logic [1:0] {
        sel_a_b,
        sel_0_b,
        sel_red256_0,
        sel_a_red256
     } alu_mod_in_sel_t;

    // select OUTPUT of ALU
    typedef enum logic [2:0] {
        sel_from_basic,
        sel_from_shift,
        sel_from_mod,
        sel_from_hash,
        sel_from_tmac,
        sel_from_bit_set
    } alu_output_sel_t;

    // select COMPARISON MODE of ZERO COMPARE UNIT
    // see header of spect_alu_zero_compare.sv
    typedef enum logic {
        mode_32,
        mode_256
    } alu_zero_compare_mode_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // INPUT REGISTER TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    typedef struct packed {
        logic [255:0]       a;
        logic [255:0]       b;
        logic [255:0]       m;
        logic [255:0]       h;
    } alu_in_reg_values_ret_t;

    typedef struct packed {
        logic               a;
        logic               b;
        logic               m;
        logic               h;
    } alu_in_reg_we_ret_t;

    // CONTROL SIGNALS
    typedef struct packed {
        alu_in_reg_we_ret_t  we;
        logic               b_shift_r16;
        logic               ab_shift_l1;
    } alu_in_reg_ctrl_ret_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // CONTROLLER TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    // INTERNAL STARTS
    typedef struct packed {
        logic               mult_start;
        logic               mod_start;
        logic               hash_start;
        logic               tmac_req;
    } alu_fsm_int_starts_ret_t;

    // INTERNAL DONES
    typedef struct packed {
        logic               mult_done;
        logic               mod_done;
        logic               hash_done;
        logic               tmac_busy;
    } alu_fsm_int_dones_ret_t;

    // SELECTS
    typedef struct packed {
        alu_in_reg_in_sel_t         in_reg_in;
        alu_in_reg_ctrl_sel_t       in_reg_ctrl;
        alu_mult_a_sel_t            mult_a;
        alu_red256_compose_sel_t    red256_compose;
        alu_mod_in_sel_t            mod_in;
    } alu_fsm_selects_ret_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // OTHER TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    // INPUT of MODULAR UNIT
    typedef struct packed {
        logic [255:0] a;
        logic [255:0] b;
        logic [255:0] m;
    } alu_mod_in_ret_t;

    typedef struct packed {
        logic               req;
        logic               init;
        logic               compute_initstr;
        logic               update;
        logic               get_output;
        logic               busy;
        logic [815:0]       data_in;
        logic [255:0]       data_out;
        logic [15:0]        kck_data_out_a;
        logic [15:0]        kck_data_out_b;
        logic [15:0]        kck_data_out_c;
        logic               bit_flip_err;
    } alu_tmac_ifc_ret_t;

    localparam alu_in_reg_values_ret_t C_CLEAR_ALU_IN_REG_VALUES = '{
        default: '0
    };

    localparam alu_in_reg_ctrl_ret_t C_CLEAR_ALU_IN_REG_CTRL = '{
        default: '0
    };

    localparam alu_fsm_int_starts_ret_t C_CLEAR_ALU_FSM_INT_STARTS = '{
        default: '0
    };

    localparam alu_fsm_int_dones_ret_t C_CLEAR_ALU_FSM_INT_DONES = '{
        default: '0
    };

    localparam alu_fsm_selects_ret_t C_CLEAR_ALU_FSM_SELECTS = '{
        in_reg_in      : sel_in_external,
        in_reg_ctrl    : sel_ctrl_ctrl,
        mult_a         : sel_a,
        red256_compose : sel_low,
        mod_in         : sel_a_b
    };

    localparam logic [255:0] C_SCBLD_RNG_MASK = (256'b0) | (256'b1 << 255) | (256'b1 << 223);

endpackage