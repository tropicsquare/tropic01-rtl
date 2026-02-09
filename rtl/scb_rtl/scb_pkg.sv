/**************************************************************************************************
* Secure Channel Block package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package scb_pkg;

    localparam logic [15:0] P_SCB_REV_CODE              = 16'h0050;
    localparam int          P_NUM_CMD_FIELDS            = 3;

    localparam logic [1:0]  P_COMPL_ACTIVE              = 2'b01;
    localparam logic [1:0]  P_COMPL_INACTIVE            = 2'b10;

    localparam int          P_NUM_KRD_TRANSFERS         = 8;
    localparam int          P_NUM_RRD_TRANSFERS         = 8;
    localparam int          P_NUM_CI_TRANSFERS          = 4;

    // MODE[OP] encoding
    localparam logic [3:0]  P_OP_MOV                    = 4'b0000;
    localparam logic [3:0]  P_OP_KRD                    = 4'b0001;
    localparam logic [3:0]  P_OP_CI                     = 4'b0010;
    localparam logic [3:0]  P_OP_SHA                    = 4'b0011;
    localparam logic [3:0]  P_OP_XOR                    = 4'b0100;
    localparam logic [3:0]  P_OP_AES_AI                 = 4'b0101;
    localparam logic [3:0]  P_OP_AES_AD                 = 4'b0110;
    localparam logic [3:0]  P_OP_AES_ED                 = 4'b0111;
    localparam logic [3:0]  P_OP_AES_TG                 = 4'b1000;
    localparam logic [3:0]  P_OP_RRD                    = 4'b1001;
    localparam logic [3:0]  P_OP_AES_RW                 = 4'b1010;

    // MODE[SRC] encoding
    localparam logic [3:0]  P_SRC_RA                    = 4'b0000;
    localparam logic [3:0]  P_SRC_RB                    = 4'b0001;
    localparam logic [3:0]  P_SRC_RC                    = 4'b0010;
    localparam logic [3:0]  P_SRC_RD                    = 4'b0011;
    localparam logic [3:0]  P_SRC_RE                    = 4'b0100;
    localparam logic [3:0]  P_SRC_HSK_HASH              = 4'b0101;
    localparam logic [3:0]  P_SRC_NONCE                 = 4'b0110;
    localparam logic [3:0]  P_SRC_COMP_DATA_IN          = 4'b0111;

    // MODE[DST] encoding
    localparam logic [3:0]  P_DST_RA                    = 4'b0000;
    localparam logic [3:0]  P_DST_RB                    = 4'b0001;
    localparam logic [3:0]  P_DST_RC                    = 4'b0010;
    localparam logic [3:0]  P_DST_RD                    = 4'b0011;
    localparam logic [3:0]  P_DST_RE                    = 4'b0100;
    localparam logic [3:0]  P_DST_HSK_HASH              = 4'b0101;
    localparam logic [3:0]  P_DST_KCMD                  = 4'b0110;
    localparam logic [3:0]  P_DST_KRES                  = 4'b0111;
    localparam logic [3:0]  P_DST_COMP_DATA_OUT         = 4'b1000;

    // sel_rc_in encoding
    localparam logic [2:0]  P_RC_D_SEL_SHA_OUT          = 3'b001;
    localparam logic [2:0]  P_RC_D_SEL_AES_GCM_OUT      = 3'b010;
    localparam logic [2:0]  P_RC_D_SEL_SRC              = 3'b100;

    // KBUS
    localparam logic [3:0]  P_KBUS_READ_OP              = 4'b0001;

endpackage