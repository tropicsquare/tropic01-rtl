/**************************************************************************************************
* SPECT CONTROLLER package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  This package contains:
*      * Record type of control signals for units within controller
*      * Constants with default values of the record types
*
**************************************************************************************************/

package spect_ctrl_pkg;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // RECORD TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    // PROGRAM COUNTER CONTROL SIGNALS
    typedef struct packed {
        logic ie;           //increment enable
        logic pe;           //preload enable
    } spect_fsm_pc_ctrl_ret_t;

    // RAR STACK CONTROL SIGNALS
    typedef struct packed {
        logic push;
        logic pop;
    } spect_fsm_rar_stack_ctrl_ret_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // ENUM TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    typedef enum logic [1:0] {
        sel_kbus,
        sel_rbus,
        sel_emem
    } spect_fsm_to_dtph_data_sel;

    typedef enum logic [1:0] {
        mem_subs,
        emem_in,
        emem_out
    } spect_fsm_addr_space_t;

    typedef enum logic {
        from_register,
        from_inst
    } spect_fsm_addr_scr_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // CONSTANTS
    ///////////////////////////////////////////////////////////////////////////////////////////

    localparam spect_fsm_pc_ctrl_ret_t C_CLEAR_SPECT_FSM_PC_CTRL = '{
        default: '0
    };

    localparam spect_fsm_rar_stack_ctrl_ret_t C_CLEAR_SPECT_FSM_RAR_CTRL = '{
        default: '0
    };

endpackage