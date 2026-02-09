/**************************************************************************************************
* SPECT TOP package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  This package contains:
*      * Record types for communication between units in SPECT TOP, e.g. datapath control signals
*      * Constants of default values of some of the record types to help separate the actual
*        structure of them from the implementation.
*
**************************************************************************************************/

package spect_pkg;

    import spect_ctrl_pkg::*;
    import spect_dtph_pkg::*;
    import spect_alu_pkg::*;
    import spect_inst_parse_pkg::*;
    import spect_instruction_pkg::*;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // ADDRESS SPACE
    ///////////////////////////////////////////////////////////////////////////////////////////

    localparam int unsigned C_ADDR_WIDTH                = 16;

    localparam int unsigned C_CONST_ROM_DEPTH           = 512;
    localparam int unsigned C_CONST_ROM_ADDR_WIDTH      = 9;
    localparam logic [3:0]  C_CONST_ROM_ADDR            = 4'h3;

    localparam int unsigned C_INST_RAM_DEPTH            = 3072;
    localparam int unsigned C_INST_RAM_ADDR_WIDTH       = 12;

    localparam int unsigned C_DATA_RAM_IN_DEPTH         = 512;
    localparam int unsigned C_DATA_RAM_IN_ADDR_WIDTH    = 9;
    localparam logic [3:0]  C_DATA_RAM_IN_ADDR          = 4'h0;

    localparam int unsigned C_DATA_RAM_OUT_DEPTH        = 128;
    localparam int unsigned C_DATA_RAM_OUT_ADDR_WIDTH   = 7;
    localparam logic [3:0]  C_DATA_RAM_OUT_ADDR         = 4'h1;

    localparam logic [3:0]  C_EMEM_IN_ADDR              = 4'h4;
    localparam logic [3:0]  C_EMEM_OUT_ADDR             = 4'h5;

    localparam logic [15:0] C_CONFIG_REG_ADDR           = 16'h2000;
    localparam logic [15:0] C_CONFIG_REG_ADDR_MAX       = 16'h2014;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // MBIST SPACE
    ///////////////////////////////////////////////////////////////////////////////////////////

    localparam int unsigned C_MBIST_ADDR_WIDTH          = 12;
    localparam int unsigned C_MBIST_WDATA_WIDTH         = 128;
    localparam int unsigned C_MBIST_RDATA_WIDTH         = 32 + 32 + 32 + 32 + 128 + 128;
    localparam int unsigned C_INST_RAM_RDATA_I          = 0;
    localparam int unsigned C_DATA_RAM_IN_RDATA_I       = 32;
    localparam int unsigned C_DATA_RAM_OUT_RDATA_I      = 64;
    localparam int unsigned C_CONST_ROM_RDATA_I         = 96;
    localparam int unsigned C_REG_FILE_0_RDATA_I        = 128;
    localparam int unsigned C_REG_FILE_1_RDATA_I        = 256;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // KBUS OPs
    ///////////////////////////////////////////////////////////////////////////////////////////

    localparam logic [3:0] C_KBUS_WRITE                 = 4'h0;
    localparam logic [3:0] C_KBUS_READ                  = 4'h1;
    localparam logic [3:0] C_KBUS_PROGRAM               = 4'h2;
    localparam logic [3:0] C_KBUS_ERASE                 = 4'h3;
    localparam logic [3:0] C_KBUS_ERASE_VERIFY          = 4'h4;
    localparam logic [3:0] C_KBUS_FLUSH                 = 4'h5;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // COMMON RECORD TYPES
    ///////////////////////////////////////////////////////////////////////////////////////////

    // DATAPATH CONTROL SIGNALS
    typedef struct packed {
        logic [4:0]                 reg_file_addr;
        logic                       reg_file_wr;
        logic                       reg_file_rd;
        logic                       reg_file_precharge_en;
        logic                       alu_clk_en;
        alu_op_t                    alu_op;
        logic                       alu_op_we;
        logic                       alu_start;
        alu_in_reg_we_ret_t         alu_in_reg_we;
        alu_in_reg_we_ret_t         alu_in_reg_prchg_en;
        dtph_to_alu_sel_t           to_alu_sel;
        intr_reg_ctrl_ret_t         inter_reg_ctrl;
        logic                       inter_reg_prchg_en;
        dtph_to_inter_reg_sel_t     to_inter_reg_sel;
        dtph_inter_reg_ctrl_sel_t   inter_reg_ctrl_sel;
        logic [2:0]                 output_index;
        logic                       kbus_wdata_en;
        logic                       kbus_wdata_prchg_en;
        logic                       emem_wdata_en;
        logic                       emem_wdata_prchg_en;
    } spect_fsm_dtph_ctrl_ret_t;

    typedef struct packed {
        logic                       z_we;
        logic                       c_we;
        logic                       e_we;
    } spect_fsm_flags_we_t;

    typedef struct packed {
        logic                       z_en;
        logic                       c_en;
        logic                       e_en;
    } spect_fsm_flags_prchg_en_t;

    // DATAPATH STATE SIGNALS
    typedef struct packed {
        logic                       alu_done;
        logic                       flag_z;
        logic                       flag_c;
        logic                       flag_e;
        logic [15:0]                from_regfile;
    } spect_dtph_state_ret_t;

    // MEMORY SUBSYSTEM CONTROLL SIGNALS
    typedef struct packed {
        logic                       inst_read;
        logic [C_ADDR_WIDTH-1:0]    addr;
        logic                       write;
        logic                       read;
    } spect_fsm_mem_subs_ctrl_ret_t;

    // KBUS INTERFACE
    typedef struct packed {
        logic                       kb_req;
        logic [31:0]                kb_wdata;
        logic [7:0]                 kb_op;
        logic [7:0]                 kb_type;
        logic [7:0]                 kb_slot;
        logic [7:0]                 kb_offset;
    } spect_kbus_out_ret_t;

    typedef struct packed {
        logic                       kb_gnt;
        logic [31:0]                kb_rdata;
    } spect_kbus_in_ret_t;

    // RBUS INTERFACE
    typedef struct packed {
        logic                       rb_req;
        logic                       rb_fresh;
    } spect_rbus_out_ret_t;

    typedef struct packed {
        logic                       rb_gnt;
        logic [31:0]                rb_rdata;
    } spect_rbus_in_ret_t;

    // EMEM INTERFACE
    typedef struct packed {
        logic                       em_req;
        logic [31:0]                em_wdata;
        logic                       em_write;
        logic [15:0]                em_addr;
    } spect_emem_out_ret_t;

    typedef struct packed {
        logic                       em_gnt;
        logic [31:0]                em_rdata;
    } spect_emem_in_ret_t;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clear Constants
    ///////////////////////////////////////////////////////////////////////////////////////////

    localparam spect_kbus_out_ret_t C_CLEAR_SPECT_KBUS_OUT = '{
        default: '0
    };

    localparam spect_rbus_out_ret_t C_CLEAR_SPECT_RBUS_OUT = '{
        default: '0
    };

    localparam spect_emem_out_ret_t C_CLEAR_SPECT_EMEM_OUT = '{
        default: '0
    };

    localparam spect_fsm_dtph_ctrl_ret_t C_CLEAR_SPECT_FSM_DTPH_CTRL = '{
        reg_file_addr           : '0,
        reg_file_wr             : 1'b0,
        reg_file_rd             : 1'b0,
        reg_file_precharge_en   : 1'b0,
        alu_clk_en              : 1'b0,
        alu_op                  : alu_basic_op_not256,
        alu_op_we               : 1'b0,
        alu_start               : 1'b0,
        alu_in_reg_we           : '{1'b0, 1'b0, 1'b0, 1'b0},
        to_alu_sel              : sel_to_alu_from_reg_file,
        alu_in_reg_prchg_en     : '{1'b0, 1'b0, 1'b0, 1'b0},
        inter_reg_ctrl          : C_CLEAR_INTER_REG_CTRL,
        inter_reg_prchg_en      : 1'b0,
        to_inter_reg_sel        : sel_in_from_reg_file,
        inter_reg_ctrl_sel      : sel_ctrl_from_controller,
        output_index            : '0,
        kbus_wdata_en           : 1'b0,
        kbus_wdata_prchg_en     : 1'b0,
        emem_wdata_en           : 1'b0,
        emem_wdata_prchg_en     : 1'b0
    };

    localparam spect_fsm_mem_subs_ctrl_ret_t C_CLEAR_SPECT_FSM_MEM_SUBS_CTRL = '{
        default: '0
    };

    //localparam spect_configuration_ret_t C_CLEAR_SPECT_CONFIG = '{
    //    default: '0
    //};

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SPECT BLOCK_ID identifier
    ///////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [15:0]     C_SPECT_ID_CODE         = 16'h0030;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // PRIME CONSTANT
    ///////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [255:0]    C_P_25519               = 256'h7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffed;
    localparam logic [255:0]    C_P_256                 = 256'hffffffff00000001000000000000000000000000ffffffffffffffffffffffff;

endpackage