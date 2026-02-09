/**************************************************************************************************
* SPECT Instruction Parse package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  This package contains:
*      * Functions to help parse instructions
*
**************************************************************************************************/

package spect_inst_parse_pkg;

    import spect_instruction_pkg::*;
    import spect_alu_pkg::*;

    function automatic logic [1:0] instruction_type (
        instruction_t instruction
    );
        return instruction [30:29];
    endfunction

    function automatic logic [3:0] instruction_opcode (
        instruction_t instruction
    );
        return instruction[28:25];
    endfunction

    function automatic logic [2:0] instruction_func (
        instruction_t instruction
    );
        return instruction[24:22];
    endfunction

    function automatic inst_code_t instruction_code (
        instruction_t instruction
    );
        return inst_code_t'(instruction[30:22]);
    endfunction

    function automatic logic [4:0] instruction_op1 (
        instruction_t instruction
    );
        return instruction[21:17];
    endfunction

    function automatic logic [4:0] instruction_op2 (
        instruction_t instruction
    );
        return instruction[16:12];
    endfunction

    function automatic logic [4:0] instruction_op3 (
        instruction_t instruction
    );
        return instruction[11:7];
    endfunction

    function automatic logic [11:0] instruction_num (
        instruction_t instruction
    );
        return instruction[11:0];
    endfunction

    function automatic logic [15:0] instruction_mem_addr (
        instruction_t instruction
    );
        return instruction[15:0];
    endfunction

    function automatic logic [15:0] instruction_newpc (
        instruction_t instruction
    );
        return instruction[15:0];
    endfunction

    function automatic alu_op_t get_alu_op (
        inst_code_t inst_code
    );
        case (inst_code)
            C_INST_LSL      : return alu_basic_op_lsl;       // logic left shift (1 bit)
            C_INST_LSR      : return alu_basic_op_lsr;       // logic right shift (1 bit)
            C_INST_ROL      : return alu_basic_op_rol;       // rotate left (1 bit)
            C_INST_ROR      : return alu_basic_op_ror;       // rotate right (1 bit)
            C_INST_ROL8     : return alu_basic_op_rol8;      // rotate left (8 bit)
            C_INST_ROR8     : return alu_basic_op_ror8;      // rotate right (8 bit)
            C_INST_ROLIN    : return alu_basic_op_rolin;     // rotate left in (8 bit)
            C_INST_RORIN    : return alu_basic_op_rorin;     // rotate right in (8 bit)
            C_INST_SWE      : return alu_basic_op_swe;       // switch byte endianity

            C_INST_ADD      ,
            C_INST_ADDI     : return alu_basic_op_add;       // 32 bit addition

            C_INST_SUB      ,
            C_INST_SUBI     ,
            C_INST_CMP      ,
            C_INST_CMPI     : return alu_basic_op_sub;       // 32 bit subtraction

            C_INST_AND      : return alu_basic_op_and256;    // 256 bit and
            C_INST_ANDI     : return alu_basic_op_and_immd;  // Immd. and
            C_INST_OR       : return alu_basic_op_or256;     // 256 bit or
            C_INST_ORI      : return alu_basic_op_or_immd;   // Immd. bit or
            C_INST_XOR      : return alu_basic_op_xor256;    // 256 bit xor
            C_INST_XORI     : return alu_basic_op_xor_immd;  // Immd. bit xor
            C_INST_NOT      : return alu_basic_op_not256;    // 256 bit not

            C_INST_SBIT     : return alu_basic_op_set_bit;   // set bit
            C_INST_CBIT     : return alu_basic_op_clear_bit; // clear bit

            C_INST_ADDP     : return alu_mod_op_add;         // 256 bit modular addition
            C_INST_SUBP     : return alu_mod_op_sub;         // 256 bit modular subtraction

            C_INST_REDP     : return alu_reduce_m_op;        // modular reduction of up to 512 bit value by up to 256 bit modulus

            C_INST_MULP     : return alu_mul_m_op;           // 256 bit modular multiplication
            C_INST_MUL256   : return alu_mul_256_op;         // multiplication in GF(p256)
            C_INST_MUL25519 : return alu_mul_25519_op;       // multiplication in GF(p25519)

            C_INST_SCB      : return alu_scbld_op;           // scalar blinding as described in header of spect_alu_fsm.vhd

            C_INST_HASH_IT  : return alu_hash_init_op;       // initialize hash unit
            C_INST_HASH     : return alu_hash_op;            // SHA-512

            C_INST_TMAC_IT  : return alu_tmac_it_op;         // TMAC Init
            C_INST_TMAC_IS  : return alu_tmac_is_op;         // TMAC Init String
            C_INST_TMAC_UP  : return alu_tmac_up_op;         // TMAC Update
            C_INST_TMAC_RD  : return alu_tmac_rd_op;         // TMAC Read

            C_INST_CSWAP    ,
            C_INST_ZSWAP    ,
            C_INST_CALL     ,
            C_INST_RET      ,
            C_INST_BRZ      ,
            C_INST_BRNZ     ,
            C_INST_BRC      ,
            C_INST_BRNC     ,
            C_INST_BRE      ,
            C_INST_BRNE     ,
            C_INST_JMP      ,
            C_INST_GRV      ,
            C_INST_LDK      ,
            C_INST_STK      : return alu_noise_op;             // Noise generation using ALU

            default         : return alu_op_xxx;
        endcase

    endfunction

    function automatic logic op1_precharge_check (
        inst_code_t inst_code
    );
        case (inst_code)
            C_INST_ADD      ,
            C_INST_ADDI     ,
            C_INST_SUB      ,
            C_INST_SUBI     ,
            C_INST_AND      ,
            C_INST_ANDI     ,
            C_INST_OR       ,
            C_INST_ORI      ,
            C_INST_XOR      ,
            C_INST_XORI     ,
            C_INST_NOT      ,
            C_INST_SBIT     ,
            C_INST_CBIT     ,
            C_INST_LSL      ,
            C_INST_LSR      ,
            C_INST_ROL      ,
            C_INST_ROR      ,
            C_INST_ROL8     ,
            C_INST_ROR8     ,
            C_INST_ROLIN    ,
            C_INST_RORIN    ,
            C_INST_SWE      ,
            C_INST_ADDP     ,
            C_INST_SUBP     ,
            C_INST_REDP     ,
            C_INST_MULP     ,
            C_INST_MUL256   ,
            C_INST_MUL25519 ,
            C_INST_SCB      ,
            C_INST_HASH     ,
            C_INST_TMAC_RD  : return 1'b1;

            default : return 1'b0;
        endcase

    endfunction

    function automatic logic is_flag_z_inst (
        inst_code_t inst_code
    );
        case (inst_code)
            C_INST_ADD,
            C_INST_ADDI,
            C_INST_SUBI,
            C_INST_SUB,
            C_INST_CMP,
            C_INST_CMPI,
            C_INST_AND,
            C_INST_ANDI,
            C_INST_OR,
            C_INST_ORI,
            C_INST_XOR,
            C_INST_XORI,
            C_INST_NOT : return 1'b1;

            default : return 1'b0;
        endcase

    endfunction

    function automatic logic is_flag_c_inst (
        inst_code_t inst_code
    );
        case (inst_code)
            C_INST_LSL,
            C_INST_LSR,
            C_INST_ROL,
            C_INST_ROR : return 1'b1;

            default : return 1'b0;
        endcase

    endfunction

    function automatic logic is_flag_e_inst (
        inst_code_t inst_code
    );
        case (inst_code)
            C_INST_LDK,
            C_INST_STK,
            C_INST_KBO : return 1'b1;

            default : return 1'b0;
        endcase

    endfunction

endpackage