/**************************************************************************************************
* SPECT instruction package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  This package contains:
*      * instruction and inst_code subtypes
*      * Constants of instruction type, func and code (code = type | opcode | func)
*
**************************************************************************************************/

package spect_instruction_pkg;

    typedef logic [31:0]    instruction_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // INSTRUCTION TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    localparam logic [1:0]  C_INST_RTYPE = 2'b11;
    localparam logic [1:0]  C_INST_ITYPE = 2'b01;
    localparam logic [1:0]  C_INST_MTYPE = 2'b10;
    localparam logic [1:0]  C_INST_JTYPE = 2'b00;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // INSTRUCTION COMMON FUNC
    ///////////////////////////////////////////////////////////////////////////////////////////

    localparam logic [2:0] C_INST_BS_ARIT_FUNC     = 3'b001;
    localparam logic [2:0] C_INST_BS_LOGIC_FUNC    = 3'b010;
    localparam logic [2:0] C_INST_SB_LOGIC_FUNC    = 3'b011;
    localparam logic [2:0] C_INST_SHIFT_FUNC       = 3'b100;
    localparam logic [2:0] C_INST_DATA_FUNC        = 3'b101;
    localparam logic [2:0] C_INST_MOD_ARIT_FUNC    = 3'b110;
    localparam logic [2:0] C_INST_SPECIAL_FUNC     = 3'b111;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // INSTRUCTION CODES
    ///////////////////////////////////////////////////////////////////////////////////////////

    typedef enum logic [8:0] {
        //                  TYPE          OPCODE   FUNC
        C_INST_ADD      = { C_INST_RTYPE, 4'b0001, C_INST_BS_ARIT_FUNC  },
        C_INST_SUB      = { C_INST_RTYPE, 4'b0010, C_INST_BS_ARIT_FUNC  },
        C_INST_CMP      = { C_INST_RTYPE, 4'b0100, C_INST_BS_ARIT_FUNC  },
        C_INST_ADDI     = { C_INST_ITYPE, 4'b0001, C_INST_BS_ARIT_FUNC  },
        C_INST_SUBI     = { C_INST_ITYPE, 4'b0010, C_INST_BS_ARIT_FUNC  },
        C_INST_CMPI     = { C_INST_ITYPE, 4'b0100, C_INST_BS_ARIT_FUNC  },
        C_INST_AND      = { C_INST_RTYPE, 4'b0001, C_INST_BS_LOGIC_FUNC },
        C_INST_OR       = { C_INST_RTYPE, 4'b0010, C_INST_BS_LOGIC_FUNC },
        C_INST_XOR      = { C_INST_RTYPE, 4'b0100, C_INST_BS_LOGIC_FUNC },
        C_INST_NOT      = { C_INST_RTYPE, 4'b1000, C_INST_BS_LOGIC_FUNC },
        C_INST_ANDI     = { C_INST_ITYPE, 4'b0001, C_INST_BS_LOGIC_FUNC },
        C_INST_ORI      = { C_INST_ITYPE, 4'b0010, C_INST_BS_LOGIC_FUNC },
        C_INST_XORI     = { C_INST_ITYPE, 4'b0100, C_INST_BS_LOGIC_FUNC },
        C_INST_SBIT     = { C_INST_RTYPE, 4'b0001, C_INST_SB_LOGIC_FUNC },
        C_INST_CBIT     = { C_INST_RTYPE, 4'b0010, C_INST_SB_LOGIC_FUNC },
        C_INST_LSL      = { C_INST_RTYPE, 4'b0001, C_INST_SHIFT_FUNC    },
        C_INST_LSR      = { C_INST_RTYPE, 4'b0010, C_INST_SHIFT_FUNC    },
        C_INST_ROL      = { C_INST_RTYPE, 4'b0101, C_INST_SHIFT_FUNC    },
        C_INST_ROR      = { C_INST_RTYPE, 4'b0110, C_INST_SHIFT_FUNC    },
        C_INST_ROL8     = { C_INST_RTYPE, 4'b1001, C_INST_SHIFT_FUNC    },
        C_INST_ROR8     = { C_INST_RTYPE, 4'b1010, C_INST_SHIFT_FUNC    },
        C_INST_ROLIN    = { C_INST_RTYPE, 4'b1110, C_INST_SHIFT_FUNC    },
        C_INST_RORIN    = { C_INST_RTYPE, 4'b1101, C_INST_SHIFT_FUNC    },
        C_INST_SWE      = { C_INST_RTYPE, 4'b1100, C_INST_SHIFT_FUNC    },
        C_INST_MOV      = { C_INST_RTYPE, 4'b0001, C_INST_DATA_FUNC     },
        C_INST_MOVI     = { C_INST_ITYPE, 4'b0001, C_INST_DATA_FUNC     },
        C_INST_LD       = { C_INST_MTYPE, 4'b0010, C_INST_DATA_FUNC     },
        C_INST_ST       = { C_INST_MTYPE, 4'b0100, C_INST_DATA_FUNC     },
        C_INST_LDR      = { C_INST_RTYPE, 4'b0010, C_INST_DATA_FUNC     },
        C_INST_STR      = { C_INST_RTYPE, 4'b0100, C_INST_DATA_FUNC     },
        C_INST_CSWAP    = { C_INST_RTYPE, 4'b0011, C_INST_DATA_FUNC     },
        C_INST_ZSWAP    = { C_INST_RTYPE, 4'b0111, C_INST_DATA_FUNC     },
        C_INST_CALL     = { C_INST_JTYPE, 4'b0001, 3'b000               },
        C_INST_RET      = { C_INST_JTYPE, 4'b0010, 3'b000               },
        C_INST_BRZ      = { C_INST_JTYPE, 4'b0100, 3'b000               },
        C_INST_BRNZ     = { C_INST_JTYPE, 4'b0101, 3'b000               },
        C_INST_BRC      = { C_INST_JTYPE, 4'b0110, 3'b000               },
        C_INST_BRNC     = { C_INST_JTYPE, 4'b0111, 3'b000               },
        C_INST_BRE      = { C_INST_JTYPE, 4'b1110, 3'b000               },
        C_INST_BRNE     = { C_INST_JTYPE, 4'b1111, 3'b000               },
        C_INST_JMP      = { C_INST_JTYPE, 4'b1100, 3'b000               },
        C_INST_TMAC_IT  = { C_INST_RTYPE, 4'b0001, C_INST_SPECIAL_FUNC  },
        C_INST_TMAC_IS  = { C_INST_ITYPE, 4'b0010, C_INST_SPECIAL_FUNC  },
        C_INST_TMAC_UP  = { C_INST_RTYPE, 4'b0100, C_INST_SPECIAL_FUNC  },
        C_INST_TMAC_RD  = { C_INST_RTYPE, 4'b1000, C_INST_SPECIAL_FUNC  },
        C_INST_HASH     = { C_INST_RTYPE, 4'b0101, C_INST_SPECIAL_FUNC  },
        C_INST_HASH_IT  = { C_INST_ITYPE, 4'b0110, C_INST_SPECIAL_FUNC  },
        C_INST_GRV      = { C_INST_RTYPE, 4'b1001, C_INST_SPECIAL_FUNC  },
        C_INST_LDK      = { C_INST_ITYPE, 4'b1010, C_INST_SPECIAL_FUNC  },
        C_INST_STK      = { C_INST_ITYPE, 4'b1011, C_INST_SPECIAL_FUNC  },
        C_INST_KBO      = { C_INST_ITYPE, 4'b1100, C_INST_SPECIAL_FUNC  },
        C_INST_SCB      = { C_INST_RTYPE, 4'b1111, C_INST_SPECIAL_FUNC  },
        C_INST_END      = { C_INST_JTYPE, 4'b1001, C_INST_SPECIAL_FUNC  },
        C_INST_NOP      = { C_INST_JTYPE, 4'b1010, C_INST_SPECIAL_FUNC  },
        C_INST_MUL25519 = { C_INST_RTYPE, 4'b0011, C_INST_MOD_ARIT_FUNC },
        C_INST_MUL256   = { C_INST_RTYPE, 4'b0111, C_INST_MOD_ARIT_FUNC },
        C_INST_ADDP     = { C_INST_RTYPE, 4'b1101, C_INST_MOD_ARIT_FUNC },
        C_INST_SUBP     = { C_INST_RTYPE, 4'b1110, C_INST_MOD_ARIT_FUNC },
        C_INST_MULP     = { C_INST_RTYPE, 4'b1111, C_INST_MOD_ARIT_FUNC },
        C_INST_REDP     = { C_INST_RTYPE, 4'b1100, C_INST_MOD_ARIT_FUNC }
    } inst_code_t;

endpackage