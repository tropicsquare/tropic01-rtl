/**************************************************************************************************
* SPECT - CONTROLLER
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  Controller of SPECT core. Consists of 4 components:
*      * Program Counter "spect_pc"
*          Its value determines address of current instruction.
*      * Return Address Register Stack (RAR Stack) "spect_rar_stack"
*          Is used to store and load return addresses when executing CALL resp. RET instructions.
*      * Instruction Decoder "spect_inst_dec"
*          Decodes and executes instructions, sets control signals for PC, RAR Stack, Datapath
*          and Memory Subsystem. Provides shared secret via handshake.
*      * Interrupt Handler
*          Raise interrupts if set in STATUS register and enabled in INT_ENA register.
*
*  This unit does not implement any additional logic.
*
**************************************************************************************************/

module spect_core_ctrl
    import spect_pkg::*;
    import spect_ctrl_pkg::*;
    import spect_dtph_pkg::*;
    import spect_alu_pkg::*;
    import spect_inst_parse_pkg::*;
#(
    parameter int G_RAR_DEPTH                   = 4,
    parameter int G_INST_RAM_ADDR_WIDTH         = C_INST_RAM_ADDR_WIDTH,
    parameter int G_INSTR_PARITY_CHECK_EN       = 0,  // 1 odd parity, 2 even parity, 0 no parity check
    parameter int G_EMEM_IN_DEPTH               = 16, // Max 64
    parameter int G_EMEM_OUT_DEPTH              = 16  // Max 64
) (
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               clk_sys,
    input   logic                               rst,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Instruction
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic [31:0]                        i_instruction,
    input   logic [G_INST_RAM_ADDR_WIDTH-1 : 0] i_start_addr,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Datapath Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   spect_dtph_state_ret_t              i_dtph_state,
    output  spect_fsm_dtph_ctrl_ret_t           o_dtph_ctrl,
    output  spect_fsm_flags_we_t                o_dtph_flags_we,
    output  spect_fsm_flags_prchg_en_t          o_dtph_flags_prchg_en,
    output  logic [11:0]                        o_dtph_immediate,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Memory Subsystem Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    output  logic                               o_memsub_read,
    output  logic                               o_memsub_write,
    output  logic                               o_memsub_inst_read,
    output  logic [G_INST_RAM_ADDR_WIDTH-1 : 0] o_inst_addr,
    output  logic [C_ADDR_WIDTH-1 : 0]          o_addr,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Reg. Map Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               i_status_done_r,
    input   logic                               i_status_err_r,
    input   logic                               i_int_ena_int_done_en_r,
    input   logic                               i_int_ena_int_err_en_r,

    output  logic                               o_status_done_hwset,
    output  logic                               o_status_err_hwset,
    output  logic                               o_status_idle_w,
    output  logic                               o_command_start_hwclr,
    input   logic                               i_command_start_r,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Interrupts
    ///////////////////////////////////////////////////////////////////////////////////////////
    output  logic                               o_int_done,
    output  logic                               o_int_err,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // External Handshake Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    // KBUS
    output  logic                               o_kbus_req,
    input   logic                               i_kbus_gnt,
    output  logic [3:0]                         o_kbus_opcode,
    output  logic [7:0]                         o_kbus_slot,
    output  logic [7:0]                         o_kbus_type,
    output  logic [7:0]                         o_kbus_offset,
    // RBUS
    output  logic                               o_rbus_req,
    input   logic                               i_rbus_gnt,
    output  logic                               o_rbus_fresh,
    // EMEM
    output  logic                               o_emem_req,
    input   logic                               i_emem_gnt,
    output  logic                               o_emem_write,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Other
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               scan_mode,
    input   logic                               bit_flip_error
);

    logic [G_INST_RAM_ADDR_WIDTH-1 : 0] newpc;
    logic [G_INST_RAM_ADDR_WIDTH-1 : 0] pc;
    spect_fsm_pc_ctrl_ret_t             pc_ctrl;

    logic [G_INST_RAM_ADDR_WIDTH-1 : 0] rar_stack_top;
    spect_fsm_rar_stack_ctrl_ret_t      rar_stack_ctrl;

    assign o_inst_addr = pc;

    // PROGRAM COUNTER
    spect_pc #(
        .G_PC_WIDTH                 (G_INST_RAM_ADDR_WIDTH  )
    ) program_counter_inst (
        .clk_sys                    (clk_sys                ),
        .rst                        (rst                    ),
        .i_newpc                    (newpc                  ),
        .o_pc                       (pc                     ),
        .i_pc_ctrl                  (pc_ctrl                )
    );

    // RAR STACK
    spect_rar_stack #(
        .G_RAR_DEPTH                (G_RAR_DEPTH            ),
        .G_RAR_WIDTH                (G_INST_RAM_ADDR_WIDTH  )
    ) return_address_stack_inst (
        .clk_sys                    (clk_sys                ),
        .rst                        (rst                    ),
        .i_rar_stack_ctrl           (rar_stack_ctrl         ),
        .i_rar_stack_val            (pc                     ),
        .o_rar_stack_top            (rar_stack_top          )
    );

    // INSTRUCTION DECODER
    spect_inst_dec #(
        .G_INST_RAM_ADDR_WIDTH      (G_INST_RAM_ADDR_WIDTH  ),
        .G_INSTR_PARITY_CHECK_EN    (G_INSTR_PARITY_CHECK_EN),
        .G_EMEM_IN_DEPTH            (G_EMEM_IN_DEPTH        ),
        .G_EMEM_OUT_DEPTH           (G_EMEM_OUT_DEPTH       )
    ) instruction_decoder_inst (
        .clk_sys                    (clk_sys                ),
        .rst                        (rst                    ),
        // Instruction
        .i_start_addr               (i_start_addr           ),
        .i_instruction              (i_instruction          ),
        // Datapath Interface
        .i_dtph_state               (i_dtph_state           ),
        .o_dtph_flags_we            (o_dtph_flags_we        ),
        .o_dtph_flags_prchg_en      (o_dtph_flags_prchg_en  ),
        .o_dtph_ctrl                (o_dtph_ctrl            ),
        .o_dtph_immediate           (o_dtph_immediate       ),
        // Memory Subsystem Interface
        .o_memsub_inst_read         (o_memsub_inst_read     ),
        .o_memsub_read              (o_memsub_read          ),
        .o_memsub_write             (o_memsub_write         ),
        // Program Counter Interface
        .o_newpc                    (newpc                  ),
        .o_pc_ctrl                  (pc_ctrl                ),
        // RAR Stack Interface
        .i_rar_stack_val            (rar_stack_top          ),
        .o_rar_stack_ctrl           (rar_stack_ctrl         ),
        // Reg. Map Interface
        .o_status_err_hwset         (o_status_err_hwset     ),
        .o_status_done_hwset        (o_status_done_hwset    ),
        .o_status_idle_w            (o_status_idle_w        ),
        .o_command_start_hwclr      (o_command_start_hwclr  ),
        .i_command_start_r          (i_command_start_r      ),
        // KBUS
        .o_kbus_req                 (o_kbus_req             ),
        .i_kbus_gnt                 (i_kbus_gnt             ),
        .o_kbus_opcode              (o_kbus_opcode          ),
        .o_kbus_slot                (o_kbus_slot            ),
        .o_kbus_type                (o_kbus_type            ),
        .o_kbus_offset              (o_kbus_offset          ),
        // RBUS
        .o_rbus_req                 (o_rbus_req             ),
        .i_rbus_gnt                 (i_rbus_gnt             ),
        .o_rbus_fresh               (o_rbus_fresh           ),
        // EMEM
        .i_emem_gnt                 (i_emem_gnt             ),
        .o_emem_req                 (o_emem_req             ),
        .o_emem_write               (o_emem_write           ),
        .o_addr                     (o_addr                 ),
        // Other
        .scan_mode                  (scan_mode              ),
        .bit_flip_error             (bit_flip_error         )
    );

    // INTERRUPT HANDLER
    spect_int_hndl interrupt_handler_inst (
        .i_status_done_r            (i_status_done_r        ),
        .i_status_err_r             (i_status_err_r         ),
        .i_int_ena_int_done_en_r    (i_int_ena_int_done_en_r),
        .i_int_ena_int_err_en_r     (i_int_ena_int_err_en_r ),
        .o_int_done                 (o_int_done             ),
        .o_int_err                  (o_int_err              )
    );

endmodule