/**************************************************************************************************
* ISAP-K-128 package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package ts_isap_k_128_pkg;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Encoding of "data_in_type"
    localparam logic [2:0] C_ISAP_DIN_NONE          = 3'b000;
    localparam logic [2:0] C_ISAP_DIN_SHARE_A       = 3'b001;
    localparam logic [2:0] C_ISAP_DIN_SHARE_B       = 3'b010;
    localparam logic [2:0] C_ISAP_DIN_GUARD         = 3'b011;
    localparam logic [2:0] C_ISAP_DIN_MESSAGE       = 3'b100;
    localparam logic [2:0] C_ISAP_DIN_ASS_DATA      = 3'b101;
    localparam logic [2:0] C_ISAP_DIN_CIPHERTEXT    = 3'b110;

    // Encoding of valid tag
    localparam logic [7:0] C_ISAP_TAG_VALID         = 8'h55;
    localparam logic [7:0] C_ISAP_TAG_INVALID       = 8'hAA;

    localparam logic [7:0] P_IV_A                   = 8'h01;
    localparam logic [7:0] P_IV_KA                  = 8'h02;
    localparam logic [7:0] P_IV_KE                  = 8'h03;
    localparam logic [7:0] P_IV_FIXED[7]            = {8'h80, 8'h90, 8'h01, 8'h14, 8'h0C, 8'h0C, 8'h0C};

    localparam P_NUM_TO_LOAD_SPONGE                 = (400 / 16) - 1;
    localparam P_NUM_PH_ROUNDS                      = 20 - 1;
    localparam P_NUM_PK_ROUNDS                      = 12 - 1;
    localparam P_NUM_PE_ROUNDS                      = 12 - 1;
    localparam P_NUM_PB_ROUNDS                      = 12 - 1;
    localparam P_NUM_NONCE_BITS                     = 128 - 1;
    localparam P_NUM_TO_LOAD_NONCE                  = 8 - 1;
    localparam P_NUM_TO_ROTATE_SESSION_KEY          = 17 - 1;
    localparam P_NUM_TO_LOAD_KEY                    = 128 - 1;
    localparam P_NUM_TO_LOAD_SESSION_KEY            = 8 - 1;

endpackage