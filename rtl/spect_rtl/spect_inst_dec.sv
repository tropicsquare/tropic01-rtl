/**************************************************************************************************
* SPECT - CONTROLLER - Instruction Decoder
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module spect_inst_dec
    import spect_pkg::*;
    import spect_ctrl_pkg::*;
    import spect_instruction_pkg::*;
    import spect_inst_parse_pkg::*;
    import spect_dtph_pkg::*;
    import spect_alu_pkg::*;
#(
    parameter int   G_INST_RAM_ADDR_WIDTH       = C_INST_RAM_ADDR_WIDTH,
    parameter int   G_INSTR_PARITY_CHECK_EN     = 0,    // 1 odd parity, 2 even parity, 0 no check
    parameter int   G_EMEM_IN_DEPTH             = 16,   // Max 64
    parameter int   G_EMEM_OUT_DEPTH            = 16    // Max 64
)(
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                                clk_sys,
    input  logic                                rst,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Instruction
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [G_INST_RAM_ADDR_WIDTH-1:0]    i_start_addr,
    input  instruction_t                        i_instruction,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Datapath Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  spect_dtph_state_ret_t               i_dtph_state,
    output spect_fsm_dtph_ctrl_ret_t            o_dtph_ctrl,
    output spect_fsm_flags_we_t                 o_dtph_flags_we,
    output spect_fsm_flags_prchg_en_t           o_dtph_flags_prchg_en,
    output logic [11:0]                         o_dtph_immediate,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Memory Subsystem Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    output logic                                o_memsub_inst_read,
    output logic                                o_memsub_read,
    output logic                                o_memsub_write,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Program Counter Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    output logic [G_INST_RAM_ADDR_WIDTH-1:0]    o_newpc,
    output spect_fsm_pc_ctrl_ret_t              o_pc_ctrl,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // RAR Stack Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [G_INST_RAM_ADDR_WIDTH-1:0]    i_rar_stack_val,
    output spect_fsm_rar_stack_ctrl_ret_t       o_rar_stack_ctrl,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Reg. Map Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    output logic                                o_status_err_hwset,
    output logic                                o_status_done_hwset,
    output logic                                o_status_idle_w,
    output logic                                o_command_start_hwclr,
    input  logic                                i_command_start_r,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // External Handshake Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    // KBUS
    output logic                                o_kbus_req,
    input  logic                                i_kbus_gnt,
    output logic [3:0]                          o_kbus_opcode,
    output logic [7:0]                          o_kbus_slot,
    output logic [7:0]                          o_kbus_type,
    output logic [7:0]                          o_kbus_offset,
    // RBUS
    output logic                                o_rbus_req,
    input  logic                                i_rbus_gnt,
    output logic                                o_rbus_fresh,
    // EMEM
    output logic                                o_emem_req,
    input  logic                                i_emem_gnt,
    output logic                                o_emem_write,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Other
    ///////////////////////////////////////////////////////////////////////////////////////////
    output logic [C_ADDR_WIDTH-1:0]             o_addr, // common for emem and memsub
    input  logic                                scan_mode,
    input  logic                                bit_flip_error
);

    // Instruction signals
    instruction_t                           r_instr;
    logic                                   s_instr_en;
    logic                                   instr_parity;
    logic                                   s_jump;
    alu_op_t                                alu_op;

    inst_code_t                             inst_code;
    logic [4:0]                             inst_op_1;
    logic [4:0]                             inst_op_2;
    logic [4:0]                             inst_op_3;
    logic [11:0]                            inst_immediate;
    logic [15:0]                            inst_mem_addr;
    logic [15:0]                            inst_newpc_wide;
    logic [G_INST_RAM_ADDR_WIDTH-1 : 0]     inst_newpc;

    logic [1:0]                             to_add;
    logic [4:0]                             to_add_op;
    logic [4:0]                             from_op_adder;

    // States
    typedef enum logic [5:0] {
        st_inst_dec_idle,
        st_inst_dec_start,
        // === instruction cycle ===
        // instruction fetch
        st_inst_dec_inst_read,
        st_inst_dec_fetch,
        // decode of instruction code
        st_inst_dec_decode,
        // fetching operands to alu
        st_inst_dec_fetch_op2,
        st_inst_dec_to_alu_a,
        st_inst_dec_to_alu_b_imd,
        st_inst_dec_to_alu_a_and_fetch_op3,
        st_inst_dec_to_alu_b,
        st_inst_dec_to_alu_b_m_p25519,
        st_inst_dec_to_alu_b_m_p256,
        st_inst_dec_to_alu_b_and_fetch_r31,
        st_inst_dec_to_alu_b_scb_and_fetch_r31,
        st_inst_dec_to_alu_m,
        st_inst_dec_to_alu_a_and_fetch_op2p1,
        st_inst_dec_to_alu_b_and_fetch_op2p2,
        st_inst_dec_to_alu_m_and_fetch_op2p3,
        st_inst_dec_to_alu_h,
        // alu is operating
        st_inst_dec_start_alu,
        st_inst_dec_wait_on_alu,
        // fetching to intr reg
        st_inst_dec_to_intr_low,
        st_inst_dec_to_intr_high,
        st_inst_dec_fetch_to_low_imd,
        // store load, kbus
        st_inst_dec_to_kbus_slot,
        st_inst_dec_to_addr_reg,
        st_inst_dec_memspace_decode,
        // loading data from memory subsystem
        st_inst_dec_load_fetch_data,
        st_inst_dec_load_store_data,
        // emem read
        st_inst_dec_emem_read,
        st_inst_dec_load_emem_word,
        st_inst_dec_stop_emem_read,
        // emem write
        st_inst_dec_emem_write,
        st_inst_dec_emem_write_drop,
        st_inst_dec_emem_write_next,
        st_inst_dec_emem_write_check_addr,
        // kbus read
        st_inst_dec_kbus_read,
        st_inst_dec_load_kbus_word,
        st_inst_dec_stop_kbus_read,
        // kbus write
        st_inst_dec_kbus_write_prchg,
        st_inst_dec_kbus_write,
        st_inst_dec_kbus_write_drop,
        st_inst_dec_kbus_write_next,
        // kbus opcode
        st_inst_dec_kbus_opcode,
        st_inst_dec_kbus_opcode_drop,
        // rng request
        st_inst_dec_rbus_read_fresh,
        st_inst_dec_rbus_read_word,
        st_inst_dec_load_rbus_word,
        st_inst_dec_rbus_drop,
        // swap op2 precharge
        st_inst_dec_swap_op2_precharge_high,
        st_inst_dec_swap_op2_precharge_low,
        // strore to reg file
        st_inst_dec_store_low_to_op1,
        st_inst_dec_store_low_to_op2,
        st_inst_dec_store_high_to_op1,
        st_inst_dec_store_high_to_op2,
        st_inst_dec_store_high_to_op1p1,
        st_inst_dec_fetch_op1,
        st_inst_dec_store_to_mem_subs_op1,
        // jumps
        st_inst_dec_rar_push_and_new_pc,
        st_inst_dec_rar_pop_to_pc,
        st_inst_dec_new_pc,
        // end of program
        st_inst_dec_end,
        // error
        st_inst_dec_err
    } state_t;

    state_t                                 curr_state;
    state_t                                 next_state;

    // Memory signals and addressing
    logic [2:0]                             d_word_cnt;
    logic [2:0]                             r_word_cnt;
    logic                                   s_word_cnt_en;
    logic                                   r_word_cnt_rst;
    logic                                   s_word_cnt_rst;
    logic                                   s_word_cnt_0;
    logic                                   s_word_cnt_7;

    logic [C_ADDR_WIDTH-1 : 0]              d_addr;
    logic [C_ADDR_WIDTH-1 : 0]              r_addr;
    logic                                   s_addr_cnt_en;
    logic                                   s_addr_en;

    logic [C_ADDR_WIDTH-1 : 0]              mem_addr;
    spect_fsm_addr_scr_t                    mem_addr_src;
    spect_fsm_addr_space_t                  mem_space;

    // KBUS signals
    logic                                   d_kbus_req;
    logic [3:0]                             d_kbus_opcode;
    logic [7:0]                             d_kbus_slot;
    logic [7:0]                             d_kbus_type;
    logic [7:0]                             d_kbus_offset;
    logic                                   r_kbus_req;
    logic [3:0]                             r_kbus_opcode;
    logic [7:0]                             r_kbus_slot;
    logic [7:0]                             r_kbus_type;
    logic [7:0]                             r_kbus_offset;
    logic                                   s_kbus_en;
    logic                                   s_kbus_offset_en;
    logic                                   s_kbus_slot_en;

    // RBUS signals
    logic                                   r_rbus_req;
    logic                                   r_rbus_fresh;
    logic                                   d_rbus_req;
    logic                                   d_rbus_fresh;
    logic                                   s_rbus_en;

    // EMEM signals
    logic                                   d_emem_req;
    logic                                   d_emem_write;
    logic                                   r_emem_req;
    logic                                   r_emem_write;
    logic                                   s_emem_en;



    // Register Map signals
    logic                                   status_hwset_en;

    logic                                   r_status_idle;
    logic                                   status_idle_set;
    logic                                   status_idle_clr;

    logic                                   r_status_idle_delay;

    logic                                   r_status_done;
    logic                                   status_done_set;
    logic                                   status_done_clr;

    logic                                   r_status_err;
    logic                                   status_err_set;
    logic                                   status_err_clr;

    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Instruction Register ///////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin : instr_reg_proc
        if (rst) begin
            r_instr <= '0;
        end
        else if (s_instr_en) begin
            r_instr <= i_instruction;
        end
    end

    // Instruction Parsing
    always_comb begin : instr_parse_proc
        inst_immediate      = instruction_num(r_instr);
        inst_code           = instruction_code(r_instr);
        inst_op_1           = instruction_op1(r_instr);
        inst_op_2           = instruction_op2(r_instr);
        inst_op_3           = instruction_op3(r_instr);
        inst_mem_addr       = instruction_mem_addr(r_instr);
        inst_newpc_wide     = instruction_newpc(r_instr);
        inst_newpc          = inst_newpc_wide[G_INST_RAM_ADDR_WIDTH-1 : 0];
    end

    assign o_dtph_immediate = inst_immediate;

    // Instruction Parity Check ///////////////////////////////////////////////////////////////
    // Using generate-if for G_INSTR_PARITY_CHECK_EN
    if (G_INSTR_PARITY_CHECK_EN == 1) begin : parity_check_1_odd
        always_comb begin : inst_parity_check
            // Odd parity: XOR sum of all bits, then XOR with '1'
            instr_parity = (^r_instr) ^ 1'b1;
        end
    end
    else if (G_INSTR_PARITY_CHECK_EN == 2) begin : parity_check_2_even
        always_comb begin : inst_parity_check
            // Even parity: XOR sum of all bits (XOR with '0' is redundant)
            instr_parity = ^r_instr;
        end
    end
    else if (G_INSTR_PARITY_CHECK_EN == 0) begin : parity_check_0_none
        assign instr_parity = 1'b0;
    end
    else begin
        $error("Invalid value of G_INSTR_PARITY_CHECK_EN!");
    end

    // STATUS Registers and outputs ///////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin : status_idle_reg_proc
        if (rst) begin
            r_status_idle <= 1'b1;
        end
        else begin
            if (status_idle_set) begin
                r_status_idle <= 1'b1;
            end
            else if (status_idle_clr) begin
                r_status_idle <= 1'b0;
            end
        end
    end

    always_ff @(posedge clk_sys or posedge rst) begin : status_idle_delay_reg_proc
        if (rst) begin
            r_status_idle_delay <= 1'b0;
        end
        else begin
            r_status_idle_delay <= r_status_idle;
        end
    end

    always_ff @(posedge clk_sys or posedge rst) begin : status_done_reg_proc
        if (rst) begin
            r_status_done <= 1'b0;
        end
        else begin
            if (status_done_set) begin
                r_status_done <= 1'b1;
            end
            else if (status_done_clr) begin
                r_status_done <= 1'b0;
            end
        end
    end

    always_ff @(posedge clk_sys or posedge rst) begin : status_err_reg_proc
        if (rst) begin
            r_status_err <= 1'b0;
        end
        else begin
            if (status_err_set) begin
                r_status_err <= 1'b1;
            end
            else if (status_err_clr) begin
                r_status_err <= 1'b0;
            end
        end
    end

    assign status_hwset_en      = r_status_idle & ~r_status_idle_delay;
    assign o_status_idle_w      = r_status_idle;
    assign o_status_done_hwset  = r_status_done & status_hwset_en;
    assign o_status_err_hwset   = r_status_err & status_hwset_en;

    // KBUS Output Register ///////////////////////////////////////////////////////////////////
    assign d_kbus_type = {4'b0000, inst_immediate[11:8]};

    assign d_kbus_offset = s_kbus_offset_en ?
                           {inst_immediate[2:0], r_word_cnt, 2'b00} :
                           '0;

    assign d_kbus_slot = i_dtph_state.from_regfile[7:0];

    assign d_kbus_opcode = (inst_code == C_INST_STK) ? C_KBUS_WRITE :
                           (inst_code == C_INST_LDK) ? C_KBUS_READ :
                           (inst_code == C_INST_KBO) ? inst_immediate[3:0] :
                           '0;


    always_ff @(posedge clk_sys or posedge rst) begin : kbus_out_signals_reg
        if (rst) begin
            r_kbus_req      <= 1'b0;
            r_kbus_opcode   <= '0;
            r_kbus_slot     <= '0;
            r_kbus_type     <= '0;
            r_kbus_offset   <= '0;
        end else begin
            if (s_kbus_en) begin
                r_kbus_req      <= d_kbus_req;
                r_kbus_opcode   <= d_kbus_opcode;
                r_kbus_type     <= d_kbus_type;
                r_kbus_offset   <= d_kbus_offset;
            end
            if (s_kbus_slot_en) begin
                r_kbus_slot     <= d_kbus_slot;
            end
        end
    end

    assign o_kbus_req      = r_kbus_req;
    assign o_kbus_opcode   = r_kbus_opcode;
    assign o_kbus_slot     = r_kbus_slot;
    assign o_kbus_type     = r_kbus_type;
    assign o_kbus_offset   = r_kbus_offset;

    // RBUS Output Register ///////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin : rbus_out_signals_reg
        if (rst) begin
            r_rbus_req   <= 1'b0;
            r_rbus_fresh <= 1'b0;
        end
        else if (s_rbus_en) begin
            r_rbus_req   <= d_rbus_req;
            r_rbus_fresh <= d_rbus_fresh;
        end
    end

    assign o_rbus_req      = r_rbus_req;
    assign o_rbus_fresh    = r_rbus_fresh;

    // EMEM Output Register ///////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin : emem_out_signals_reg
        if (rst) begin
            r_emem_req      <= 1'b0;
            r_emem_write    <= 1'b0;
        end
        else if (s_emem_en) begin
            r_emem_req      <= d_emem_req;
            r_emem_write    <= d_emem_write;
        end
    end

    assign o_emem_req      = r_emem_req;
    assign o_emem_write    = r_emem_write;

    // Word Counter ///////////////////////////////////////////////////////////////////////////
    assign d_word_cnt = r_word_cnt + 1;

    always_ff @(posedge clk_sys or posedge r_word_cnt_rst) begin : word_counter_proc
        if (r_word_cnt_rst) begin
            r_word_cnt <= '0;
        end
        else if (s_word_cnt_en) begin
            r_word_cnt <= d_word_cnt;
        end
    end

    rst_reg word_cnt_rst_reg_inst (
        .clk    (clk_sys),
        .rst    (rst),
        .tst_en (scan_mode),
        .d      (s_word_cnt_rst),
        .q      (r_word_cnt_rst)
    );

    assign s_word_cnt_0 = (r_word_cnt == 3'b000) ? 1'b1 : 1'b0;
    assign s_word_cnt_7 = (r_word_cnt == 3'b111) ? 1'b1 : 1'b0;

    // Address register ///////////////////////////////////////////////////////////////////////
    // Select source of address - instruction or register
    assign mem_addr_src = ((inst_code == C_INST_LDR) || (inst_code == C_INST_STR))
                            ? from_register
                            : from_inst;

    // Assign address - from instruction or register
    assign mem_addr = (mem_addr_src == from_inst) ? inst_mem_addr : i_dtph_state.from_regfile[15:0];

    // Add offset of the current 32 bit word to address from instruction.
    assign d_addr = s_addr_cnt_en ? (r_addr + 4) : mem_addr;

    always_ff @(posedge clk_sys or posedge rst) begin : addr_reg_proc
        if (rst) begin
            r_addr <= '0;
        end
        else if (s_addr_en) begin
            r_addr <= d_addr;
        end
    end

    assign o_addr = r_addr;

    // Determine memory space for LD, ST, LDR, STR instruction
    always_comb begin : mem_space_decode_proc
        if ((r_addr[15:8] == {C_EMEM_IN_ADDR, 4'h0}) && (r_addr[7:2] < G_EMEM_IN_DEPTH)) begin
            mem_space = emem_in;
        end
        else if ((r_addr[15:8] == {C_EMEM_OUT_ADDR, 4'h0}) && (r_addr[7:2] < G_EMEM_OUT_DEPTH)) begin
            mem_space = emem_out;
        end
        else begin
            mem_space = mem_subs;
        end
    end

    // State Register /////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin : state_reg_proc
        if (rst) begin
            curr_state <= st_inst_dec_idle;
        end else begin
            curr_state <= next_state;
        end
    end

    // logic which determines if program jumps
    always_comb begin : inst_jump_decode_proc
        unique case (inst_code)
            // Carry
            C_INST_BRC:   s_jump =  i_dtph_state.flag_c;
            C_INST_BRNC:  s_jump = ~i_dtph_state.flag_c;
            // Zero
            C_INST_BRZ:   s_jump =  i_dtph_state.flag_z;
            C_INST_BRNZ:  s_jump = ~i_dtph_state.flag_z;
            // KBUS Error
            C_INST_BRE:   s_jump =  i_dtph_state.flag_e;
            C_INST_BRNE:  s_jump = ~i_dtph_state.flag_e;
            // Unconditional
            C_INST_JMP,
            C_INST_CALL,
            C_INST_RET:   s_jump = 1'b1;
            // No jump instruction
            default:      s_jump = 1'b0;
        endcase
    end

    // Flags Write and Precharge Logic ////////////////////////////////////////////////////////
    always_comb begin : flag_z_we_decode_proc // Instruction modifyes Zero flag
        if (is_flag_z_inst(inst_code)) begin
            case (curr_state)
                st_inst_dec_decode : begin // Precharge
                    o_dtph_flags_prchg_en.z_en  = 1'b1;
                    o_dtph_flags_we.z_we        = 1'b0;
                end
                st_inst_dec_wait_on_alu : begin // Modify
                    o_dtph_flags_prchg_en.z_en  = 1'b0;
                    o_dtph_flags_we.z_we        = 1'b1;
                end
                default: begin // Hold
                    o_dtph_flags_prchg_en.z_en  = 1'b0;
                    o_dtph_flags_we.z_we        = 1'b0;
                end
            endcase
        end
        else begin
            o_dtph_flags_prchg_en.z_en      = 1'b0;
            o_dtph_flags_we.z_we            = 1'b0;
        end
    end

    always_comb begin : flag_c_we_decode_proc
        if (is_flag_c_inst(inst_code)) begin // Instruction modifyes Carry flag
            case (curr_state)
                st_inst_dec_decode : begin // Precharge
                    o_dtph_flags_prchg_en.c_en  = 1'b1;
                    o_dtph_flags_we.c_we        = 1'b0;
                end
                st_inst_dec_wait_on_alu : begin // Modify
                    o_dtph_flags_prchg_en.c_en  = 1'b0;
                    o_dtph_flags_we.c_we        = 1'b1;
                end
                default: begin // Hold
                    o_dtph_flags_prchg_en.c_en  = 1'b0;
                    o_dtph_flags_we.c_we        = 1'b0;
                end
            endcase
        end
        else begin
            o_dtph_flags_prchg_en.c_en      = 1'b0;
            o_dtph_flags_we.c_we            = 1'b0;
        end
    end

    always_comb begin : flag_e_we_decode_proc // Instruction modifyes Error flag
        if (is_flag_e_inst(inst_code)) begin
            if (curr_state == st_inst_dec_decode) begin // Precharge
                o_dtph_flags_prchg_en.e_en      = 1'b1;
                o_dtph_flags_we.e_we            = 1'b0;
            end
            else if (i_kbus_gnt && r_kbus_req) begin // Modify
                o_dtph_flags_prchg_en.e_en      = 1'b0;
                o_dtph_flags_we.e_we            = 1'b1;
            end
            else begin // Hold
                o_dtph_flags_prchg_en.e_en      = 1'b0;
                o_dtph_flags_we.e_we            = 1'b0;
            end
        end
        else begin
            o_dtph_flags_prchg_en.e_en          = 1'b0;
            o_dtph_flags_we.e_we                = 1'b0;
        end
    end

    // Next State Logic ///////////////////////////////////////////////////////////////////////
    always_comb begin : fsm_transition_proc
        next_state = curr_state; // Default to staying in the current state

        case (curr_state)
            st_inst_dec_idle : begin
                if (i_command_start_r) begin
                    next_state = st_inst_dec_start;
                end
            end

            st_inst_dec_start : begin
                next_state = st_inst_dec_inst_read;
            end

            // Program loop ///////////////////////////////////////////////////////////////////
            st_inst_dec_inst_read : begin
                next_state = st_inst_dec_fetch;
            end

            st_inst_dec_fetch : begin
                next_state = st_inst_dec_decode;
            end

            // DECODES THE INSTRUCTION CODE (TYPE, OPCODE, FUNC)
            st_inst_dec_decode : begin
                case (inst_code)
                    C_INST_NOP : begin
                        next_state = st_inst_dec_inst_read;
                    end

                    C_INST_ADD,      C_INST_SUB,     C_INST_CMP,
                    C_INST_ADDI,     C_INST_SUBI,    C_INST_CMPI,
                    C_INST_AND,      C_INST_OR,      C_INST_XOR, C_INST_NOT,
                    C_INST_ANDI,     C_INST_ORI,     C_INST_XORI,
                    C_INST_LSL,      C_INST_LSR,
                    C_INST_ROL,      C_INST_ROR,
                    C_INST_ROL8,     C_INST_ROR8,
                    C_INST_ROLIN,    C_INST_RORIN,
                    C_INST_SCB,      C_INST_SWE,
                    C_INST_ADDP,     C_INST_SUBP,    C_INST_MULP, C_INST_REDP,
                    C_INST_SBIT,     C_INST_CBIT,
                    C_INST_MUL25519, C_INST_MUL256,  C_INST_HASH,
                    C_INST_TMAC_IT,  C_INST_TMAC_IS, C_INST_TMAC_UP,
                    C_INST_MOV,      C_INST_CSWAP,   C_INST_ZSWAP,
                    C_INST_LDK,      C_INST_STK,     C_INST_KBO,
                    C_INST_LDR,      C_INST_STR : begin
                        next_state = st_inst_dec_fetch_op2;
                    end

                    C_INST_HASH_IT, C_INST_TMAC_RD : begin
                        next_state = st_inst_dec_start_alu;
                    end

                    C_INST_MOVI : begin
                        next_state = st_inst_dec_fetch_to_low_imd;
                    end

                    C_INST_LD, C_INST_ST : begin
                        next_state = st_inst_dec_to_addr_reg;
                    end

                    C_INST_CALL : begin
                        next_state = st_inst_dec_rar_push_and_new_pc;
                    end

                    C_INST_RET : begin
                        next_state = st_inst_dec_rar_pop_to_pc;
                    end

                    C_INST_BRZ, C_INST_BRNZ,
                    C_INST_BRC, C_INST_BRNC,
                    C_INST_BRE, C_INST_BRNE,
                    C_INST_JMP : begin
                        next_state = st_inst_dec_new_pc;
                    end

                    C_INST_GRV : begin
                        next_state = st_inst_dec_rbus_read_fresh;
                    end

                    C_INST_END : begin
                        next_state = st_inst_dec_end;
                    end

                    default : begin // Unknown instruction code...
                        next_state = st_inst_dec_err;
                    end
                endcase
            end

            // Fetch operands, distribute data /////////////////////////////////
            st_inst_dec_fetch_op2 : begin
                case (inst_code)
                    C_INST_ADD,      C_INST_SUB,    C_INST_CMP,
                    C_INST_AND,      C_INST_OR,     C_INST_XOR,
                    C_INST_ADDP,     C_INST_SUBP,   C_INST_MULP, C_INST_REDP,
                    C_INST_MUL25519, C_INST_MUL256, C_INST_SCB,
                    C_INST_SBIT,     C_INST_CBIT,
                    C_INST_ROLIN,    C_INST_RORIN : begin
                        next_state = st_inst_dec_to_alu_a_and_fetch_op3;
                    end

                    C_INST_ADDI, C_INST_SUBI, C_INST_CMPI,
                    C_INST_ANDI, C_INST_ORI,  C_INST_XORI,
                    C_INST_TMAC_IS : begin
                        next_state = st_inst_dec_to_alu_a;
                    end

                    C_INST_LSL,  C_INST_LSR,
                    C_INST_ROL,  C_INST_ROR,
                    C_INST_ROL8, C_INST_ROR8,
                    C_INST_SWE,  C_INST_NOT,
                    C_INST_TMAC_UP : begin
                        next_state = st_inst_dec_to_alu_a;
                    end

                    C_INST_HASH, C_INST_TMAC_IT : begin
                        next_state = st_inst_dec_to_alu_a_and_fetch_op2p1;
                    end

                    C_INST_CSWAP, C_INST_ZSWAP, C_INST_MOV : begin
                        next_state = st_inst_dec_to_intr_low;
                    end

                    C_INST_LDK, C_INST_STK, C_INST_KBO : begin
                        next_state = st_inst_dec_to_kbus_slot;
                    end

                    C_INST_LDR, C_INST_STR : begin
                        next_state = st_inst_dec_to_addr_reg;
                    end

                    default : begin
                        // This code is unreachable, unless glitching the inst_code value!
                        next_state = st_inst_dec_err;
                    end
                endcase
            end

            st_inst_dec_to_alu_a : begin
                case (inst_code)
                    C_INST_ADDI, C_INST_SUBI, C_INST_CMPI,
                    C_INST_ANDI, C_INST_ORI,  C_INST_XORI,
                    C_INST_TMAC_IS : begin
                        next_state = st_inst_dec_to_alu_b_imd;
                    end

                    C_INST_LSL,  C_INST_LSR,
                    C_INST_ROL,  C_INST_ROR,
                    C_INST_ROL8, C_INST_ROR8,
                    C_INST_SWE,  C_INST_NOT,
                    C_INST_TMAC_UP : begin
                        next_state = st_inst_dec_start_alu;
                    end

                    default : begin
                        // This code is unreachable, unless glitching the inst_code value!
                        next_state = st_inst_dec_err;
                    end
                endcase
            end

            st_inst_dec_to_alu_a_and_fetch_op3 : begin
                case (inst_code)
                    C_INST_ADD,   C_INST_SUB, C_INST_CMP,
                    C_INST_AND,   C_INST_OR,  C_INST_XOR,
                    C_INST_SBIT,  C_INST_CBIT,
                    C_INST_ROLIN, C_INST_RORIN : begin
                        next_state = st_inst_dec_to_alu_b;
                    end

                    C_INST_ADDP, C_INST_SUBP,
                    C_INST_MULP, C_INST_REDP : begin
                        next_state = st_inst_dec_to_alu_b_and_fetch_r31;
                    end

                    C_INST_SCB : begin
                        next_state = st_inst_dec_to_alu_b_scb_and_fetch_r31;
                    end

                    C_INST_MUL25519 : begin
                        next_state = st_inst_dec_to_alu_b_m_p25519;
                    end

                    C_INST_MUL256 : begin
                        next_state = st_inst_dec_to_alu_b_m_p256;
                    end

                    default : begin
                        // This code is unreachable, unless glitching the inst_code value!
                        next_state = st_inst_dec_err;
                    end
                endcase
            end

            st_inst_dec_to_kbus_slot : begin
                case (inst_code)
                    C_INST_LDK : begin
                        next_state = st_inst_dec_kbus_read;
                    end

                    C_INST_STK : begin
                        next_state = st_inst_dec_fetch_op1;
                    end

                    C_INST_KBO : begin
                        next_state = st_inst_dec_kbus_opcode;
                    end

                    default : begin
                        // This code is unreachable, unless glitching the inst_code value!
                        next_state = st_inst_dec_err;
                    end
                endcase
            end

            st_inst_dec_to_addr_reg : begin
                case (inst_code)
                    C_INST_ST, C_INST_STR : begin
                        next_state = st_inst_dec_fetch_op1;
                    end

                    C_INST_LD, C_INST_LDR : begin
                        next_state = st_inst_dec_memspace_decode;
                    end

                    default : begin
                        // This code is unreachable, unless glitching the inst_code value!
                        next_state = st_inst_dec_err;
                    end
                endcase
            end

            st_inst_dec_to_alu_b : begin
                next_state = st_inst_dec_start_alu;
            end

            st_inst_dec_to_alu_b_m_p25519 : begin
                next_state = st_inst_dec_start_alu;
            end

            st_inst_dec_to_alu_b_m_p256 : begin
                next_state = st_inst_dec_start_alu;
            end

            st_inst_dec_to_alu_b_and_fetch_r31 : begin
                next_state = st_inst_dec_to_alu_m;
            end

            st_inst_dec_to_alu_b_scb_and_fetch_r31 : begin
                next_state = st_inst_dec_to_alu_m;
            end

            st_inst_dec_to_alu_m : begin
                next_state = st_inst_dec_start_alu;
            end

            st_inst_dec_to_alu_a_and_fetch_op2p1 : begin
                next_state = st_inst_dec_to_alu_b_and_fetch_op2p2;
            end

            st_inst_dec_to_alu_b_and_fetch_op2p2 : begin
                next_state = st_inst_dec_to_alu_m_and_fetch_op2p3;
            end

            st_inst_dec_to_alu_m_and_fetch_op2p3 : begin
                next_state = st_inst_dec_to_alu_h;
            end

            st_inst_dec_to_alu_h : begin
                next_state = st_inst_dec_start_alu;
            end

            st_inst_dec_to_alu_b_imd : begin
                next_state = st_inst_dec_start_alu;
            end

            // ALU Operation ///////////////////////////////////////////////////
            st_inst_dec_start_alu : begin
                next_state = st_inst_dec_wait_on_alu;
            end

            st_inst_dec_wait_on_alu : begin
                if (i_dtph_state.alu_done) begin
                    case (inst_code)
                        C_INST_CMP,     C_INST_CMPI,    C_INST_HASH_IT,
                        C_INST_TMAC_IT, C_INST_TMAC_IS, C_INST_TMAC_UP : begin
                            next_state = st_inst_dec_inst_read;
                        end

                        default : begin
                            next_state = st_inst_dec_store_low_to_op1;
                        end
                    endcase
                end
            end

            st_inst_dec_to_intr_low : begin
                case (inst_code)
                    C_INST_CSWAP, C_INST_ZSWAP : begin
                        next_state = st_inst_dec_fetch_op1;
                    end

                    default : begin
                        next_state = st_inst_dec_store_low_to_op1;
                    end
                endcase
            end

            st_inst_dec_fetch_op1 : begin
                case (inst_code)
                    C_INST_ST, C_INST_STR : begin
                        next_state = st_inst_dec_memspace_decode;
                    end
                    C_INST_STK : begin
                        next_state = st_inst_dec_kbus_write_prchg;
                    end
                    default : begin
                        next_state = st_inst_dec_to_intr_high;
                    end
                endcase
            end

            st_inst_dec_to_intr_high : begin
                if ((inst_code == C_INST_CSWAP && i_dtph_state.flag_c == 1'b1) ||
                    (inst_code == C_INST_ZSWAP && i_dtph_state.flag_z == 1'b1)) begin
                    next_state = st_inst_dec_store_low_to_op1;
                end
                else begin
                    next_state = st_inst_dec_store_high_to_op1;
                end
            end

            st_inst_dec_fetch_to_low_imd : begin
                next_state = st_inst_dec_store_low_to_op1;
            end

            // Decode memory space /////////////////////////////////////////////
            st_inst_dec_memspace_decode : begin
                case (inst_code)
                    C_INST_LD, C_INST_LDR : begin // Load
                        if (mem_space == emem_in) begin
                            next_state = st_inst_dec_emem_read;
                        end
                        else begin
                            next_state = st_inst_dec_load_fetch_data;
                        end
                    end

                    C_INST_ST, C_INST_STR : begin // Store
                        if (mem_space == emem_out) begin
                            next_state = st_inst_dec_emem_write;
                        end
                        else begin
                            next_state = st_inst_dec_store_to_mem_subs_op1;
                        end
                    end

                    default : begin
                        // This code is unreachable, unless glitching the inst_code value!
                        next_state = st_inst_dec_err;
                    end
                endcase
            end

            // LOADING DATA FROM MEMORY SUBSYSTEM //////////////////////////////
            st_inst_dec_load_fetch_data : begin
                next_state = st_inst_dec_load_store_data;
            end

            st_inst_dec_load_store_data : begin
                if (s_word_cnt_7) begin
                    next_state = st_inst_dec_store_low_to_op1;
                end
                else begin
                    next_state = st_inst_dec_load_fetch_data;
                end
            end

            // EMEM_READ ///////////////////////////////////////////////////////
            st_inst_dec_emem_read : begin
                if (i_emem_gnt == 1'b1) begin
                    next_state = st_inst_dec_load_emem_word;
                end
            end

            st_inst_dec_load_emem_word : begin
                next_state = st_inst_dec_stop_emem_read;
            end

            st_inst_dec_stop_emem_read : begin
                if (i_emem_gnt == 1'b0) begin
                    if (s_word_cnt_0) begin
                        next_state = st_inst_dec_store_low_to_op1;
                    end
                    else if (mem_space != emem_in) begin
                        next_state = st_inst_dec_load_fetch_data;
                    end
                    else begin
                        next_state = st_inst_dec_emem_read;
                    end
                end
            end

            // EMEM WRITE //////////////////////////////////////////////////////
            st_inst_dec_emem_write : begin
                if (i_emem_gnt == 1'b1) begin
                    next_state = st_inst_dec_emem_write_drop;
                end
            end

            st_inst_dec_emem_write_drop : begin
                if (i_emem_gnt == 1'b0) begin
                    if (s_word_cnt_7) begin
                        next_state = st_inst_dec_inst_read;
                    end
                    else begin
                        next_state = st_inst_dec_emem_write_next;
                    end
                end
            end

            st_inst_dec_emem_write_next : begin
                next_state = st_inst_dec_emem_write_check_addr;
            end

            st_inst_dec_emem_write_check_addr : begin
                if (mem_space != emem_out) begin
                    next_state = st_inst_dec_inst_read;
                end
                else begin
                    next_state = st_inst_dec_emem_write;
                end
            end

            // KBUS READ ///////////////////////////////////////////////////////
            st_inst_dec_kbus_read : begin
                if (i_kbus_gnt == 1'b1) begin
                    next_state = st_inst_dec_load_kbus_word;
                end
            end

            st_inst_dec_load_kbus_word : begin
                next_state = st_inst_dec_stop_kbus_read;
            end

            st_inst_dec_stop_kbus_read : begin
                if (i_kbus_gnt == 1'b0) begin
                    if (i_dtph_state.flag_e) begin
                        next_state = st_inst_dec_inst_read;
                    end
                    else if (s_word_cnt_0) begin
                        next_state = st_inst_dec_store_low_to_op1;
                    end
                    else begin
                        next_state = st_inst_dec_kbus_read;
                    end
                end
            end

            // KBUS WRITE //////////////////////////////////////////////////////
            st_inst_dec_kbus_write_prchg : begin
                next_state = st_inst_dec_kbus_write;
            end

            st_inst_dec_kbus_write : begin
                if (i_kbus_gnt == 1'b1) begin
                    next_state = st_inst_dec_kbus_write_drop;
                end
            end

            st_inst_dec_kbus_write_drop : begin
                if (i_kbus_gnt == 1'b0) begin
                    if (s_word_cnt_7 | i_dtph_state.flag_e) begin
                        next_state = st_inst_dec_inst_read;
                    end
                    else begin
                        next_state = st_inst_dec_kbus_write_next;
                    end
                end
            end

            st_inst_dec_kbus_write_next : begin
                next_state = st_inst_dec_kbus_write_prchg;
            end

            // KBUS Opcode /////////////////////////////////////////////////////
            st_inst_dec_kbus_opcode : begin
                if (i_kbus_gnt == 1'b1) begin
                    next_state = st_inst_dec_kbus_opcode_drop;
                end
            end

            st_inst_dec_kbus_opcode_drop : begin
                if (i_kbus_gnt == 1'b0) begin
                    next_state = st_inst_dec_inst_read;
                end
            end

            // RBUS READ ///////////////////////////////////////////////////////
            st_inst_dec_rbus_read_fresh : begin
                if (i_rbus_gnt == 1'b1) begin
                    next_state = st_inst_dec_load_rbus_word;
                end
            end

            st_inst_dec_rbus_read_word : begin
                if (i_rbus_gnt == 1'b1) begin
                    next_state = st_inst_dec_load_rbus_word;
                end
            end

            st_inst_dec_load_rbus_word : begin
                next_state = st_inst_dec_rbus_drop;
            end

            st_inst_dec_rbus_drop : begin
                if (i_rbus_gnt == 1'b0) begin
                    if (s_word_cnt_0) begin
                        next_state = st_inst_dec_store_low_to_op1;
                    end
                    else begin
                        next_state = st_inst_dec_rbus_read_word;
                    end
                end
            end

            // Precharge of OP2 for SWAP instructions //////////////////////////
            st_inst_dec_swap_op2_precharge_high : begin
                next_state = st_inst_dec_store_high_to_op2;
            end

            st_inst_dec_swap_op2_precharge_low : begin
                next_state = st_inst_dec_store_low_to_op2;
            end

            // Storing values from intermmediate register to reg file //////////
            st_inst_dec_store_low_to_op1 : begin
                case (inst_code)
                    C_INST_HASH, C_INST_SCB : begin
                        next_state = st_inst_dec_store_high_to_op1p1;
                    end

                    C_INST_CSWAP, C_INST_ZSWAP : begin
                        next_state = st_inst_dec_swap_op2_precharge_high;
                    end

                    default : begin
                        next_state = st_inst_dec_inst_read;
                    end
                endcase
            end

            st_inst_dec_store_high_to_op1 : begin
                next_state = st_inst_dec_swap_op2_precharge_low;
            end

            st_inst_dec_store_low_to_op2,
            st_inst_dec_store_high_to_op2,
            st_inst_dec_store_high_to_op1p1 : begin
                next_state = st_inst_dec_inst_read;
            end

            st_inst_dec_store_to_mem_subs_op1 : begin
                if (s_word_cnt_7) begin
                    next_state = st_inst_dec_inst_read;
                end
                else begin
                    next_state = st_inst_dec_store_to_mem_subs_op1;
                end
            end

            // JUMPS ///////////////////////////////////////////////////////////
            st_inst_dec_rar_push_and_new_pc,
            st_inst_dec_rar_pop_to_pc,
            st_inst_dec_new_pc : begin
                next_state = st_inst_dec_inst_read;
            end

            // End or error ////////////////////////////////////////////////////
            st_inst_dec_end : begin
                next_state = st_inst_dec_idle;
            end

            st_inst_dec_err : begin
                next_state = st_inst_dec_idle;
            end

            default : begin // Catch-all default for safety
                next_state = st_inst_dec_err;
            end
        endcase

        // Error injection check:
        if  (((curr_state != st_inst_dec_idle      ) &&
              (curr_state != st_inst_dec_start     ) &&
              (curr_state != st_inst_dec_inst_read ) &&
              (curr_state != st_inst_dec_fetch     ) &&
              (curr_state != st_inst_dec_err       )
             ) && (
              (bit_flip_error == 1'b1  ) ||
              (instr_parity   == 1'b1  )
             )
            ) begin
            next_state = st_inst_dec_err;
        end
    end

    // Operand adder ///////////////////////////////////////////////////////////
    assign from_op_adder = to_add_op + to_add;

    // Output Logic ////////////////////////////////////////////////////////////
    always_comb begin : fsm_output_proc
        // Set all control signals to their default value
        o_dtph_ctrl                 = C_CLEAR_SPECT_FSM_DTPH_CTRL;
        o_dtph_ctrl.output_index    = r_word_cnt;
        o_dtph_ctrl.alu_op          = alu_op_t'(get_alu_op(inst_code));

        o_memsub_inst_read          = 1'b0;
        o_memsub_read               = 1'b0;
        o_memsub_write              = 1'b0;

        o_pc_ctrl                   = C_CLEAR_SPECT_FSM_PC_CTRL;
        o_newpc                     = i_start_addr;
        o_rar_stack_ctrl            = C_CLEAR_SPECT_FSM_RAR_CTRL;

        s_instr_en                  = 1'b0;

        status_idle_set             = 1'b0;
        status_idle_clr             = 1'b0;
        status_done_set             = 1'b0;
        status_done_clr             = 1'b0;
        status_err_set              = 1'b0;
        status_err_clr              = 1'b0;

        o_command_start_hwclr       = 1'b0;

        to_add                      = 2'b00;
        to_add_op                   = inst_op_2;

        s_word_cnt_rst              = 1'b0;
        s_word_cnt_en               = 1'b0;

        d_kbus_req                  = 1'b0;
        s_kbus_slot_en              = 1'b0;
        s_kbus_offset_en            = 1'b0;
        s_kbus_en                   = 1'b0;

        s_addr_en                   = 1'b0;
        s_addr_cnt_en               = 1'b0;

        d_emem_req                  = 1'b0;
        d_emem_write                = 1'b0;
        s_emem_en                   = 1'b0;

        d_rbus_req                  = 1'b0;
        d_rbus_fresh                = 1'b0;
        s_rbus_en                   = 1'b0;

        case (curr_state)
            // SPECT is in IDLE mode and nothing is happening.
            st_inst_dec_idle : begin
                // No explicit outputs here beyond defaults
            end

            // Start of program. Loads "i_start_addr" into "spect_pc".
            // Clear COMMAND[START]
            // Set STATUS[IDLE] = 0
            st_inst_dec_start : begin
                o_newpc                             = i_start_addr;
                o_pc_ctrl.pe                        = 1'b1;
                s_word_cnt_rst                      = 1'b1;
                o_command_start_hwclr               = 1'b1;
                o_dtph_ctrl.kbus_wdata_en           = 1'b1;
                o_dtph_ctrl.kbus_wdata_prchg_en     = 1'b1;
                o_dtph_ctrl.emem_wdata_en           = 1'b1;
                o_dtph_ctrl.emem_wdata_prchg_en     = 1'b1;
                status_idle_clr                     = 1'b1;
                status_done_clr                     = 1'b1;
                status_err_clr                      = 1'b1;
            end

            // Read next instruction from instruction memory
            st_inst_dec_inst_read : begin
                o_memsub_inst_read                  = 1'b1;
                // reset alu_op register in ALU in case there was a noise generation
                // for previous instruction
                o_dtph_ctrl.alu_op                  = alu_op_xxx;
                o_dtph_ctrl.alu_op_we               = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Fetch the next instruction (read in st_inst_dec_inst_read) to Instruction Register
            // In this state, PC is incremented and instruction is loaded to Instruction Register.
            st_inst_dec_fetch : begin
                s_instr_en                          = 1'b1;
                o_pc_ctrl.ie                        = 1'b1;
                s_word_cnt_rst                      = 1'b1;

                o_dtph_ctrl.kbus_wdata_en           = 1'b1;
                o_dtph_ctrl.kbus_wdata_prchg_en     = 1'b1;
                o_dtph_ctrl.emem_wdata_en           = 1'b1;
                o_dtph_ctrl.emem_wdata_prchg_en     = 1'b1;
            end

            // Decode the instruction
            // In this state, fsm decodes instruction and moves to appropriate next state.
            st_inst_dec_decode : begin
                o_dtph_ctrl.alu_op_we               = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1;

                o_dtph_ctrl.inter_reg_prchg_en      = 1'b1;
                o_dtph_ctrl.inter_reg_ctrl.mode     = irwm_512;
                o_dtph_ctrl.inter_reg_ctrl.wws[0]   = 1'b1;
            end

            // Read content of register R(op2). The content will be available in next cycle.
            st_inst_dec_fetch_op2 : begin
                o_dtph_ctrl.reg_file_addr           = inst_op_2;
                o_dtph_ctrl.reg_file_rd             = 1'b1;

                o_dtph_ctrl.alu_in_reg_prchg_en.a   = 1'b1;
                o_dtph_ctrl.alu_in_reg_we.a         = 1'b1;

                o_dtph_ctrl.alu_in_reg_prchg_en.b   = 1'b1;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;

                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Load the value, currently available on output of reg_file, to alu_input_reg.a
            st_inst_dec_to_alu_a : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_from_reg_file;
                o_dtph_ctrl.alu_in_reg_we.a         = 1'b1;

                o_dtph_ctrl.alu_in_reg_prchg_en.b   = 1'b1;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;

                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Load the immediate value from instruction code to alu_input_reg.b
            st_inst_dec_to_alu_b_imd : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_immediate;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Read content of register R(op3). The content will be available in next cycle.
            // Also load the value, currently available on output of reg_file, to alu_input_reg.a
            st_inst_dec_to_alu_a_and_fetch_op3 : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_from_reg_file;
                o_dtph_ctrl.alu_in_reg_we.a         = 1'b1;

                o_dtph_ctrl.alu_in_reg_prchg_en.b   = 1'b1;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;

                o_dtph_ctrl.alu_clk_en              = 1'b1;

                o_dtph_ctrl.reg_file_addr           = inst_op_3;
                o_dtph_ctrl.reg_file_rd             = 1'b1;
            end

            // Load the value, currently available on output of reg_file, to alu_input_reg.b
            st_inst_dec_to_alu_b : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_from_reg_file;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Load the value, currently available on output of reg_file, to alu_input_reg.b
            // also load P25519 to alu_input_reg.m
            st_inst_dec_to_alu_b_m_p25519 : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_p25519;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;
                o_dtph_ctrl.alu_in_reg_we.m         = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Load the value, currently available on output of reg_file, to alu_input_reg.b
            // also load P256 to alu_input_reg.m
            st_inst_dec_to_alu_b_m_p256 : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_p256;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;
                o_dtph_ctrl.alu_in_reg_we.m         = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Read content of register R31. The content will be available in next cycle.
            // Load the value, currently available on output of reg_file, to alu_input_reg.b
            // If currently executing SCB instruction, load the value to ALU masked for scalar blinding.
            st_inst_dec_to_alu_b_and_fetch_r31 : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_from_reg_file;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;

                o_dtph_ctrl.alu_in_reg_prchg_en.m   = 1'b1;
                o_dtph_ctrl.alu_in_reg_we.m         = 1'b1;

                o_dtph_ctrl.alu_clk_en              = 1'b1;

                o_dtph_ctrl.reg_file_addr           = 5'd31; // R31
                o_dtph_ctrl.reg_file_rd             = 1'b1;
            end

            st_inst_dec_to_alu_b_scb_and_fetch_r31 : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_scb_mask;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;

                o_dtph_ctrl.alu_in_reg_prchg_en.m   = 1'b1;
                o_dtph_ctrl.alu_in_reg_we.m         = 1'b1;

                o_dtph_ctrl.alu_clk_en              = 1'b1;

                o_dtph_ctrl.reg_file_addr           = 5'd31; // R31
                o_dtph_ctrl.reg_file_rd             = 1'b1;
            end

            // Load the value, currently available on output of reg_file, to alu_input_reg.m
            st_inst_dec_to_alu_m : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_from_reg_file;
                o_dtph_ctrl.alu_in_reg_we.m         = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Read content of register R(op2+1). The content will be available in next cycle.
            // Also load the value, currently available on output of reg_file, to alu_input_reg.a
            st_inst_dec_to_alu_a_and_fetch_op2p1 : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_from_reg_file;
                o_dtph_ctrl.alu_in_reg_we.a         = 1'b1;

                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;
                o_dtph_ctrl.alu_in_reg_prchg_en.b   = 1'b1;

                o_dtph_ctrl.alu_clk_en              = 1'b1;

                to_add_op                           = inst_op_2;
                to_add                              = 2'd1;
                o_dtph_ctrl.reg_file_addr           = from_op_adder;
                o_dtph_ctrl.reg_file_rd             = 1'b1;
            end

            // Read content of register R(op2+2). The content will be available in next cycle.
            // Also load the value, currently available on output of reg_file, to alu_input_reg.b
            st_inst_dec_to_alu_b_and_fetch_op2p2 : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_from_reg_file;
                o_dtph_ctrl.alu_in_reg_we.b         = 1'b1;

                o_dtph_ctrl.alu_in_reg_we.m         = 1'b1;
                o_dtph_ctrl.alu_in_reg_prchg_en.m   = 1'b1;

                o_dtph_ctrl.alu_clk_en              = 1'b1;

                to_add_op                           = inst_op_2;
                to_add                              = 2'd2;
                o_dtph_ctrl.reg_file_addr           = from_op_adder;
                o_dtph_ctrl.reg_file_rd             = 1'b1;
            end

            // Read content of register R(op2+3). The content will be available in next cycle.
            // Also load the value, currently available on output of reg_file, to alu_input_reg.m
            st_inst_dec_to_alu_m_and_fetch_op2p3 : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_from_reg_file;
                o_dtph_ctrl.alu_in_reg_we.m         = 1'b1;

                o_dtph_ctrl.alu_in_reg_prchg_en.h   = 1'b1;
                o_dtph_ctrl.alu_in_reg_we.h         = 1'b1;

                o_dtph_ctrl.alu_clk_en              = 1'b1;

                to_add_op                           = inst_op_2;
                to_add                              = 2'd3;
                o_dtph_ctrl.reg_file_addr           = from_op_adder;
                o_dtph_ctrl.reg_file_rd             = 1'b1;
            end

            // Load the value, currently available on output of reg_file, to alu_input_reg.h
            st_inst_dec_to_alu_h : begin
                o_dtph_ctrl.to_alu_sel              = sel_to_alu_from_reg_file;
                o_dtph_ctrl.alu_in_reg_we.h         = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Give ALU write access to intermediate register, sets alu_start = '1'.
            st_inst_dec_start_alu : begin
                o_dtph_ctrl.to_inter_reg_sel        = sel_in_from_alu;
                o_dtph_ctrl.inter_reg_ctrl_sel      = sel_ctrl_from_alu;
                o_dtph_ctrl.alu_start               = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Hold the write access to intermediate register for ALU
            st_inst_dec_wait_on_alu : begin
                o_dtph_ctrl.to_inter_reg_sel        = sel_in_from_alu;
                o_dtph_ctrl.inter_reg_ctrl_sel      = sel_ctrl_from_alu;
                o_dtph_ctrl.alu_clk_en              = 1'b1;
            end

            // Load the value, currently available on output of reg_file, to intermediate register (255:0)
            st_inst_dec_to_intr_low : begin
                o_dtph_ctrl.to_inter_reg_sel        = sel_in_from_reg_file;
                o_dtph_ctrl.inter_reg_ctrl.mode     = irwm_256;
                o_dtph_ctrl.inter_reg_ctrl.wws[0]   = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Load the value, currently available on output of reg_file, to intermediate register (511:256)
            st_inst_dec_to_intr_high : begin
                o_dtph_ctrl.to_inter_reg_sel        = sel_in_from_reg_file;
                o_dtph_ctrl.inter_reg_ctrl.mode     = irwm_256;
                o_dtph_ctrl.inter_reg_ctrl.wws[8]   = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise

                if ((inst_code == C_INST_CSWAP) || (inst_code == C_INST_ZSWAP)) begin
                    o_dtph_ctrl.reg_file_addr           = inst_op_1;
                    o_dtph_ctrl.reg_file_precharge_en   = 1'b1;
                end
            end

            // Load the immediate value from instruction code to intermediate register (255:0)
            st_inst_dec_fetch_to_low_imd : begin
                o_dtph_ctrl.reg_file_addr           = inst_op_2;
                o_dtph_ctrl.to_inter_reg_sel        = sel_in_immediate;
                o_dtph_ctrl.inter_reg_ctrl.mode     = irwm_256;
                o_dtph_ctrl.inter_reg_ctrl.wws[0]   = 1'b1;
            end

            // Load value of slot available on i_dtph_state.from_regfile to kbus_slot register
            st_inst_dec_to_kbus_slot : begin
                s_kbus_slot_en                      = 1'b1;
                s_kbus_en                           = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Load address available on i_dtph_state.from_regfile or instruction code to address register
            // Decoding of the address is done outside of this process
            st_inst_dec_to_addr_reg : begin
                s_addr_en                           = 1'b1;
                s_addr_cnt_en                       = 1'b0;
            end

            // Only transition state to determine if load/store from/to memory sybsystem or via EMEM
            st_inst_dec_memspace_decode : begin
                // No explicit outputs here beyond defaults
            end

            // Read data from memory subsystem. The address is in address register
            st_inst_dec_load_fetch_data : begin
                o_dtph_ctrl.to_inter_reg_sel        = sel_in_from_mem_subs;
                o_memsub_read                       = 1'b1;

                o_dtph_ctrl.inter_reg_prchg_en              = 1'b1;
                o_dtph_ctrl.inter_reg_ctrl.mode             = irwm_32;
                o_dtph_ctrl.inter_reg_ctrl.wws[r_word_cnt]  = 1'b1;
            end

            // Load the 32 bit value available on "i_mem_subs_data" port of datapath to right position
            // in intermediate register determined by current value of word index counter.
            // Also enable counting of word index counter.
            // For loading whole 256 bit value to intermediate register (255:0) this needs to be executed
            // 8 times and value of word index counter needs to go from 0 to 7.
            st_inst_dec_load_store_data : begin
                o_dtph_ctrl.to_inter_reg_sel                = sel_in_from_mem_subs;
                o_dtph_ctrl.inter_reg_ctrl.mode             = irwm_32;
                o_dtph_ctrl.inter_reg_ctrl.wws[r_word_cnt]  = 1'b1;

                s_word_cnt_en                   = 1'b1;
                s_addr_en                       = 1'b1;
                s_addr_cnt_en                   = 1'b1;
            end

            // Request EMEM Read
            st_inst_dec_emem_read : begin
                d_emem_req                      = 1'b1;
                d_emem_write                    = 1'b0;
                s_emem_en                       = 1'b1;
            end

            // Load the value currently available on i_emem_rdata port of datapath to the correct
            // position in intermediate register determined by current value of word index counter.
            // As when loading from memory subsystem, to obtain 256 bit key, this needs to be executed
            // 8 times and word index counter goes from 0 to 7.
            // Hold request.
            st_inst_dec_load_emem_word : begin
                o_dtph_ctrl.to_inter_reg_sel                = sel_in_from_emem;
                o_dtph_ctrl.inter_reg_ctrl.mode             = irwm_32;
                o_dtph_ctrl.inter_reg_ctrl.wws[r_word_cnt]  = 1'b1;

                d_emem_req                      = 1'b0;
                s_emem_en                       = 1'b1;

                s_word_cnt_en                   = 1'b1;
                s_addr_en                       = 1'b1;
                s_addr_cnt_en                   = 1'b1;
            end

            // Drop EMEM Request
            st_inst_dec_stop_emem_read : begin
                d_emem_req                      = 1'b0;
                s_emem_en                       = 1'b1;
            end

            // Initiates EMEM Write transaction
            // Address is stored in address register
            // Selects the data to output
            st_inst_dec_emem_write : begin
                o_dtph_ctrl.emem_wdata_en       = 1'b1;

                d_emem_req                      = 1'b1;
                d_emem_write                    = 1'b1;
                s_emem_en                       = 1'b1;
            end

            st_inst_dec_emem_write_drop : begin
                d_emem_req                      = 1'b0;
                s_emem_en                       = 1'b1;

                o_dtph_ctrl.emem_wdata_en       = 1'b1;
                o_dtph_ctrl.emem_wdata_prchg_en = 1'b1;
            end

            st_inst_dec_emem_write_next : begin
                s_word_cnt_en                   = 1'b1;
                s_addr_en                       = 1'b1;
                s_addr_cnt_en                   = 1'b1;
            end

            st_inst_dec_emem_write_check_addr : begin
                // No explicit outputs here beyond defaults
            end

            // Request KBUS Read
            st_inst_dec_kbus_read : begin
                d_kbus_req                      = 1'b1;
                s_kbus_en                       = 1'b1;
                s_kbus_offset_en                = 1'b1;
                o_dtph_ctrl.alu_clk_en          = 1'b1; // noise
            end

            // Load the value currently available on i_kbus_rdata port of datapath to
            // right position in intermediate register determined by current value of word index counter.
            // As when loading from memory subsystem, to obtain 256 bit key, this needs to be executed
            // 8 times and word index counter goes from 0 to 7.
            // Hold request.
            st_inst_dec_load_kbus_word : begin
                o_dtph_ctrl.to_inter_reg_sel                = sel_in_from_kbus;
                o_dtph_ctrl.inter_reg_ctrl.mode             = irwm_32;
                o_dtph_ctrl.inter_reg_ctrl.wws[r_word_cnt]  = 1'b1;

                s_word_cnt_en                   = 1'b1;
                o_dtph_ctrl.alu_clk_en          = 1'b1; // noise
            end

            // Drop KBUS Request
            st_inst_dec_stop_kbus_read : begin
                d_kbus_req                      = 1'b0;
                s_kbus_en                       = 1'b1;
                s_kbus_offset_en                = 1'b1;
                o_dtph_ctrl.alu_clk_en          = 1'b1; // noise
            end

            st_inst_dec_kbus_write_prchg : begin
                o_dtph_ctrl.kbus_wdata_en       = 1'b1;
                o_dtph_ctrl.kbus_wdata_prchg_en = 1'b1;
                o_dtph_ctrl.alu_clk_en          = 1'b1; // noise
            end

            // Initiates KBUS Write transaction.
            // Offset = Imd[7:0] + r_cnt_word
            // WData = from_regfile_words(r_cnt_word)
            st_inst_dec_kbus_write : begin
                o_dtph_ctrl.kbus_wdata_en       = 1'b1;

                d_kbus_req                      = 1'b1;
                s_kbus_en                       = 1'b1;
                s_kbus_offset_en                = 1'b1;
                o_dtph_ctrl.alu_clk_en          = 1'b1; // noise
            end

            // Drop KBUS Request
            st_inst_dec_kbus_write_drop : begin
                d_kbus_req                      = 1'b0;
                s_kbus_en                       = 1'b1;
                s_kbus_offset_en                = 1'b1;
                o_dtph_ctrl.alu_clk_en          = 1'b1; // noise
            end

            st_inst_dec_kbus_write_next : begin
                s_word_cnt_en                   = 1'b1;
                o_dtph_ctrl.alu_clk_en          = 1'b1; // noise
            end

            // KBUS Opcode
            st_inst_dec_kbus_opcode : begin
                d_kbus_req                      = 1'b1;
                s_kbus_en                       = 1'b1;
                o_dtph_ctrl.alu_clk_en          = 1'b1; // noise
            end

            st_inst_dec_kbus_opcode_drop : begin
                d_kbus_req                      = 1'b0;
                s_kbus_en                       = 1'b1;
                o_dtph_ctrl.alu_clk_en          = 1'b1; // noise
            end

            // Do first RBUS transfer with fresh entropy
            st_inst_dec_rbus_read_fresh : begin
                d_rbus_req                      = 1'b1;
                d_rbus_fresh                    = 1'b1;
                s_rbus_en                       = 1'b1;
            end

            // Do following RBUS transfers, no fresh entropy
            st_inst_dec_rbus_read_word : begin
                d_rbus_req                      = 1'b1;
                d_rbus_fresh                    = 1'b0;
                s_rbus_en                       = 1'b1;
            end

            // Load the value currently available on i_rbus_rdata port of datapath to the correct
            // position in intermediate register determined by current value of word index counter.
            // As when loading from memory subsystem, to obtain 256 bit random value, this needs to be executed
            // 8 times and word index counter goes from 0 to 7.
            // Hold request.
            st_inst_dec_load_rbus_word : begin
                o_dtph_ctrl.to_inter_reg_sel                = sel_in_from_rbus;
                o_dtph_ctrl.inter_reg_ctrl.mode             = irwm_32;
                o_dtph_ctrl.inter_reg_ctrl.wws[r_word_cnt]  = 1'b1;
                s_word_cnt_en = 1'b1;
            end

            // Drop request for random value, so another request can be setted.
            st_inst_dec_rbus_drop : begin
                d_rbus_req                          = 1'b0;
                s_rbus_en                           = 1'b1;
            end

            // Precharge of OP2 for SWAP instructions
            st_inst_dec_swap_op2_precharge_high : begin
                o_dtph_ctrl.reg_file_addr           = inst_op_2;
                o_dtph_ctrl.reg_file_precharge_en   = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            st_inst_dec_swap_op2_precharge_low : begin
                o_dtph_ctrl.reg_file_addr           = inst_op_2;
                o_dtph_ctrl.reg_file_precharge_en   = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Stores content of intermediate register (255:0) to register R(op1).
            st_inst_dec_store_low_to_op1 : begin
                o_dtph_ctrl.inter_reg_ctrl.rws      = 1'b0;
                o_dtph_ctrl.reg_file_addr           = inst_op_1;
                o_dtph_ctrl.reg_file_wr             = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Stores content of intermediate register (255:0) to register R(op2).
            st_inst_dec_store_low_to_op2 : begin
                o_dtph_ctrl.inter_reg_ctrl.rws      = 1'b0;
                o_dtph_ctrl.reg_file_addr           = inst_op_2;
                o_dtph_ctrl.reg_file_wr             = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Stores content of intermediate register (511:256) to register R(op1).
            st_inst_dec_store_high_to_op1 : begin
                o_dtph_ctrl.inter_reg_ctrl.rws      = 1'b1;
                o_dtph_ctrl.reg_file_addr           = inst_op_1;
                o_dtph_ctrl.reg_file_wr             = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Stores content of intermediate register (511:256) to register R(op2).
            st_inst_dec_store_high_to_op2 : begin
                o_dtph_ctrl.inter_reg_ctrl.rws      = 1'b1;
                o_dtph_ctrl.reg_file_addr           = inst_op_2;
                o_dtph_ctrl.reg_file_wr             = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Stores content of intermediate register (511:256) to register R(op1+1).
            st_inst_dec_store_high_to_op1p1 : begin
                to_add_op                           = inst_op_1;
                to_add                              = 2'd1;
                o_dtph_ctrl.inter_reg_ctrl.rws      = 1'b1;
                o_dtph_ctrl.reg_file_addr           = from_op_adder;
                o_dtph_ctrl.reg_file_wr             = 1'b1;
            end

            // Read content of register R(op1). The content will be available in next cycle.
            st_inst_dec_fetch_op1 : begin
                o_dtph_ctrl.reg_file_addr           = inst_op_1;
                o_dtph_ctrl.reg_file_rd             = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Stores 32 bit word of value, currently available on output of reg_file,
            // determined by current value of word index counter, to memory subsystem on address
            // also determined by current value of word index counter.
            // To store whole 256 bit value (all 8 32 bit words), this needs to be executed 8 times
            // and word index counter needs to go from 0 to 7.
            st_inst_dec_store_to_mem_subs_op1 : begin
                o_dtph_ctrl.output_index            = r_word_cnt;
                o_memsub_write                      = 1'b1;
                s_word_cnt_en                       = 1'b1;
                s_addr_cnt_en                       = 1'b1;
                s_addr_en                           = 1'b1;
            end

            // Push pc+1 to RAR stack and load nex pc from instruction code to program counter.
            st_inst_dec_rar_push_and_new_pc : begin
                o_rar_stack_ctrl.push               = 1'b1;
                o_newpc                             = inst_newpc;
                o_pc_ctrl.pe                        = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Stores the current value on top of RAR stack to program counter and pop the stack.
            st_inst_dec_rar_pop_to_pc : begin
                o_rar_stack_ctrl.pop                = 1'b1;
                o_newpc                             = i_rar_stack_val;
                o_pc_ctrl.pe                        = 1'b1;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // Loads new pc to program counter, if there was jump within the program
            st_inst_dec_new_pc : begin
                o_newpc                             = inst_newpc;
                o_pc_ctrl.pe                        = s_jump;
                o_dtph_ctrl.alu_clk_en              = 1'b1; // noise
            end

            // End of program. Moves to IDLE mode and raise interrupt.
            st_inst_dec_end : begin
                status_done_set                     = 1'b1;
                status_idle_set                     = 1'b1;
            end

            st_inst_dec_err : begin
                status_err_set                      = 1'b1;
                status_idle_set                     = 1'b1;
            end

            default : begin
                // No explicit outputs set for unhandled states, defaults from above apply.
            end
        endcase
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off

    // Z flag should only change for selected instructions
    property z_flag_stable;
        (curr_state != st_inst_dec_idle &&
        inst_code != C_INST_ADD &&
        inst_code != C_INST_SUB &&
        inst_code != C_INST_CMP &&
        inst_code != C_INST_ADDI &&
        inst_code != C_INST_SUBI &&
        inst_code != C_INST_CMPI &&
        inst_code != C_INST_AND &&
        inst_code != C_INST_OR &&
        inst_code != C_INST_XOR &&
        inst_code != C_INST_NOT &&
        inst_code != C_INST_ANDI &&
        inst_code != C_INST_ORI &&
        inst_code != C_INST_XORI
        ) |-> $stable(i_dtph_state.flag_z);
    endproperty

    // C flag should only change for selected instructions
    property c_flag_stable;
        (curr_state != st_inst_dec_idle &&
        inst_code != C_INST_LSL &&
        inst_code != C_INST_LSR &&
        inst_code != C_INST_ROL &&
        inst_code != C_INST_ROR
        ) |-> $stable(i_dtph_state.flag_c);
    endproperty

    // E flag should only change for selected instructions
    property e_flag_stable;
        (curr_state != st_inst_dec_idle &&
        inst_code != C_INST_LDK &&
        inst_code != C_INST_STK &&
        inst_code != C_INST_KBO
        ) |-> $stable(i_dtph_state.flag_e);
    endproperty

    assert property (@(posedge clk_sys) c_flag_stable)
        else $error("inst_dec - C flag changed by instruction that does not modify it!");

    assert property (@(posedge clk_sys) z_flag_stable)
        else $error("inst_dec - Z flag changed by instruction that does not modify it!");

    assert property (@(posedge clk_sys) e_flag_stable)
        else $error("inst_dec - E flag changed by instruction that does not modify it!");

    // synthesis translate_on

endmodule
