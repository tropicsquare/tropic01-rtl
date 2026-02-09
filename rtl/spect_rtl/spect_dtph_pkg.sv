/**************************************************************************************************
* SPECT DATAPATH package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  This package contains:
*      * Enumerated types for selections within datapath
*      * Record types for communication between units within datapath, e.g. control signals
*        for Intermediate Register
*      * Constants of default values of some of the record types to help separate the actual
*        structure of them from the implementation.
*
**************************************************************************************************/

package spect_dtph_pkg;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SELECT TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    // select INPUT of INTERMEDIATE REGISTER
    typedef enum logic [2:0] {
        sel_in_from_alu,
        sel_in_from_mem_subs,
        sel_in_from_reg_file,
        sel_in_from_kbus,
        sel_in_from_rbus,
        sel_in_from_emem,
        sel_in_immediate
    } dtph_to_inter_reg_sel_t;

    // select CONTROLL SIGNALS for INTERMEDIATE REGISTER
    typedef enum logic {
        sel_ctrl_from_controller,
        sel_ctrl_from_alu
    } dtph_inter_reg_ctrl_sel_t;

    // select INPUT of ALU
    typedef enum logic [2:0] {
        sel_to_alu_from_reg_file,
        sel_to_alu_immediate,
        sel_to_alu_scb_mask,
        sel_to_alu_p25519,
        sel_to_alu_p256
    } dtph_to_alu_sel_t;

    // select WRITE MODE of INTERMEDIATE REGISTER
    typedef enum logic [1:0] {
        irwm_32,
        irwm_256,
        irwm_512
    } intr_reg_write_mode_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // RECORD TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    // FLAGS WRITE ENABLES
    typedef struct packed {
        logic carry_we;
        logic zero_we;
    } flags_we_ret_t;

    // FLAG REGISTERS
    typedef struct packed {
        logic carry;
        logic zero;
    } flags_ret_t;

    // INTERMEDIATE REGISTER CONTROL SIGNALS
    typedef struct packed {
        intr_reg_write_mode_t   mode;   // write mode - 32, 256, 512 bit
        logic [8:0]             wws;    // write word select (8 words for 32 bit write mode), works also as write enable
        logic                   rws;    // read word select (lower 256 bits ('0') or upper 256 bits ('1'))
    } intr_reg_ctrl_ret_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // CONSTANTS
    ///////////////////////////////////////////////////////////////////////////////////////////

    localparam flags_ret_t C_CLEAR_FLAGS_OUT = '{
        default: '0
    };

    localparam flags_we_ret_t C_CLEAR_FLAGS_WE = '{
        default: '0
    };

    localparam intr_reg_ctrl_ret_t C_CLEAR_INTER_REG_CTRL = '{
        mode   : irwm_256,
        wws    : '0,
        rws    : 1'b0
    };

endpackage