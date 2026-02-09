/**************************************************************************************************
* TASSIC Core  - Configuration package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package tassic_core_pkg;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Memory map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB Crossbar
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // SoC controller
    localparam logic [31:0] C_SOCCTRL_ADDR_LOW          = 32'h02000000;
    localparam logic [31:0] C_SOCCTRL_ADDR_HIGH         = 32'h0200FFFF;
    localparam int          C_SOCCTRL_ADDR_WIDTH        = 16;

    // Security Center
    localparam logic [31:0] C_SECCNTR_ADDR_LOW          = 32'h02010000;
    localparam logic [31:0] C_SECCNTR_ADDR_HIGH         = 32'h0201FFFF;
    localparam int          C_SECCNTR_ADDR_WIDTH        = 16;

    // MBIST
    localparam logic [31:0] C_MBIST_ADDR_LOW            = 32'h02020000;
    localparam logic [31:0] C_MBIST_ADDR_HIGH           = 32'h0202FFFF;
    localparam int          C_MBIST_ADDR_WIDTH          = 16;

    // Serial Subsystem
    localparam logic [31:0] C_SS_ADDR_LOW               = 32'h03000000;
    localparam logic [31:0] C_SS_ADDR_HIGH              = 32'h0300FFFF;
    localparam int          C_SS_ADDR_WIDTH             = 16;

    // Secure Channel Block
    localparam logic [31:0] C_SCB_ADDR_LOW              = 32'h04000000;
    localparam logic [31:0] C_SCB_ADDR_HIGH             = 32'h0400FFFF;
    localparam int          C_SCB_ADDR_WIDTH            = 16;

    // Command Processing Block
    localparam logic [31:0] C_CPB_ADDR_LOW              = 32'h04010000;
    localparam logic [31:0] C_CPB_ADDR_HIGH             = 32'h0401FFFF;
    localparam int          C_CPB_ADDR_WIDTH            = 16;

    // MAC and Destroy
    localparam logic [31:0] C_MAD_ADDR_LOW              = 32'h04020000;
    localparam logic [31:0] C_MAD_ADDR_HIGH             = 32'h0402FFFF;
    localparam int          C_MAD_ADDR_WIDTH            = 16;

    // SPECT
    localparam logic [31:0] C_SPECT_ADDR_LOW            = 32'h04030000;
    localparam logic [31:0] C_SPECT_ADDR_HIGH           = 32'h0403FFFF;
    localparam int          C_SPECT_ADDR_WIDTH          = 16;

    // Flash Subsystem
    localparam logic [31:0] C_FSS_ADDR_LOW              = 32'h05000000;
    localparam logic [31:0] C_FSS_ADDR_HIGH             = 32'h050FFFFF;
    localparam int          C_FSS_ADDR_WIDTH            = 20;

    // OTP MPFE + OTP Memory
    localparam logic [31:0] C_OTP_ADDR_LOW              = 32'h06000000;
    localparam logic [31:0] C_OTP_ADDR_HIGH             = 32'h0600FFFF;
    localparam int          C_OTP_ADDR_WIDTH            = 14;

    // Entropy Distribution Block
    localparam logic [31:0] C_EDB_ADDR_LOW              = 32'h07000000;
    localparam logic [31:0] C_EDB_ADDR_HIGH             = 32'h0700FFFF;
    localparam int          C_EDB_ADDR_WIDTH            = 16;

    // Key Distribution Block
    localparam logic [31:0] C_KDB_ADDR_LOW              = 32'h07010000;
    localparam logic [31:0] C_KDB_ADDR_HIGH             = 32'h0701FFFF;
    localparam int          C_KDB_ADDR_WIDTH            = 16;

    // Bedrock
    localparam logic [31:0] C_BD_ADDR_LOW               = 32'h08000000;
    localparam logic [31:0] C_BD_ADDR_HIGH              = 32'h0800FFFF;
    localparam int          C_BD_ADDR_WIDTH             = 16;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB to APB Bridge
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Secure Clock Source
    localparam logic [15:0] C_SC_ADDR_LOW               = 16'h0000;
    localparam logic [15:0] C_SC_ADDR_HIGH              = 16'h0FFF;
    localparam int          C_SC_ADDR_WIDTH             = 4;

    // Physically Unclonnable Function
    localparam logic [15:0] C_PUF_ADDR_LOW              = 16'h1000;
    localparam logic [15:0] C_PUF_ADDR_HIGH             = 16'h1FFF;
    localparam int          C_PUF_ADDR_WIDTH            = 7;

    // Physical True Random Number Generator 0
    localparam logic [15:0] C_PTRNG0_ADDR_LOW           = 16'h2000;
    localparam logic [15:0] C_PTRNG0_ADDR_HIGH          = 16'h2FFF;
    localparam int          C_PTRNG0_ADDR_WIDTH         = 16;

    // Physical True Random Number Generator 1
    localparam logic [15:0] C_PTRNG1_ADDR_LOW           = 16'h3000;
    localparam logic [15:0] C_PTRNG1_ADDR_HIGH          = 16'h3FFF;
    localparam int          C_PTRNG1_ADDR_WIDTH         = 16;

    // Active Shield
    localparam logic [15:0] C_SHIELD_ADDR_LOW           = 16'h4000;
    localparam logic [15:0] C_SHIELD_ADDR_HIGH          = 16'h4FFF;
    localparam int          C_SHIELD_ADDR_WIDTH         = 16;

    // Active Shield 2
    localparam logic [15:0] C_SHIELD_2_ADDR_LOW         = 16'h5000;
    localparam logic [15:0] C_SHIELD_2_ADDR_HIGH        = 16'h5FFF;
    localparam int          C_SHIELD_2_ADDR_WIDTH       = 16;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Parameters of individual cores
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // TPDI configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int          C_TPDI_BUS_WIDTH                = 32;
    localparam int          C_TPDI_ADDR_WIDTH               = 32;
    localparam int          C_TPDI_WIDTH                    = 4;
    localparam int          C_TPDI_BYTE_CNT                 = 4;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Serial subsystem configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int          C_REQ_QUEUE_DEPTH               = 64;
    localparam int          C_RSP_QUEUE_DEPTH               = 64;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flash MPFE configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [9:0]  C_FLASH_MACANDD_SECTOR0_OFFSET  = 10'h300;
    localparam logic [19:0] C_FLASH_MPFE_REG_MAP_OFFSET     = 20'h80000;
    localparam logic [19:0] C_FLASH_MPFE_REG_MAP_SIZE       = 20'h00020;
    localparam logic [19:0] C_FLASH_CTRL_REG_MAP_OFFSET     = 20'h80100;
    localparam logic [19:0] C_FLASH_CTRL_REG_MAP_SIZE       = 20'h00050;
    localparam logic [19:0] C_FLASH_MEM_SIZE                = 20'h7ffff;
    localparam logic [4:0]  C_FLASH_RAM_MOPT_VAL            = 5'b01000;
    localparam logic [7:0]  C_FLASH_SECTOR_SIZE             = 8'h80;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Command Processing Block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int          C_CPB_NUM_COIS                  = 3;
    localparam int          C_CPB_MBOX_CMD_DEPTH            = 36; // 144 bytes Command Buffer Mailbox
    localparam int          C_CPB_MBOX_RES_DEPTH            = 32; // 128 bytes Result Buffer Mailbox
    localparam int          C_CPB_COI_ADDR_WIDTH            = 8;
    localparam int          C_CPB_NUM_DESCRIPTORS           = 40;

    localparam int          C_COI_INDEX_DUMMY               = 0;
    localparam int          C_COI_INDEX_MACANDD             = 1;
    localparam int          C_COI_INDEX_SPECT               = 2;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPECT configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int          C_SPECT_RAR_DEPTH               = 6;
    localparam int          C_INSTR_PARITY_CHECK_EN         = 2;  // Even parity
    localparam int          C_EMEM_IN_DEPTH                 = C_CPB_MBOX_CMD_DEPTH; // 144 bytes Command Buffer Mailbox
    localparam int          C_EMEM_OUT_DEPTH                = C_CPB_MBOX_RES_DEPTH; // 128 bytes Result Buffer Mailbox

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // EDB Configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int          C_NUM_RBUS_SLAVES               = 4; // SCB, SPECT, MACANDD, FSS

    localparam int          C_RBUS_SCB                      = 0;
    localparam int          C_RBUS_SPECT                    = 1;
    localparam int          C_RBUS_MACANDD                  = 2;
    localparam int          C_RBUS_FSS                      = 3;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // KDB Configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int          C_NUM_KBUS_SLAVES               = 4;  // SCB, SPECT, MACANDD, FSS
    localparam int          C_NUM_DMI_MASTERS               = 2;  // FSS and OTPSS
    localparam int          C_NUM_CONFIG_MEM_ENTRIES        = 10; // 7 key types + 3 reserve
    localparam int          C_DMI_ADDR_WIDTH                = 20;

    localparam int          C_DMI_ADDRESSES_MASK_FSS        = 32'h0007_FFFF;
    localparam int          C_DMI_ADDRESSES_MASK_OTPSS      = 32'h0000_FFFF;

    localparam int          C_KBUS_SCB                      = 0;
    localparam int          C_KBUS_SPECT                    = 1;
    localparam int          C_KBUS_MACANDD                  = 2;
    localparam int          C_KBUS_FSS                      = 3;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MBIST Configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int          C_MBIST_NUM_CHANNELS            = 15;

    localparam int          C_MBIST_MEM_WIDTHS[C_MBIST_NUM_CHANNELS] =
                                                            '{40,     // CPUSS Data RAM
                                                              40,     // CPUSS Instruction RAM
                                                              39,     // CPUSS Instruction ROM
                                                              32,     // SS Request Queue
                                                              32,     // SS Response Queue
                                                              32,     // SPECT Instruction Memory
                                                              32,     // SPECT Data RAM IN
                                                              32,     // SPECT Data RAM OUT
                                                              32,     // SPECT Constant ROM
                                                              128,    // SPECT Reg File 0
                                                              128,    // SPECT Reg File 1
                                                              32,     // CPB Descriptor Memory
                                                              32,     // CPB Mailbox Command Buffer
                                                              32,     // CPB Mailbox Result Buffer
                                                              39      // FSS RAM Buffer
                                                              };

    localparam int          C_MBIST_MEM_DEPTHS[C_MBIST_NUM_CHANNELS] =
                                                            '{4096,   // CPUSS Instruction ROM
                                                              6144,   // CPUSS Instruction RAM
                                                              4096,   // CPUSS Data RAM
                                                              64,     // SS Request Queue
                                                              64,     // SS Response Queue
                                                              3072,   // SPECT Instruction Memory
                                                              512,    // SPECT Data RAM IN
                                                              128,    // SPECT Data RAM OUT
                                                              512,    // SPECT Constant ROM
                                                              32,     // SPECT Reg File 0
                                                              32,     // SPECT Reg File 1
                                                              40,     // CPB Descriptor Memory
                                                              36,     // CPB Mailbox Command Buffer
                                                              32,     // CPB Mailbox Result Buffer
                                                              128     // FSS RAM Buffer
                                                              };

    localparam int          C_MBIST_MEM_WIDTH_MAX           = 128;    // Max is: SPECT Reg file.
    localparam int          C_MBIST_MEM_DEPTH_MAX           = 6144;
    localparam int          C_MBIST_MEM_WIDTH_SUM           = 702;

    localparam int          C_MBIST_BUS_ADDR_WIDTH          = $clog2(C_MBIST_MEM_DEPTH_MAX);

    // Channel indices
    localparam int          C_MBIST_I_CPUSS_DRAM            = 0;
    localparam int          C_MBIST_I_CPUSS_IRAM            = 1;
    localparam int          C_MBIST_I_CPUSS_IROM            = 2;
    localparam int          C_MBIST_I_SS_REQQ               = 3;
    localparam int          C_MBIST_I_SS_RSPQ               = 4;
    localparam int          C_MBIST_I_SPECT_INSTR_MEM       = 5;
    localparam int          C_MBIST_I_SPECT_DATA_RAM_IN     = 6;
    localparam int          C_MBIST_I_SPECT_DATA_RAM_OUT    = 7;
    localparam int          C_MBIST_I_SPECT_CONST_ROM       = 8;
    localparam int          C_MBIST_I_SPECT_REG_FILE_0      = 9;
    localparam int          C_MBIST_I_SPECT_REG_FILE_1      = 10;
    localparam int          C_MBIST_I_CPB_DESC_MEM          = 11;
    localparam int          C_MBIST_I_CPB_MBOX_CMD_BUF      = 12;
    localparam int          C_MBIST_I_CPB_MBOX_RES_BUF      = 13;
    localparam int          C_MBIST_I_FSS_RAM_BUF           = 14;

    // Parameters for connected subsystems
    localparam int          C_MBIST_SS_RDATA_WIDTH          = 32 + 32; // REQQ, RSPQ
    localparam int          C_MBIST_SS_WDATA_WIDTH          = 32;
    localparam int          C_MBIST_SS_ADDR_WIDTH           = $clog2(C_MBIST_MEM_DEPTHS[C_MBIST_I_SS_REQQ]);

    // IRAM, DRAM, IROM
    localparam int          C_MBIST_CPUSS_RDATA_WIDTH       = 40 + 40 + 39;
    localparam int          C_MBIST_CPUSS_WDATA_WIDTH       = 40;
    localparam int          C_MBIST_CPUSS_ADDR_WIDTH        = $clog2(C_MBIST_MEM_DEPTHS[C_MBIST_I_CPUSS_IRAM]);

    // I-MEM, DRAM-IN, DRAM-OUT, CONST_ROM, REG-0, REG-1
    localparam int          C_MBIST_SPECT_RDATA_WIDTH       = 32 + 32 + 32 + 32 + 128 + 128;
    localparam int          C_MBIST_SPECT_WDATA_WIDTH       = 128;
    localparam int          C_MBIST_SPECT_ADDR_WIDTH        = $clog2(C_MBIST_MEM_DEPTHS[C_MBIST_I_SPECT_INSTR_MEM]);

    // DESC-MEM, CMD-BUF, RES-BUF
    localparam int          C_MBIST_CPB_RDATA_WIDTH         = 32; // 32 x 3 - Unpacked array of packed arrays
    localparam int          C_MBIST_CPB_WDATA_WIDTH         = 32;
    localparam int          C_MBIST_CPB_ADDR_WIDTH          = $clog2(C_MBIST_MEM_DEPTHS[C_MBIST_I_CPB_MBOX_CMD_BUF]);

    // RAM Buffer
    localparam int          C_MBIST_FSS_RDATA_WIDTH         = 39;
    localparam int          C_MBIST_FSS_WDATA_WIDTH         = 39;
    localparam int          C_MBIST_FSS_ADDR_WIDTH          = $clog2(C_MBIST_MEM_DEPTHS[C_MBIST_I_FSS_RAM_BUF]);


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Revision code trimming
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [3:0]  C_CPUSS_IRQ_CTRL_REV_CODE       = 4'h1;
    localparam logic [3:0]  C_CPUSS_TIMERS_REV_CODE         = 4'h1;
    localparam logic [3:0]  C_SS_REV_CODE                   = 4'h3;
    localparam logic [3:0]  C_SPECT_REV_CODE                = 4'h2;
    localparam logic [3:0]  C_MACANDD_REV_CODE              = 4'h1;
    localparam logic [3:0]  C_SOCTRL_REV_CODE               = 4'h2;
    localparam logic [3:0]  C_FSS_REV_CODE                  = 4'h2;
    localparam logic [3:0]  C_CPB_REV_CODE                  = 4'h2;
    localparam logic [3:0]  C_OTP_REV_CODE                  = 4'h1;
    localparam logic [3:0]  C_SECCNTR_REV_CODE              = 4'h1;
    localparam logic [3:0]  C_MBIST_REV_CODE                = 4'h1;
    localparam logic [3:0]  C_SCB_REV_CODE                  = 4'h1;
    localparam logic [3:0]  C_EDB_REV_CODE                  = 4'h1;
    localparam logic [3:0]  C_KDB_REV_CODE                  = 4'h1;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // KBUS opcodes
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [3:0]  C_KBUS_OP_WRITE             = 4'h0;
    localparam logic [3:0]  C_KBUS_OP_READ              = 4'h1;
    localparam logic [3:0]  C_KBUS_OP_PROGRAM           = 4'h2;
    localparam logic [3:0]  C_KBUS_OP_ERASE             = 4'h3;
    localparam logic [3:0]  C_KBUS_OP_VERIFY_ERASE      = 4'h4;
    localparam logic [3:0]  C_KBUS_OP_FLUSH             = 4'h5;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // KBUS Key types
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [7:0]  C_KTYPE_ST_PRIV             = 8'h00;
    localparam logic [7:0]  C_KTYPE_ST_PUB              = 8'h01;
    localparam logic [7:0]  C_KTYPE_S_HI_PUB            = 8'h02;
    localparam logic [7:0]  C_KTYPE_MACANDD_F1          = 8'h03;
    localparam logic [7:0]  C_KTYPE_ECC                 = 8'h04;
    localparam logic [7:0]  C_KTYPE_FENC                = 8'h05;
    localparam logic [7:0]  C_KTYPE_MACANDD_F2          = 8'h06;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt Channels Mapping
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Serial subsystem
    localparam int          C_INT_SS_REQQ_NETY              = 0;
    localparam int          C_INT_SS_REQQ_WMLVL             = 1;
    localparam int          C_INT_SS_RSPQ_FULL              = 2;
    localparam int          C_INT_SS_RSPQ_WMLVL             = 3;

    // Flash Subsystem
    localparam int          C_INT_FSS                       = 4;

    // OTP Subsystem
    localparam int          C_INT_OTP                       = 6;

    // Security Center
    localparam int          C_INT_SCNT_A                    = 7;
    localparam int          C_INT_SCNT_B                    = 8;
    localparam int          C_INT_SCNT_C                    = 9;

    // Bedrock
    localparam int          C_INT_BD_PTRNG_1                = 12;
    localparam int          C_INT_BD_PTRNG_2                = 13;
    localparam int          C_INT_BD_PUF                    = 14;

    // SPECT
    localparam int          C_INT_SPECT_DONE                = 16;
    localparam int          C_INT_SPECT_ERR                 = 17;

    // MAC And Destroy
    localparam int          C_INT_MACANDD_DONE              = 18;
    localparam int          C_INT_MACANDD_FLASH_READ_ERR    = 19;
    localparam int          C_INT_MACANDD_BIT_FLIP_ERR      = 20;

    // Command Processing Block
    localparam int          C_INT_CPB_PCD                   = 21;
    localparam int          C_INT_CPB_CNA                   = 22;

    // Secure Channel Block
    localparam int          C_INT_SCB                       = 24;

    // Key Distribution Block
    localparam int          C_INT_EDB                       = 25;
    localparam int          C_INT_KDB                       = 26;

    // MBIST
    localparam int          C_INT_MBIST                     = 29;

endpackage