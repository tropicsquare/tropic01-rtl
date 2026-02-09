/**************************************************************************************************
* ISAP Controller FSM
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_isap_controller_fsm import ts_isap_k_128_pkg::*; import fss_pkg::*;(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys_stealed     ,
        input  logic            rst                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status input to Main controller
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            encrypt_req         ,
        input  logic            decrypt_req         ,

        output logic            isap_gnt            ,
        output logic [7:0]      enc_dec_ok          ,

        input  logic [15:0]     text_len            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control/Status signals to/from datapath
        ///////////////////////////////////////////////////////////////////////////////////////////
        output t_isap_rctrl     rctrl               ,
        output t_isap_cctrl     cctrl               ,

        input  logic            isap_busy           ,
        input  logic [7:0]      tag_ok              ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Communication with Handshake handler
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            hsk_start           ,
        output t_isap_hsk_kind  hsk_kind            ,
        input  logic            hsk_done            ,
        input  logic            hsk_sample          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RAM interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [8:0]      isap_ram_addr       ,
        output logic            isap_ram_wr_en      ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // K-BUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            kbus_error          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            bit_flip_err
    );

    // Encoding generated with:
    // $ ./util/design/sparse-fsm-encode.py -d 4 -m 29 -n 10 \
    //      -s 1684388836 --language=sv
    //
    // Hamming distance histogram:
    //
    //  0: --
    //  1: --
    //  2: --
    //  3: --
    //  4: |||||||||||||||||||| (53.69%)
    //  5: --
    //  6: ||||||||||||| (35.71%)
    //  7: --
    //  8: ||| (10.59%)
    //  9: --
    // 10: --
    //
    // Minimum Hamming distance: 4
    // Maximum Hamming distance: 8
    // Minimum Hamming weight: 2
    // Maximum Hamming weight: 6
    //
    typedef enum logic [9:0] {
        S_ISP_IDLE                      = 10'b0101011101,

        // SPONGE_PREP
        S_ISP_SPN_LOAD_SHARE_A          = 10'b0011100010,
        S_ISP_SPN_LOAD_SHARE_B          = 10'b1010111001,
        S_ISP_SPN_LOAD_GUARD            = 10'b0010011010,
        S_ISP_SPN_COMP_SHARE_C          = 10'b0001111110,

        // Load Key
        S_ISP_SPN_LOAD_KEY              = 10'b1100110110,

        // ISAP_ENC
        S_ISP_ENC_READ_NONCE_FROM_RAM   = 10'b0010110111,
        S_ISP_ENC_INIT                  = 10'b1100101011,
        S_ISP_ENC_READ_FROM_RAM         = 10'b1010010100,
        S_ISP_ENC_LOAD_TO_ISAP_CORE     = 10'b0010000001,
        S_ISP_ENC_GET_OUTPUT            = 10'b1111011000,
        S_ISP_ENC_WRITE_TO_RAM          = 10'b0000001100,
        S_ISP_ENC_DO_PERM               = 10'b0101101000,

        // Recompute Share C
        S_ISP_RECOMP_SHARE_C            = 10'b1001000110,

        // ISAP_MAC
        S_ISP_MAC_READ_NONCE_FROM_RAM   = 10'b0001100101,
        S_ISP_MAC_INIT                  = 10'b1000100000,
        S_ISP_MAC_ASS_DATA_LOAD         = 10'b1011010011,
        S_ISP_MAC_ASS_DATA_PERM         = 10'b0001010000,
        S_ISP_MAC_ASS_DATA_FINISH       = 10'b1110000111,
        S_ISP_MAC_READ_FROM_RAM         = 10'b0100000010,
        S_ISP_MAC_LOAD_TO_ISAP_CORE     = 10'b0011001111,
        S_ISP_MAC_DO_PERM               = 10'b1111100100,
        S_ISP_MAC_FINISH_TAG            = 10'b1000011111,
        S_ISP_MAC_READ_TAG_FROM_RAM     = 10'b0110110000,
        S_ISP_MAC_CHECK_TAG             = 10'b0101110011,
        S_ISP_MAC_WRITE_NONCE_TO_RAM    = 10'b0111010110,
        S_ISP_MAC_WRITE_TAG_TO_RAM      = 10'b0110101110,

        // Finishing handshake
        S_ISP_GNT_SET                   = 10'b1001001001,
        S_ISP_GNT_CLR                   = 10'b1100010001
    } t_isap_ctrl_fsm;

    t_isap_ctrl_fsm     curr_state                  ;
    t_isap_ctrl_fsm     next_state                  ;
    logic               state_ce                    ;

    // Flag that the FSM is in a state first cycle.
    logic               first_cycle_flag_d          ;
    logic               first_cycle_flag_q          ;

    // Flag that first padding byte (0x80) was already added
    logic               pad_flag_d                  ;
    logic               pad_flag_q                  ;

    // Flag that holds operation that is being performed.
    t_isap_fsm_op_kind  op_kind_q                   ;
    t_isap_fsm_op_kind  op_kind_d                   ;
    logic               op_kind_ce                  ;

    // General purpose Counter
    logic [7:0]         cnt_d                       ;
    logic [7:0]         cnt_q                       ;
    logic [7:0]         cnt_target                  ;
    logic               cnt_ce                      ;
    logic               cnt_zero                    ;
    logic               cnt_elapsed                 ;

    // Text length counter
    logic [8:0]         text_cnt_d                  ;
    logic [8:0]         text_cnt_q                  ;
    logic [8:0]         text_len_saturated          ;
    logic               text_cnt_elapsed            ;
    logic               text_cnt_clear              ;
    logic               text_cnt_increment          ;
    logic               is_padding_halfword         ;

    // RAM Buffer address
    logic [8:0]         isap_ram_addr_d             ;
    logic               isap_ram_addr_ce            ;

    // Grant control
    logic               isap_gnt_set                ;
    logic               isap_gnt_clr                ;

    // Output tag match for main controller
    logic               enc_dec_ok_ce               ;
    logic [7:0]         enc_dec_ok_d                ;

    logic               kbus_error_flag_d           ;
    logic               kbus_error_flag_q           ;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb begin
        case (curr_state)

        S_ISP_IDLE:
            next_state = S_ISP_SPN_LOAD_SHARE_A;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // SPONGE_PREP
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_SPN_LOAD_SHARE_A:
            next_state = S_ISP_SPN_LOAD_SHARE_B;

        S_ISP_SPN_LOAD_SHARE_B:
            next_state = S_ISP_SPN_LOAD_GUARD;

        S_ISP_SPN_LOAD_GUARD:
            next_state = S_ISP_SPN_COMP_SHARE_C;

        S_ISP_SPN_COMP_SHARE_C:
            next_state = S_ISP_SPN_LOAD_KEY;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Load Key
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_SPN_LOAD_KEY:
            if (kbus_error_flag_q) begin
                next_state = S_ISP_GNT_SET;
            end else begin
                if (op_kind_q == C_ISAP_FSM_OP_ENCRYPT) begin
                    next_state = S_ISP_ENC_INIT;
                end else begin
                    next_state = S_ISP_MAC_READ_NONCE_FROM_RAM;
                end
            end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // ISAP_ENC
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_ENC_READ_NONCE_FROM_RAM:
            next_state = S_ISP_ENC_INIT;

        S_ISP_ENC_INIT:
            next_state = S_ISP_ENC_READ_FROM_RAM;

        S_ISP_ENC_READ_FROM_RAM:
            next_state = S_ISP_ENC_LOAD_TO_ISAP_CORE;

        S_ISP_ENC_LOAD_TO_ISAP_CORE:
            next_state = S_ISP_ENC_GET_OUTPUT;

        S_ISP_ENC_GET_OUTPUT:
            // In case of last two bytes within 18 bytes, over-write half of the word that
            // is being modified.
            if (cnt_elapsed | text_cnt_q[1]) begin
                next_state = S_ISP_ENC_WRITE_TO_RAM;
            end else begin
                next_state = S_ISP_ENC_LOAD_TO_ISAP_CORE;
            end

        S_ISP_ENC_WRITE_TO_RAM:
            if (cnt_elapsed) begin
                next_state = S_ISP_ENC_DO_PERM;
            end else begin
                next_state = S_ISP_ENC_READ_FROM_RAM;
            end

        S_ISP_ENC_DO_PERM:
            if (text_cnt_elapsed) begin
                if (op_kind_q == C_ISAP_FSM_OP_ENCRYPT) begin
                    next_state = S_ISP_RECOMP_SHARE_C;
                end else begin
                    next_state = S_ISP_GNT_SET;
                end
            end else begin
                next_state = S_ISP_ENC_READ_FROM_RAM;
            end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Recompute Share C
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_RECOMP_SHARE_C:
            if (op_kind_q == C_ISAP_FSM_OP_ENCRYPT) begin
                next_state = S_ISP_MAC_INIT;
            end else begin
                next_state = S_ISP_ENC_READ_NONCE_FROM_RAM;
            end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_MAC_READ_NONCE_FROM_RAM:
            next_state = S_ISP_MAC_INIT;

        S_ISP_MAC_INIT:
            next_state = S_ISP_MAC_ASS_DATA_LOAD;

        S_ISP_MAC_ASS_DATA_LOAD:
            next_state = S_ISP_MAC_ASS_DATA_PERM;

        S_ISP_MAC_ASS_DATA_PERM:
            next_state = S_ISP_MAC_ASS_DATA_FINISH;

        S_ISP_MAC_ASS_DATA_FINISH:
            next_state = S_ISP_MAC_READ_FROM_RAM;

        S_ISP_MAC_READ_FROM_RAM:
            next_state = S_ISP_MAC_LOAD_TO_ISAP_CORE;

        S_ISP_MAC_LOAD_TO_ISAP_CORE:
            if (cnt_elapsed) begin
                next_state = S_ISP_MAC_DO_PERM;
            end else begin
                next_state = S_ISP_MAC_READ_FROM_RAM;
            end

        S_ISP_MAC_DO_PERM:
            if (text_cnt_elapsed) begin
                next_state = S_ISP_MAC_FINISH_TAG;
            end else begin
                next_state = S_ISP_MAC_READ_FROM_RAM;
            end

        S_ISP_MAC_FINISH_TAG:
            if (op_kind_q == C_ISAP_FSM_OP_ENCRYPT) begin
                next_state = S_ISP_MAC_WRITE_NONCE_TO_RAM;
            end else begin
                next_state = S_ISP_MAC_READ_TAG_FROM_RAM;
            end

        S_ISP_MAC_READ_TAG_FROM_RAM:
            next_state = S_ISP_MAC_CHECK_TAG;

        S_ISP_MAC_CHECK_TAG:
            if (tag_ok == C_ISAP_TAG_VALID) begin
                next_state = S_ISP_RECOMP_SHARE_C;
            end else begin
                next_state = S_ISP_GNT_SET;
            end

        S_ISP_MAC_WRITE_NONCE_TO_RAM:
            next_state = S_ISP_MAC_WRITE_TAG_TO_RAM;

        S_ISP_MAC_WRITE_TAG_TO_RAM:
            next_state = S_ISP_GNT_SET;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Handshake finish
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_GNT_SET:
            next_state = S_ISP_GNT_CLR;

        S_ISP_GNT_CLR:
            next_state = S_ISP_IDLE;

        default:
            next_state = S_ISP_IDLE;

        endcase;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb begin
        hsk_start                               = '0;
        hsk_kind                                = C_ISAP_HSK_RBUS;

        cnt_target                              = '0;
        cnt_d                                   = cnt_q + 1;
        cnt_ce                                  = 1'b0;

        cctrl                                   = '{default: '0};

        rctrl                                   = '{default: '0};
        rctrl.isap_pad_sel_l                    = C_ISAP_PAD_SEL_NONE;
        rctrl.isap_pad_sel_h                    = C_ISAP_PAD_SEL_NONE;
        rctrl.isap_ram_wdata_h_sel              = C_ISAP_RAM_WDATA_SEL_ISAP_OUT;
        rctrl.isap_ram_wdata_l_sel              = C_ISAP_RAM_WDATA_SEL_ISAP_OUT;

        op_kind_d                               = op_kind_q;
        text_cnt_clear                          = '0;
        text_cnt_increment                      = '0;

        bit_flip_err                            = '0;

        isap_ram_addr_d                         = '0;
        isap_ram_addr_ce                        = '0;
        isap_ram_wr_en                          = '0;

        first_cycle_flag_d                      = first_cycle_flag_q;
        pad_flag_d                              = pad_flag_q;

        isap_gnt_set                            = 1'b0;
        isap_gnt_clr                            = 1'b0;

        enc_dec_ok_ce                           = '0;
        enc_dec_ok_d                            = tag_ok;

        kbus_error_flag_d                       = kbus_error_flag_q;

        state_ce                                = 1'b0;

        case (curr_state)
        S_ISP_IDLE:
        begin
            if (encrypt_req | decrypt_req) begin
                cnt_ce                          = 1'b0;
                cnt_d                           = 0;

                text_cnt_clear                  = 1'b1;

                if (encrypt_req) begin
                    op_kind_d                   = C_ISAP_FSM_OP_ENCRYPT;
                end else begin
                    op_kind_d                   = C_ISAP_FSM_OP_DECRYPT;
                end

                state_ce                        = 1'b1;
            end

            if (encrypt_req) begin
                rctrl.scratchpad_128_d_sel      = C_SCRATCHPAD_128_SEL_NONCE;
                rctrl.scratchpad_128_ce         = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // SPONGE_PREP
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_SPN_LOAD_SHARE_A:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RBUS;

            cnt_target                          = C_NUM_TO_LOAD_SHARE;

            if (cnt_zero) begin
                rctrl.rbus_fresh_d              = 1'b1;
            end

            // Load 25 times random data and use only lower half to simplify loading logic!
            if (hsk_sample) begin
                cctrl.data_in_valid             = 1'b1;
                cctrl.data_in_type              = C_ISAP_DIN_SHARE_A;
                rctrl.isap_data_in_sel          = C_ISAP_DATA_IN_SEL_RBUS_LOW;
            end

            if (hsk_done) begin
                cnt_ce                          = 1'b1;
                if (cnt_elapsed) begin
                    state_ce                    = 1'b1;
                    cnt_d                       = 0;
                end
            end
        end

        S_ISP_SPN_LOAD_SHARE_B:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RBUS;

            cnt_target                          = C_NUM_TO_LOAD_SHARE;

            if (cnt_zero) begin
                rctrl.rbus_fresh_d              = 1'b1;
            end

            // Load 25 times random data and use only lower half to simplify loading logic!
            if (hsk_sample) begin
                cctrl.data_in_valid             = 1'b1;
                cctrl.data_in_type              = C_ISAP_DIN_SHARE_B;
                rctrl.isap_data_in_sel          = C_ISAP_DATA_IN_SEL_RBUS_LOW;
            end

            if (hsk_done) begin
                cnt_ce                          = 1'b1;
                if (cnt_elapsed) begin
                    state_ce                    = 1'b1;
                    cnt_d                       = 0;
                end
            end
        end

        S_ISP_SPN_LOAD_GUARD:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RBUS;

            if (hsk_sample) begin
                cctrl.data_in_valid             = 1'b1;
                cctrl.data_in_type              = C_ISAP_DIN_GUARD;
                rctrl.isap_data_in_sel          = C_ISAP_DATA_IN_SEL_RBUS_LOW;
            end

            if (hsk_done) begin
                cnt_ce                          = 1'b1;
                if (cnt_elapsed) begin
                    state_ce                    = 1'b1;
                    cnt_d                       = 0;
                    first_cycle_flag_d          = 1'b1;
                end
            end
        end

        S_ISP_SPN_COMP_SHARE_C:
        begin
            first_cycle_flag_d                  = 1'b0;
            kbus_error_flag_d                   = 1'b0;

            if (first_cycle_flag_q) begin
                cctrl.compute_share_c           = 1'b1;
            end else begin
                if (!isap_busy) begin
                    state_ce                    = 1'b1;
                    cnt_d                       = 0;
                    cnt_ce                      = 1'b1;
                end
            end
        end

        S_ISP_SPN_LOAD_KEY:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_KBUS;

            cnt_target                          = C_NUM_TO_LOAD_KEY;
            rctrl.kbus_offset_d                 = {cnt_q[5:0], 2'b00};

            if (hsk_sample) begin
                rctrl.isap_key_ce               = 1'b1;
                if (kbus_error) begin
                    kbus_error_flag_d           = 1'b1;
                    enc_dec_ok_ce               = 1'b1;
                    enc_dec_ok_d                = C_ISAP_TAG_INVALID;
                end
            end

            if (hsk_done) begin
                cnt_ce                          = 1'b1;
                if (cnt_elapsed | kbus_error_flag_q) begin
                    cnt_d                       = 0;
                    first_cycle_flag_d          = 1'b1;
                    state_ce                    = 1'b1;
                end
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // ISAP_ENC
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_ENC_READ_NONCE_FROM_RAM:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RAMBUF;

            isap_ram_addr_d                     = C_NONCE_BASE_ADDR + {cnt_q, 2'b00};
            isap_ram_addr_ce                    = 1'b1;

            rctrl.scratchpad_128_d_sel          = C_SCRATCHPAD_128_SEL_RAM_RDATA;
            rctrl.scratchpad_128_d_index        = cnt_q[1:0];

            cnt_target                          = C_NUM_TO_LOAD_NONCE_FROM_RAM;

            if (hsk_sample) begin
                rctrl.scratchpad_128_ce         = 1'b1;
            end

            if (hsk_done) begin
                cnt_ce                          = 1'b1;
                if (cnt_elapsed) begin
                    state_ce                    = 1'b1;
                    cnt_d                       = 0;
                end
            end
        end

        S_ISP_ENC_INIT:
        begin
            if (first_cycle_flag_q) begin
                cctrl.init_enc                  = 1'b1;
                first_cycle_flag_d              = 1'b0;
            end else if (!isap_busy) begin
                state_ce                        = 1'b1;
                pad_flag_d                      = 1'b0;
            end
        end

        S_ISP_ENC_READ_FROM_RAM:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RAMBUF;

            isap_ram_addr_d                     = text_cnt_q;
            isap_ram_addr_ce                    = 1'b1;

            if (hsk_sample) begin
                rctrl.scratchpad_32_ce          = 4'b1111;
                rctrl.scratchpad_32_sel         = C_SCRATCHPAD_32_SEL_RAM_RDATA;
            end

            if (hsk_done) begin
                state_ce                        = 1'b1;
            end
        end

        S_ISP_ENC_LOAD_TO_ISAP_CORE:
        begin
            cctrl.data_in_valid                 = 1'b1;
            cctrl.data_in_type                  = C_ISAP_DIN_MESSAGE;

            // Text counter counts bytes that were already loaded to the ISAP core.
            // When text_cnt_q mod 4 == 2, it corresponds to upper half word being processed!
            if (text_cnt_q[1]) begin
                rctrl.isap_data_in_sel          = C_ISAP_DATA_IN_SEL_SCR_32_HIGH;
            end else begin
                rctrl.isap_data_in_sel          = C_ISAP_DATA_IN_SEL_SCR_32_LOW;
            end

            // Padding control
            // Put 0x80 after last byte and 0x00 till end of round into next bytes
            if (is_padding_halfword) begin
                if (op_kind_q == C_ISAP_FSM_OP_ENCRYPT) begin
                    // For odd number of bytes, we need to put the padding byte into
                    // MSB 8 bits within a half-word. Otherwise put it to LSB 8 bits.
                    if (text_len[0]) begin
                        rctrl.isap_pad_sel_h    = C_ISAP_PAD_SEL_ONE;
                    end else begin
                        rctrl.isap_pad_sel_l    = C_ISAP_PAD_SEL_ONE;
                        rctrl.isap_pad_sel_h    = C_ISAP_PAD_SEL_ZEROES;
                    end
                end else begin
                    // For decryption we gate out the padding byte that was appended
                    // after the plaintext
                    if (text_len[0]) begin
                        rctrl.isap_pad_sel_h    = C_ISAP_PAD_SEL_ZEROES;
                    end else begin
                        rctrl.isap_pad_sel_l    = C_ISAP_PAD_SEL_ZEROES;
                        rctrl.isap_pad_sel_h    = C_ISAP_PAD_SEL_ZEROES;
                    end
                end
                pad_flag_d                      = 1'b1;
            end else if (pad_flag_q) begin
                rctrl.isap_pad_sel_l            = C_ISAP_PAD_SEL_ZEROES;
                rctrl.isap_pad_sel_h            = C_ISAP_PAD_SEL_ZEROES;
            end

            cnt_ce                              = 1'b1;
            first_cycle_flag_d                  = 1'b1;
            state_ce                            = 1'b1;
        end

        S_ISP_ENC_GET_OUTPUT:
        begin
            cnt_target                          = C_NUM_TO_LOAD_ROUND;

            if (first_cycle_flag_q) begin
                first_cycle_flag_d              = 1'b0;
            end else begin
                rctrl.scratchpad_32_sel         = C_SCRATCHPAD_32_SEL_ISAP_DATA_OUT;

                // At the padding half-word, we only need to store in case if there is a
                // byte of text at LSB, and padding byte at MSB. Otherwise don't store anything!
                if (is_padding_halfword) begin
                    case (text_len_saturated[1:0])
                    2'b01:
                        rctrl.scratchpad_32_ce  = 4'b0001;
                    2'b11:
                        rctrl.scratchpad_32_ce  = 4'b0100;
                    default:
                        rctrl.scratchpad_32_ce  = '0;
                    endcase;

                // Only store the data back to RAM if we are not past padding byte.
                // We should modify only up to text length in the RAM Buffer!
                end else if (!pad_flag_q) begin
                    if (text_cnt_q[1]) begin
                        rctrl.scratchpad_32_ce  = 4'b1100;
                    end else begin
                        rctrl.scratchpad_32_ce  = 4'b0011;
                    end
                end

                first_cycle_flag_d              = 1'b1;
                text_cnt_increment              = 1'b1;
                state_ce                        = 1'b1;
            end
        end

        S_ISP_ENC_WRITE_TO_RAM:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RAMBUF;

            // Address is now given to isap_ram_addr register that was loaded when
            // RAM Buffer was read.
            isap_ram_wr_en                      = 1'b1;

            rctrl.isap_ram_wdata_h_sel          = C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_32;
            rctrl.isap_ram_wdata_l_sel          = C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_32;

            cnt_target                          = C_NUM_TO_LOAD_ROUND;

            if (hsk_done) begin
                state_ce                        = 1'b1;
                first_cycle_flag_d              = 1'b1;
                if (cnt_elapsed) begin
                    cnt_ce                      = 1'b1;
                    cnt_d                       = 0;
                end
            end
        end

        S_ISP_ENC_DO_PERM:
        begin
            if (first_cycle_flag_q) begin
                first_cycle_flag_d              = 1'b0;
                cctrl.compute_enc_permutation   = 1'b1;
            end else if (~isap_busy) begin
                state_ce                        = 1'b1;
                first_cycle_flag_d              = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Recompute Share C
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_RECOMP_SHARE_C:
        begin
            if (first_cycle_flag_q) begin
                cctrl.compute_share_c           = 1'b1;
                first_cycle_flag_d              = 1'b0;
            end else if (!isap_busy) begin
                cnt_d                           = 0;
                cnt_ce                          = 1'b1;
                first_cycle_flag_d              = 1'b1;
                text_cnt_clear                  = 1'b1;
                state_ce                        = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ISP_MAC_READ_NONCE_FROM_RAM:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RAMBUF;

            isap_ram_addr_d                     = C_NONCE_BASE_ADDR + {cnt_q, 2'b00};
            isap_ram_addr_ce                    = 1'b1;

            rctrl.scratchpad_128_d_sel          = C_SCRATCHPAD_128_SEL_RAM_RDATA;
            rctrl.scratchpad_128_d_index        = cnt_q[1:0];

            cnt_target                          = C_NUM_TO_LOAD_NONCE_FROM_RAM;

            if (hsk_sample) begin
                rctrl.scratchpad_128_ce         = 1'b1;
            end

            if (hsk_done) begin
                cnt_ce                          = 1'b1;
                if (cnt_elapsed) begin
                    state_ce                    = 1'b1;
                    cnt_d                       = 0;
                end
            end
        end

        S_ISP_MAC_INIT:
        begin
            if (first_cycle_flag_q) begin
                cctrl.init_mac                  = 1'b1;
                first_cycle_flag_d              = 1'b0;
            end else if (!isap_busy) begin
                state_ce                        = 1'b1;
                pad_flag_d                      = 1'b0;
                first_cycle_flag_d              = 1'b1;
            end
        end

        S_ISP_MAC_ASS_DATA_LOAD:
        begin
            first_cycle_flag_d                  = 1'b0;

            cctrl.data_in_valid                 = 1'b1;
            cctrl.data_in_type                  = C_ISAP_DIN_ASS_DATA;

            rctrl.isap_pad_sel_h                = C_ISAP_PAD_SEL_ZEROES;
            if (first_cycle_flag_q) begin
                rctrl.isap_pad_sel_l            = C_ISAP_PAD_SEL_ONE;
            end else begin
                rctrl.isap_pad_sel_l            = C_ISAP_PAD_SEL_ZEROES;
            end

            cnt_ce                              = 1'b1;
            cnt_target                          = C_NUM_TO_LOAD_ASS_DATA;

            if (cnt_elapsed) begin
                first_cycle_flag_d              = 1'b1;
                state_ce                        = 1'b1;
            end
        end

        S_ISP_MAC_ASS_DATA_PERM:
        begin
            if (first_cycle_flag_q) begin
                cctrl.compute_mac_permutation   = 1'b1;
                first_cycle_flag_d              = 1'b0;
            end else if (!isap_busy) begin
                first_cycle_flag_d              = 1'b1;
                state_ce                        = 1'b1;
            end
        end

        S_ISP_MAC_ASS_DATA_FINISH:
        begin
            cctrl.finish_ass_data               = 1'b1;
            cnt_ce                              = 1'b1;
            cnt_d                               = 0;
            state_ce                            = 1'b1;
        end

        S_ISP_MAC_READ_FROM_RAM:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RAMBUF;

            isap_ram_addr_d                     = text_cnt_q;
            isap_ram_addr_ce                    = 1'b1;

            if (hsk_sample) begin
                rctrl.scratchpad_32_ce          = 4'b1111;
                rctrl.scratchpad_32_sel         = C_SCRATCHPAD_32_SEL_RAM_RDATA;
            end

            if (hsk_done) begin
                state_ce                        = 1'b1;
            end
        end

        S_ISP_MAC_LOAD_TO_ISAP_CORE:
        begin
            cnt_ce                              = 1'b1;
            cnt_target                          = C_NUM_TO_LOAD_ROUND;

            // Padding control
            // Put 0x80 after last byte and 0x00 till end of round into next bytes
            if (is_padding_halfword) begin
                // For odd number of bytes, we need to put the padding byte into
                // MSB 8 bits within a half-word. Otherwise put it to LSB 8 bits.
                if (text_len_saturated[0]) begin
                    rctrl.isap_pad_sel_h        = C_ISAP_PAD_SEL_ONE;
                end else begin
                    rctrl.isap_pad_sel_l        = C_ISAP_PAD_SEL_ONE;
                    rctrl.isap_pad_sel_h        = C_ISAP_PAD_SEL_ZEROES;
                end
                pad_flag_d                      = 1'b1;
            end else if (pad_flag_q) begin
                rctrl.isap_pad_sel_l            = C_ISAP_PAD_SEL_ZEROES;
                rctrl.isap_pad_sel_h            = C_ISAP_PAD_SEL_ZEROES;
            end

            if (cnt_elapsed) begin
                cnt_d                           = 0;
                cnt_ce                          = 1'b1;
                state_ce                        = 1'b1;
                first_cycle_flag_d              = 1'b1;
            end else begin
                cctrl.data_in_valid             = 1'b1;
                cctrl.data_in_type              = C_ISAP_DIN_CIPHERTEXT;
                text_cnt_increment              = 1'b1;

                if (text_cnt_q[1]) begin
                    rctrl.isap_data_in_sel      = C_ISAP_DATA_IN_SEL_SCR_32_HIGH;
                    state_ce                    = 1'b1;
                end else begin
                    rctrl.isap_data_in_sel      = C_ISAP_DATA_IN_SEL_SCR_32_LOW;
                end
            end
        end

        S_ISP_MAC_DO_PERM:
        begin
            if (first_cycle_flag_q) begin
                cctrl.compute_mac_permutation   = 1'b1;
                first_cycle_flag_d              = 1'b0;
            end else if (!isap_busy) begin
                state_ce                        = 1'b1;
                first_cycle_flag_d              = 1'b1;
            end
        end

        S_ISP_MAC_FINISH_TAG:
        begin
            if (first_cycle_flag_q) begin
                cctrl.finish_mac                = 1'b1;
                first_cycle_flag_d              = 1'b0;
            end else if (!isap_busy) begin
                first_cycle_flag_d              = 1'b1;
                cnt_ce                          = 1'b1;
                cnt_d                           = 0;
                state_ce                        = 1'b1;
            end
        end

        S_ISP_MAC_READ_TAG_FROM_RAM:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RAMBUF;

            isap_ram_addr_d                     = C_TAG_BASE_ADDR + {cnt_q, 2'b00};
            isap_ram_addr_ce                    = 1'b1;

            rctrl.scratchpad_128_d_sel          = C_SCRATCHPAD_128_SEL_RAM_RDATA;
            rctrl.scratchpad_128_d_index        = cnt_q[1:0];

            cnt_target                          = C_NUM_TO_LOAD_TAG_FROM_RAM;

            if (hsk_sample) begin
                rctrl.scratchpad_128_ce         = 1'b1;
            end

            if (hsk_done) begin
                cnt_ce                          = 1'b1;
                if (cnt_elapsed) begin
                    state_ce                    = 1'b1;
                    cnt_d                       = 0;
                end
            end
        end

        S_ISP_MAC_CHECK_TAG:
        begin
            enc_dec_ok_ce                       = 1'b1;
            first_cycle_flag_d                  = 1'b1;
            state_ce                            = 1'b1;
        end

        S_ISP_MAC_WRITE_NONCE_TO_RAM:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RAMBUF;

            isap_ram_wr_en                      = 1'b1;
            isap_ram_addr_ce                    = 1'b1;
            isap_ram_addr_d                     = C_NONCE_BASE_ADDR + {cnt_q, 2'b00};

            rctrl.isap_ram_wdata_h_sel          = C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_128;
            rctrl.isap_ram_wdata_l_sel          = C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_128;
            rctrl.scratchpad_128_q_index        = cnt_q[1:0];

            cnt_target                          = C_NUM_TO_STORE_NONCE_TO_RAM;

            if (hsk_done) begin
                cnt_ce                          = 1'b1;
                if (cnt_elapsed) begin
                    rctrl.scratchpad_128_ce     = 1'b1;
                    rctrl.scratchpad_128_d_sel  = C_SCRATCHPAD_128_SEL_TAG;
                    state_ce                    = 1'b1;
                    cnt_d                       = 0;
                end
            end
        end

        S_ISP_MAC_WRITE_TAG_TO_RAM:
        begin
            hsk_start                           = 1'b1;
            hsk_kind                            = C_ISAP_HSK_RAMBUF;

            isap_ram_wr_en                      = 1'b1;
            isap_ram_addr_ce                    = 1'b1;
            isap_ram_addr_d                     = C_TAG_BASE_ADDR + {cnt_q, 2'b00};

            rctrl.isap_ram_wdata_h_sel          = C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_128;
            rctrl.isap_ram_wdata_l_sel          = C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_128;
            rctrl.scratchpad_128_q_index        = cnt_q[1:0];

            cnt_target                          = C_NUM_TO_STORE_TAG_TO_RAM;

            if (hsk_done) begin
                cnt_ce                          = 1'b1;
                first_cycle_flag_d              = 1'b1;
                if (cnt_elapsed) begin
                    state_ce                    = 1'b1;
                    cnt_d                       = 0;
                    enc_dec_ok_ce               = 1'b1;
                    enc_dec_ok_d                = C_ISAP_TAG_VALID;
                end
            end
        end

        S_ISP_GNT_SET:
        begin
            isap_gnt_set                        = 1'b1;
            state_ce                            = 1'b1;
        end

        S_ISP_GNT_CLR:
        begin
            if (op_kind_q == C_ISAP_FSM_OP_ENCRYPT) begin
                if (~encrypt_req) begin
                    isap_gnt_clr                = 1'b1;
                    state_ce                    = 1'b1;
                end
            end else begin
                if (~decrypt_req) begin
                    isap_gnt_clr                = 1'b1;
                    state_ce                    = 1'b1;
                end
            end
        end

        default:
        begin
            bit_flip_err                        = 1'b1;
            state_ce                            = 1'b1;
        end

        endcase;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            curr_state <= S_ISP_IDLE;
        end else begin
            if (state_ce) begin
                curr_state <= next_state;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            cnt_q <= '0;
        end else begin
            if (cnt_ce) begin
                cnt_q <= cnt_d;
            end
        end
    end

    assign cnt_elapsed = (cnt_q == cnt_target) ? 1'b1 : 1'b0;
    assign cnt_zero    = (cnt_q == 8'h00)      ? 1'b1 : 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Text length counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            text_cnt_q <= '0;
        end else begin
            if (text_cnt_clear | text_cnt_increment) begin
                text_cnt_q <= text_cnt_d;
            end
        end
    end

    // Saturate text length to maximal lenght allowable by user. If longer length is given
    // by MCTRL (from user), the excessive data is simply ignored.
    assign text_len_saturated = (text_len > C_MAX_ISAP_TEXT_LEN) ? C_MAX_ISAP_TEXT_LEN : text_len;

    // We need to append at least single padding byte of 0x80, thus, we consider text as fully
    // loaded also when the padding byte was loaded. This situation is +1 compared to saturated
    // test length.
    assign text_cnt_elapsed = (text_cnt_q >= (text_len_saturated + 1)) ? 1'b1 : 1'b0;

    // The moment when we load padding is when we have just loaded the full "text_len".
    assign is_padding_halfword = ((text_cnt_q     == text_len_saturated) ||
                                  (text_cnt_q + 1 == text_len_saturated)) ? 1'b1 : 1'b0;

    assign text_cnt_d = (text_cnt_clear) ? 9'b000000000 : text_cnt_q + 2;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP RAM Address
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            isap_ram_addr <= '0;
        end else begin
            if (isap_ram_addr_ce) begin
                isap_ram_addr <= isap_ram_addr_d;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP grant generation for Main Controller FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            isap_gnt <= '0;
        end else begin
            if (isap_gnt_set) begin
                isap_gnt <= 1'b1;
            end else if (isap_gnt_clr) begin
                isap_gnt <= 1'b0;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // TAG OK flag for Main controller.
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            enc_dec_ok <= C_ISAP_TAG_INVALID;
        end else begin
            if (enc_dec_ok_ce) begin
                enc_dec_ok <= enc_dec_ok_d;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Various other flags
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            first_cycle_flag_q <= '0;
            op_kind_q          <= C_ISAP_FSM_OP_ENCRYPT;
            pad_flag_q         <= '0;
            kbus_error_flag_q  <= '0;
        end else begin
            first_cycle_flag_q <= first_cycle_flag_d;
            op_kind_q          <= op_kind_d;
            pad_flag_q         <= pad_flag_d;
            kbus_error_flag_q  <= kbus_error_flag_d;
        end
    end

endmodule