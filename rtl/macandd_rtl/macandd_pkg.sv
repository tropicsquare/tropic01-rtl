/**************************************************************************************************
* MAC-and-Destroy - Configuration package
*
* Contains:
*     - Constant and Type definitions
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package macandd_pkg;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Constants definition
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // MAC-And-Destroy identification code (read from BLOCK_ID[ID_CODE] register).
    localparam logic [15:0] C_MACANDD_ID_CODE           = 16'h0020;

    // Encoding of output length according to "NIST Special Publication 800-185"
    // We use KMAC with 32 byte (256 bit) output length -> 0x00 0x01
    // Encoding length -> 0x02
    localparam logic [31:0] C_OUTPUT_LENGTH             = 24'h020001;

    // Padding words to fill 34 word input on KMAC core.
    // Padding according to "Keccak Reference"
    //  https://keccak.team/files/Keccak-reference-3.0.pdf
    localparam logic [31:0] C_KMAC_PADDING_BEG_VAL      = 32'h00000004;
    localparam logic [31:0] C_KMAC_PADDING_MID_VAL      = 32'h00000000;
    localparam logic [31:0] C_KMAC_PADDING_END_VAL      = 32'h80000000;

    // Flash interface opcodes
    localparam logic [3:0]  C_FLASH_OPCODE_WRITE        = 4'h0;
    localparam logic [3:0]  C_FLASH_OPCODE_READ         = 4'h1;
    localparam logic [3:0]  C_FLASH_OPCODE_PROGRAM      = 4'h2;
    localparam logic [3:0]  C_FLASH_OPCODE_ERASE        = 4'h3;
    localparam logic [3:0]  C_FLASH_OPCODE_VERIFY       = 4'h4;

    // Addresses in CPB Buffer
    localparam logic [7:0]  C_MAD_CPB_SLOT_ADDR          = 8'h00;
    localparam logic [7:0]  C_MAD_CPB_RESULT_ADDR        = 8'h00;
    localparam logic [7:0]  C_MAD_FLASH_SLOT_ADDR        = 8'h20;

    // Addresses in Flash Memory
    localparam logic [7:0]  C_MAD_FLASH_RANDOM_1_ADDR    = 8'h24;
    localparam logic [7:0]  C_MAD_FLASH_RANDOM_2_ADDR    = 8'h28;

    // KMAC data input types
    localparam logic [3:0]  C_MAD_KMAC_DATA_SRC_NONE     = 4'b0000;
    localparam logic [3:0]  C_MAD_KMAC_DATA_SRC_SHARE_A  = 4'b0001;
    localparam logic [3:0]  C_MAD_KMAC_DATA_SRC_SHARE_B  = 4'b0010;
    localparam logic [3:0]  C_MAD_KMAC_DATA_SRC_DIN      = 4'b0100;
    localparam logic [3:0]  C_MAD_KMAC_DATA_SRC_GUARDS   = 4'b1000;

    // Counter threshold values
    // Thresholds are smaller by 1 than number of repetitions since we count from 0.
    localparam logic [5:0]  C_MAD_TH_SHARE_COUNT         = 6'd49;
    localparam logic [5:0]  C_MAD_TH_KEY_COUNT           = 6'd7;
    localparam logic [5:0]  C_MAD_TH_F2_DATA_COUNT       = 6'd7;
    localparam logic [5:0]  C_MAD_TH_F1_DATA_COUNT       = 6'd7;
    localparam logic [5:0]  C_MAD_TH_F1_PADDING_COUNT    = 6'd24;
    localparam logic [5:0]  C_MAD_TH_KMAC_OUTPUT_COUNT   = 6'd7;
    localparam logic [5:0]  C_MAD_TH_RANDOM_WRD_COUNT    = 6'd1;
    localparam logic [5:0]  C_MAD_TH_F2_PADDING_COUNT    = 6'd16;
    localparam logic [5:0]  C_MAD_TH_F2_DATA_OUT_COUNT   = 6'd7;

    // Worst case delay on KMAC accepting a command on its input.
    // Until this time KMAC processes command, or sets busy high!
    localparam logic [5:0]  C_MAD_TH_KMAC_DELAY          = 6'd3;

    localparam int          C_KMAC_CUSTOM_STRING_LEN     = 21;
    localparam logic [7:0]  C_KMAC_CUSTOM_STRING[C_KMAC_CUSTOM_STRING_LEN] =
        {
         // M     Y     ' '     T      a      g      g      e      d     ' '     A
         8'h4D, 8'h79, 8'h20, 8'h54, 8'h61, 8'h67, 8'h67, 8'h65, 8'h64, 8'h20, 8'h41,

         // p     p      l      i      c      a      t      i      o      n
         8'h70, 8'h70, 8'h6C, 8'h69, 8'h63, 8'h61, 8'h74, 8'h69, 8'h6F, 8'h6E
        };


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Types definition
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Selector for input data of F1 KMAC
    typedef enum logic [6:0] {
        // Input data from CPB
        C_KMAC_SRC_CPB_DATA             = 7'b0000001,

        // Input data from Flash
        C_KMAC_SRC_FLASH_DATA           = 7'b0000010,

        // Random value (Shares + Mask for changing a guard)
        C_KMAC_SRC_RND_VAL              = 7'b0000100,

        // Word with C_OUTPUT_LENGTH and Slot Index
        C_KMAC_SRC_SLOT_AND_LENGTH      = 7'b0001000,

        // First padding word (with 0x04 byte)
        C_KMAC_SRC_PAD_BEG              = 7'b0010000,

        // Middle padding word (with all 0x00 bytes)
        C_KMAC_SRC_PAD_MID              = 7'b0100000,

        // Last padding word (with 0x80 byte)
        C_KMAC_SRC_PAD_END              = 7'b1000000
    } t_kmac_data_in_src;

    // Selector of CPB data out source
    typedef enum logic [2:0] {
        // Data from KMAC F2 output
        C_CPB_SRC_F2_OUTPUT             = 3'b001,

        // Result byte
        C_CPB_SRC_RES_BYTE              = 3'b010,

        // Nothing all zeroes go out
        C_CPB_SRC_ZEROES                = 3'b100
    } t_cpb_data_src;

    // Selector of Write data for flash interface
    typedef enum logic [3:0] {
        // Data from KMAC F1 output
        C_FWR_SRC_F1_OUTPUT             = 4'b0001,

        // Slot index / Register
        C_FWR_SRC_SLOT                  = 4'b0010,

        // New RANDOM 1 value
        C_FWR_SRC_RANDOM_1              = 4'b0100,

        // Previous value (from last sequence read from RANDOM1)
        C_FWR_SRC_PREV_RANDOM_NUMBER    = 4'b1000
    } t_flash_ifc_write_data_src;

    // Command for KMAC core
    // One-hot, pulse active for single cycle
    typedef struct {
        logic       reset;
        logic       din_valid;
        logic [3:0] din_type;
        logic       compute_permutation;
        logic       compute_share_c;
        logic       absorb_key;
        logic       get_output;
    } t_kmac_cmd;

    // Control Key register
    typedef struct {
        logic       ce;
        logic [2:0] word_index;
        logic       erase;
    } t_key_reg_cmd;

    // Handshake interface type selector
    typedef enum logic [1:0] {
        C_HSK_CPB,
        C_HSK_FLASH,
        C_HSK_RNG,
        C_HSK_KEY
    } t_hs_ifc_type;

endpackage
