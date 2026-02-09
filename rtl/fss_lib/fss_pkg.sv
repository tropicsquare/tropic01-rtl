/**************************************************************************************************
* FSS package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package fss_pkg;

    // Default top level generics
    localparam logic [1023:0] C_DEFAULT_AHB_RIGHTS             = {
        256'h0000000000000000000000000000000000000000000000000000000000000000,
        256'h0000000000000000000000000000000000000000000000000000000000000000,
        256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,
        256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
    };

    localparam logic [1023:0] C_DEFAULT_DMI_RIGHTS[2]          = {
        {
            256'hAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA,
            256'hAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA,
            256'hAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA,
            256'hAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        },

        {
            256'h5555555555555555555555555555555555555555555555555555555555555555,
            256'h5555555555555555555555555555555555555555555555555555555555555555,
            256'h5555555555555555555555555555555555555555555555555555555555555555,
            256'h5555555555555555555555555555555555555555555555555555555555555555
        }
    };

    localparam logic [1023:0] C_DEFAULT_DMI_ENCRYPT [2]         = {
        {
            256'hF0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0,
            256'hF0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0,
            256'hF0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0,
            256'hF0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0
        },

        {
            256'h0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F,
            256'h0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F,
            256'h0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F,
            256'h0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F0F
        }
    };

    localparam logic [31:0] C_DEFAULT_LOCK_BUS                  = "CAFE4FEE";

    // FSS ID_CODE
    localparam logic [15:0] C_FSS_ID_CODE                       = 16'h0100;

    // Main Controller (Direct RAM Buffer access + Dircet Macro Access)
    localparam logic [19:0] C_MCTRL_ADDR_LOW                    = 20'h00000;
    localparam logic [19:0] C_MCTRL_ADDR_HIGH                   = 20'h801FF;
    localparam int          C_MCTRL_ADDR_WIDTH                  = 20;

    // Main Controller (Direct RAM Buffer access + Dircet Macro Access)
    localparam logic [19:0] C_RM_ADDR_LOW                       = 20'h80200;
    localparam logic [19:0] C_RM_ADDR_HIGH                      = 20'h802FF;
    localparam int          C_RM_ADDR_WIDTH                     = 8;

    // Ram buffer address boundary
    localparam logic [19:0] C_RAM_BUFF_ADDR_LOW                 = 20'h80000;

    // Encoding of command register
    // Do stuff value
    localparam logic [1:0] C_CMD_HI                             = 2'b01;
    // Don't do stuff value
    localparam logic [1:0] C_CMD_LO                             = 2'b10;
    // Invalid values
    localparam logic [1:0] C_CMD_INVAL1                         = 2'b00;
    localparam logic [1:0] C_CMD_INVAL2                         = 2'b11;


    localparam logic       C_DIN_SRC_RAM_BUF                    = 1'b0;
    localparam logic       C_DIN_SRC_MFSM                       = 1'b1;

    localparam int         C_NUM_TRIM_WORDS                     = 8 - 1;
    localparam int         C_NUM_RAM_BUF_WORDS                  = 128 - 1;
    localparam int         C_NUM_WORDS_TO_PROGRAM               = 64;

    localparam logic [1:0] C_READ_RECALL                        = 2'b00;
    localparam logic [1:0] C_READ_VREAD0                        = 2'b01;
    localparam logic [1:0] C_READ_VREAD1                        = 2'b10;
    localparam logic [1:0] C_READ_NORMAL                        = 2'b11;

    typedef enum logic [2:0] {
        C_ERASE_BLOCK                                           = 3'b001,
        C_ERASE_SECTOR                                          = 3'b010,
        C_ERASE_CHIP                                            = 3'b100
    } t_erase_kind;

    typedef enum logic [1:0] {
        C_LOWER_RAM_HALF                                        = 2'b01,
        C_UPPER_RAM_HALF                                        = 2'b10
    } t_prog_half_kind;

    typedef enum logic [1:0] {
        C_SRC_FROM_TO_REG                                       = 2'b01,
        C_SRC_FROM_TO_RAM                                       = 2'b10
    } t_src_kind;

    typedef enum logic [2:0] {
        C_FLASH_A_SEL_A                                         = 3'b100,
        C_FLASH_A_SEL_A_AND_LOOP                                = 3'b110,
        C_FLASH_A_SEL_A_AND_LOOP_AND_64                         = 3'b111,
        C_FLASH_A_SEL_A_AND_64                                  = 3'b101,
        C_FLASH_A_SEL_LOOP                                      = 3'b010
    } t_flash_a_sel;

    typedef enum logic [2:0] {
        C_FCTRL_RAM_ADDR_OFFSET_SEL_1E0                         = 3'b001,
        C_FCTRL_RAM_ADDR_OFFSET_SEL_100                         = 3'b010,
        C_FCTRL_RAM_ADDR_OFFSET_SEL_NONE                        = 3'b100
    } t_ram_offset_sel;

    localparam logic [25:0] C_RM_IN_PROG_ONE                    = {{12{C_CMD_LO}}, C_CMD_HI                };
    localparam logic [25:0] C_RM_IN_PROG_RAW                    = {{11{C_CMD_LO}}, C_CMD_HI,     C_CMD_LO  };
    localparam logic [25:0] C_RM_IN_READ_TO_RAM                 = {{10{C_CMD_LO}}, C_CMD_HI, { 2{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_FLUSH_RAM                   = {{ 9{C_CMD_LO}}, C_CMD_HI, { 3{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_DO_TRIM                     = {{ 8{C_CMD_LO}}, C_CMD_HI, { 4{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_SECTOR_ERASE                = {{ 7{C_CMD_LO}}, C_CMD_HI, { 5{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_BLOCK_ERASE                 = {{ 6{C_CMD_LO}}, C_CMD_HI, { 6{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_CHIP_ERASE                  = {{ 5{C_CMD_LO}}, C_CMD_HI, { 7{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_VERIF_ERASE                 = {{ 4{C_CMD_LO}}, C_CMD_HI, { 8{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_PROC_ENC                    = {{ 3{C_CMD_LO}}, C_CMD_HI, { 9{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_READ_DEC                    = {{ 2{C_CMD_LO}}, C_CMD_HI, {10{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_DO_HCK                      = {     C_CMD_LO , C_CMD_HI, {11{C_CMD_LO}}};
    localparam logic [25:0] C_RM_IN_DO_SEC_REF                  = {                C_CMD_HI, {12{C_CMD_LO}}};


    //KBUS(DMI) defines
    localparam logic [3:0] C_KBUS_OP_W_ADDR                     = 4'h0;
    localparam logic [3:0] C_KBUS_OP_R_ADDR                     = 4'h1;
    localparam logic [3:0] C_KBUS_OP_PROG                       = 4'h2;
    localparam logic [3:0] C_KBUS_OP_ERASE                      = 4'h3;
    localparam logic [3:0] C_KBUS_OP_VERF_ERASE                 = 4'h4;
    localparam logic [3:0] C_KBUS_OP_FLUSH                      = 4'h5;

    //Flash page select
    localparam logic [2:0] C_FLASH_SEG1_P                       = 3'h1;
    localparam logic [2:0] C_FLASH_SEG2_P                        = 3'h2;
    localparam logic [2:0] C_FLASH_SEG3_P                        = 3'h4;

    //AHB opcode
    localparam logic [4:0] C_AHB_NONE                           = 5'h0;
    localparam logic [4:0] C_AHB_RD_FLASH                       = 5'h1;
    localparam logic [4:0] C_AHB_WR_FLASH                       = 5'h2;
    localparam logic [4:0] C_AHB_RD_RAM                         = 5'h3;
    localparam logic [4:0] C_AHB_WR_RAM                         = 5'h4;

    //DMI opcode
    localparam logic [4:0] C_DMI_NONE                           = 5'h0;
    localparam logic [4:0] C_DMI_WRITE                          = 5'h1;
    localparam logic [4:0] C_DMI_RD                             = 5'h2;
    localparam logic [4:0] C_DMI_RD_ENC                         = 5'h3;
    localparam logic [4:0] C_DMI_PROG                           = 5'h4;
    localparam logic [4:0] C_DMI_PROG_ENC                       = 5'h5;
    localparam logic [4:0] C_DMI_ERASE                          = 5'h6;
    localparam logic [4:0] C_DMI_VERF_ERASRE                    = 5'h7;
    localparam logic [4:0] C_DMI_FLUSH_RAM                      = 5'h8;

    //Register map                   //{Auth not applicable, code}
    localparam logic [4:0] C_RM_NONE                            = {1'b0, 4'h0};
    localparam logic [4:0] C_RM_PROG_ONE                        = {1'b0, 4'h1};
    localparam logic [4:0] C_RM_PROG_FROM_RAM                   = {1'b0, 4'h2};
    localparam logic [4:0] C_RM_RD2RAM                          = {1'b0, 4'h3};
    localparam logic [4:0] C_RM_FLUSH_RAM                       = {1'b0, 4'h4};
    localparam logic [4:0] C_RM_TRIM                            = {1'b1, 4'h5};
    localparam logic [4:0] C_RM_ERASE_SECTOR                    = {1'b1, 4'h6};
    localparam logic [4:0] C_RM_ERASE_BLOCK                     = {1'b1, 4'h7};
    localparam logic [4:0] C_RM_ERASE_CHIP                      = {1'b1, 4'h8};
    localparam logic [4:0] C_RM_VERIF_ERASE                     = {1'b1, 4'h9};
    localparam logic [4:0] C_RM_ENC_PROG                        = {1'b0, 4'ha};
    localparam logic [4:0] C_RM_DEC_RD                          = {1'b0, 4'hb};
    localparam logic [4:0] C_RM_H_CHECK                         = {1'b1, 4'hc};
    localparam logic [4:0] C_RM_SEC_REF                         = {1'b1, 4'hd};

    // FLASH/RAM addresses for specific constants
    localparam logic [8:0] C_FENC_STATUS_LEN                    = 9'h1FC;

    localparam logic [7:0] C_SECT_STATUS_FREE                   = 8'hFF;
    localparam logic [7:0] C_SECT_STATUS_FULL                   = 8'h5A;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flash Memory Macro single bit signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    typedef struct {
        logic           sig1                                    ;
        logic           sig2                                    ;
        logic           sig3                                    ;
        logic           sig4                                    ;
        logic           sig5                                    ;
        logic           sig6                                    ;
        logic           sig7                                    ;
        logic           sig8                                    ;
        logic           sig9                                    ;
        logic           sig10                                   ;
        logic           sig11                                   ;
        logic           sig12                                   ;
        logic           sig13                                   ;
        logic           sig14                                   ;
        logic           sig15                                   ;
        logic           sig16                                   ;
        logic           sig17                                   ;
        logic           sig18                                   ;
    } t_flash_ctrl_sigs;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Timing parameters of Flash Memory macro
    ///////////////////////////////////////////////////////////////////////////////////////////////
    typedef struct {
        logic [15:0]     erase_sector                           ;
        logic [15:0]     erase_block                            ;
        logic [15:0]     erase_chip                             ;
        logic [7:0]      dpdh                                   ;
        logic [7:0]      rhr                                    ;
        logic [7:0]      prog                                   ;
        logic [7:0]      pgs                                    ;
        logic [7:0]      rcv_er                                 ;
        logic [7:0]      rcv_pr                                 ;
        logic [7:0]      nvs_er                                 ;
        logic [7:0]      nvs_pr                                 ;
        logic [7:0]      cfs                                    ;
        logic [7:0]      confen                                 ;
        logic [7:0]      cfh                                    ;
        logic [7:0]      cfl                                    ;
        logic [7:0]      aa                                     ;
        logic [7:0]      aar                                    ;
        logic [7:0]      aa_vr0                                 ;
        logic [7:0]      aa_vr1                                 ;
        logic [7:0]      rc                                     ;
        logic [7:0]      rcr                                    ;
        logic [7:0]      rc_vr0                                 ;
        logic [7:0]      rc_vr1                                 ;
        logic [7:0]      rt                                     ;
        logic [7:0]      rw                                     ;
        logic [7:0]      rr_recall                              ;
        logic [7:0]      rr_vrd01                               ;
        logic [7:0]      rs_recall                              ;
        logic [7:0]      rs_vrd01                               ;
        logic [7:0]      aps_ads                                ;
        logic [7:0]      aph_pgh                                ;
    } t_flash_timing;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP control parameters
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [2:0] C_ISAP_DATA_IN_SEL_SCR_32_LOW        = 3'b001;
    localparam logic [2:0] C_ISAP_DATA_IN_SEL_SCR_32_HIGH       = 3'b010;
    localparam logic [2:0] C_ISAP_DATA_IN_SEL_RBUS_LOW          = 3'b100;

    localparam logic [2:0] C_ISAP_PAD_SEL_NONE                  = 3'b001;
    localparam logic [2:0] C_ISAP_PAD_SEL_ONE                   = 3'b010;
    localparam logic [2:0] C_ISAP_PAD_SEL_ZEROES                = 3'b100;

    localparam logic [2:0] C_SCRATCHPAD_128_SEL_RAM_RDATA       = 3'b001;
    localparam logic [2:0] C_SCRATCHPAD_128_SEL_NONCE           = 3'b010;
    localparam logic [2:0] C_SCRATCHPAD_128_SEL_TAG             = 3'b100;

    localparam logic [1:0] C_SCRATCHPAD_32_SEL_RAM_RDATA        = 2'b01;
    localparam logic [1:0] C_SCRATCHPAD_32_SEL_ISAP_DATA_OUT    = 2'b10;

    localparam logic [2:0] C_ISAP_RAM_WDATA_SEL_ISAP_OUT        = 3'b001;
    localparam logic [2:0] C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_32   = 3'b010;
    localparam logic [2:0] C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_128  = 3'b100;

    localparam logic [3:0] C_KBUS_OPCODE_READ                   = 4'b0001;

    localparam int         C_NUM_TO_LOAD_SHARE                  = 25 - 1;
    localparam int         C_NUM_TO_LOAD_KEY                    = 4 - 1;
    localparam int         C_NUM_TO_LOAD_ROUND                  = 9;
    localparam int         C_NUM_TO_LOAD_ASS_DATA               = 9 - 1;
    localparam int         C_NUM_TO_STORE_NONCE_TO_RAM          = 4 - 1;
    localparam int         C_NUM_TO_LOAD_NONCE_FROM_RAM         = 4 - 1;
    localparam int         C_NUM_TO_STORE_TAG_TO_RAM            = 4 - 1;
    localparam int         C_NUM_TO_LOAD_TAG_FROM_RAM           = 4 - 1;

    // Space in RAM Buffer is for 476 user bytes.
    // To get up to 512 bytes:
    //  - 4 bytes  = STATUS WORD
    //  - 16 bytes = TAG
    //  - 16 bytes = NONCE
    // Rest can be text. Although 476 is not integer number of rounds,
    // we don't need the excess bytes in the last round since these are
    // padding, and padding is applied in both Plaintext and Ciphertext.
    localparam int         C_MAX_ISAP_TEXT_LEN                  = 476;
    localparam logic [8:0] C_NONCE_BASE_ADDR                    = 9'h1DC;
    localparam logic [8:0] C_TAG_BASE_ADDR                      = 9'h1EC;

    typedef enum logic [1:0] {
        C_ISAP_FSM_OP_ENCRYPT                                   = 2'b01,
        C_ISAP_FSM_OP_DECRYPT                                   = 2'b10
    } t_isap_fsm_op_kind;

    typedef struct {
        logic [2:0]      isap_data_in_sel                       ;
        logic [2:0]      isap_pad_sel_h                         ;
        logic [2:0]      isap_pad_sel_l                         ;
        logic [2:0]      scratchpad_128_d_sel                   ;
        logic [1:0]      scratchpad_128_d_index                 ;
        logic [1:0]      scratchpad_128_q_index                 ;
        logic            scratchpad_128_ce                      ;
        logic            isap_key_ce                            ;
        logic [1:0]      scratchpad_32_sel                      ;
        logic [3:0]      scratchpad_32_ce                       ;
        logic [2:0]      isap_ram_wdata_h_sel                   ;
        logic [2:0]      isap_ram_wdata_l_sel                   ;
        logic [7:0]      kbus_offset_d                          ;
        logic            rbus_fresh_d                           ;
    } t_isap_rctrl;

    typedef struct {
        logic           data_in_valid                           ;
        logic [2:0]     data_in_type                            ;
        logic           compute_share_c                         ;
        logic           init_enc                                ;
        logic           init_mac                                ;
        logic           compute_enc_permutation                 ;
        logic           compute_mac_permutation                 ;
        logic           finish_ass_data                         ;
        logic           finish_mac                              ;
    } t_isap_cctrl;

    typedef enum logic [1:0] {
        C_ISAP_HSK_RBUS                                         ,
        C_ISAP_HSK_KBUS                                         ,
        C_ISAP_HSK_RAMBUF
    } t_isap_hsk_kind;

endpackage
