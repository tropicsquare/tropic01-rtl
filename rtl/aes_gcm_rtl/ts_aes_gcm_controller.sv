/**************************************************************************************************
***************************************************************************************************
*
*  AES-GCM controller
*
***************************************************************************************************
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_aes_gcm_controller import ts_aes_gcm_pkg::*; import aes_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals from outside
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Initialize computation (clear AES-GCM context)
        input  logic                        init_computation,

        // Type of the operation (0 - Encryption, 1 - Decryption)
        input  logic                        op_type,

        // Algorithm type (0 - AES-GCM, 1 - Plain AES)
        input  logic                        alg_type,

        // Load associated data
        input  logic                        gcm_load_ass_data,

        // Process plaintext or ciphertext
        input  logic                        gcm_load_text,

        // Finalize tag computation
        input  logic                        gcm_finish_tag,

        // Encrypt / Decrypt single block of data by plain AES
        input  logic                        enc_dec_block,

        // Unit is executing calculation
        output logic                        busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals for AES core
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Input Control
        output sp2v_e                       aes_in_valid_i,
        input  sp2v_e                       aes_in_ready_o,

        // Output ready
        input  sp2v_e                       aes_out_valid_o,
        output sp2v_e                       aes_out_ready_i,

        // Encryption request
        output sp2v_e                       aes_crypt_i,
        input  sp2v_e                       aes_crypt_o,

        // PRNG reseed
        output logic                        aes_prng_reseed_i,
        input  logic                        aes_prng_reseed_o,

        // Key clear
        output logic                        aes_key_clear_i,
        input  logic                        aes_key_clear_o,

        // Data out clear
        output logic                        aes_data_out_clear_i,
        input  logic                        aes_data_out_clear_o,

        // Generate decrypt key
        output sp2v_e                       aes_dec_key_gen_i,
        input  sp2v_e                       aes_dec_key_gen_o,

        // AES Core operation type
        output ciph_op_e                    aes_op_i,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control/Status signals to/from RBUS Handler
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        rbh_start,
        output logic                        rbh_fresh,
        input  logic                        rbh_sample,
        input  logic                        rbh_done,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals for GCM pipeline
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Reset whole AES tag pipeline
        output logic                        tag_pipeline_rst,

        // Un-gate output of AES-GCM
        output logic                        aes_state_ungate,

        // Compute multiplication
        output logic                        compute_mult,

        // Preload 32-bits of mask M
        output logic                        load_tag_mask_word,

        // Preload Hash Key H
        output logic                        load_hash_key,

        // Pipeline selectors
        output logic [5:0]                  sel_x_xor_src,
        output logic                        sel_x_d_xored,
        output logic                        sel_u_d,
        output logic                        sel_aes_in_reg_iv,
        output logic                        sel_aes_gcm_next,
        output logic                        sel_output_aes_mask,
        output logic                        sel_aes_text_in,
        output logic                        sel_raw_text_out,

        // Clock enables
        output logic                        aes_state_in_lsb_32_ce,
        output logic                        aes_state_in_msb_96_ce,
        output logic                        aes_state_in_mask_ce,
        output logic                        len_c_ce,
        output logic                        len_a_ce,
        output logic                        u_ce,
        output logic                        x_ce,
        output logic                        text_out_ce,
        output logic                        aes_core_ce,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AES-GCM pipeline is busy
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        busy_pipeline
    );

    // Encoding generated with:
    // $ ./util/design/sparse-fsm-encode.py -d 4 -m 41 -n 11 \
    //      -s 2524657037 --language=sv
    //
    // Hamming distance histogram:
    //
    //  0: --
    //  1: --
    //  2: --
    //  3: --
    //  4: |||||||||||||||||| (36.22%)
    //  5: ||| (6.22%)
    //  6: |||||||||||||||||||| (38.29%)
    //  7: | (2.44%)
    //  8: ||||||| (15.00%)
    //  9:  (0.85%)
    // 10:  (0.98%)
    // 11: --
    //
    // Minimum Hamming distance: 4
    // Maximum Hamming distance: 10
    // Minimum Hamming weight: 2
    // Maximum Hamming weight: 8
    //
    typedef enum logic [10:0] {
        S_IDLE                      = 11'b00101001110,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialization
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Reset the whole pipeline
        S_RST_GCM_PIPELINE          = 11'b00111110100,

        // Load masks
        S_LOAD_MASK_AES_DATA        = 11'b10110010101,
        S_LOAD_MASK_GCM_DATA        = 11'b11111001001,

        // Clear AES core
        S_CLEAR_KEY_AND_DATA_REQ    = 11'b01001100000,
        S_CLEAR_KEY_AND_DATA_GNT    = 11'b11111100111,
        S_RESEED_AES_REQ            = 11'b00001000101,
        S_RESEED_AES_GNT            = 11'b11011111011,

        // AES-GCM - Compute H
        S_COMP_H_INIT               = 11'b00000110010,
        S_COMP_H_AES_OP_REQ         = 11'b01010100110,
        S_COMP_H_AES_OP_GNT         = 11'b10001101100,
        S_COMP_H_FINISH             = 11'b00000101111,

        // AES-GCM - Prepare tag computation registers
        S_INIT_X_AND_U              = 11'b01110011010,

        // AES-GCM - Load IV to AES input state
        S_LOAD_IV                   = 11'b10000011110,

        // Plain AES - Decrypt key gen
        S_GEN_DECRYPT_KEY_1         = 11'b01101101011,
        S_GEN_DECRYPT_KEY_2         = 11'b01000011101,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Processing associated data
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ASS_DATA_ADD_A            = 11'b11000110100,
        S_ASS_DATA_MULT_START       = 11'b10010100001,
        S_ASS_DATA_MULT_FINISH      = 11'b01100101100,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Processing plaintext/ciphertex
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_INCREMENT_GCM_CNT         = 11'b10001110111,
        S_TEXT_AES_OP_REQ           = 11'b10100111000,
        S_TEXT_AES_OP_GNT           = 11'b11101010000,
        S_TEXT_ADD_TEXT_IN          = 11'b00100000011,
        S_TEXT_ADD_TEXT_OUT_1       = 11'b10011000110,
        S_TEXT_ADD_TEXT_OUT_2       = 11'b11010001111,
        S_TEXT_REMASK_1             = 11'b00101011001,
        S_TEXT_REMASK_2             = 11'b01100110111,
        S_TEXT_MULT_START           = 11'b01011000011,
        S_TEXT_MULT_FINISH          = 11'b01011001100,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Tag finalization
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_ADD_LEN_ENCODE        = 11'b11101011111,
        S_TAG_MULT_START            = 11'b10110101110,
        S_TAG_MULT_FINISH           = 11'b10001001011,
        S_TAG_RELOAD_IV             = 11'b11000101010,
        S_TAG_AES_OP_REQ            = 11'b11000010011,
        S_TAG_AES_OP_GNT            = 11'b00011101010,
        S_TAG_FINISH_1              = 11'b00000001000,
        S_TAG_FINISH_2              = 11'b01001010110,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Plain AES block processing
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ED_INIT                   = 11'b10011011000,
        S_ED_AES_OP_REQ             = 11'b10101100010,
        S_ED_AES_OP_GNT             = 11'b11100000110,
        S_ED_REMASK                 = 11'b00011011111
    } t_aes_gcm_fsm;

    t_aes_gcm_fsm                curr_state;
    t_aes_gcm_fsm                next_state;
    logic                        curr_state_ce;

    logic                        busy_set;
    logic                        busy_clr;

    logic                        aes_state_ungate_d;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registered version of input control signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                        init_computation_q;
    logic                        gcm_load_ass_data_q;
    logic [2:0]                  mask_type_q;
    logic                        gcm_load_text_q;
    logic                        gcm_finish_tag_q;
    logic                        enc_dec_block_q;
    logic                        op_type_q;
    logic                        alg_type_q;

    logic [6:0]                  cnt_d;
    logic [6:0]                  cnt_q;
    logic                        cnt_ce;
    logic                        cnt_is_zero;

    logic                        aes_key_clear_req_set;
    logic                        aes_key_clear_req_clr;

    logic                        aes_data_out_clear_req_set;
    logic                        aes_data_out_clear_req_clr;

    logic                        aes_prng_reseed_i_req_set;
    logic                        aes_prng_reseed_i_req_clr;

    sp2v_e                       aes_in_valid_set;
    sp2v_e                       aes_in_valid_clr;

    sp2v_e                       aes_out_ready_i_set;
    sp2v_e                       aes_out_ready_i_clr;

    sp2v_e                       aes_dec_key_gen_i_set;
    sp2v_e                       aes_dec_key_gen_i_clr;

    sp2v_e                       aes_crypt_i_d;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registering input signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            init_computation_q <= '0;
            gcm_load_ass_data_q <= '0;
            gcm_load_text_q <= '0;
            gcm_finish_tag_q <= '0;
            enc_dec_block_q <= '0;
            op_type_q <= '0;
            alg_type_q <= '0;
        end else begin
            init_computation_q <= init_computation;
            gcm_load_ass_data_q <= gcm_load_ass_data;
            gcm_load_text_q <= gcm_load_text;
            gcm_finish_tag_q <= gcm_finish_tag;
            enc_dec_block_q <= enc_dec_block;
            op_type_q <= op_type;
            alg_type_q <= alg_type;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (curr_state)
        S_IDLE:
        begin
            if (init_computation_q) begin
                next_state = S_RST_GCM_PIPELINE;
            end else if (gcm_load_ass_data_q) begin
                next_state = S_ASS_DATA_ADD_A;
            end else if (gcm_load_text_q) begin
                next_state = S_INCREMENT_GCM_CNT;
            end else if (gcm_finish_tag_q) begin
                next_state = S_TAG_ADD_LEN_ENCODE;
            end else if (enc_dec_block_q) begin
                next_state = S_ED_INIT;
            end else begin
                next_state = curr_state;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialization
        ///////////////////////////////////////////////////////////////////////////////////////////
        ///////////////////////////////////////////////////////////////////////////////////////////

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reset the whole pipeline
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_RST_GCM_PIPELINE:
            next_state = S_LOAD_MASK_AES_DATA;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Load Masks
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_LOAD_MASK_AES_DATA:
            // Do not load GCM tag mask M for plain AES -> Not needed
            if (alg_type_q) begin
                next_state = S_CLEAR_KEY_AND_DATA_REQ;
            end else begin
                next_state = S_LOAD_MASK_GCM_DATA;
            end

        S_LOAD_MASK_GCM_DATA:
            next_state = S_CLEAR_KEY_AND_DATA_REQ;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clear the AES core
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_CLEAR_KEY_AND_DATA_REQ:
            next_state = S_CLEAR_KEY_AND_DATA_GNT;

        S_CLEAR_KEY_AND_DATA_GNT:
            next_state = S_RESEED_AES_REQ;

        S_RESEED_AES_REQ:
            next_state = S_RESEED_AES_GNT;

        S_RESEED_AES_GNT:
            // Initialize H compute only for GCM mode of operation
            if (alg_type_q) begin
                if (op_type_q) begin
                    next_state = S_GEN_DECRYPT_KEY_1;
                end else begin
                    next_state = S_IDLE;
                end
            end else begin
                next_state = S_COMP_H_INIT;
            end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute H
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_COMP_H_INIT:
            next_state = S_COMP_H_AES_OP_REQ;

        S_COMP_H_AES_OP_REQ:
            next_state = S_COMP_H_AES_OP_GNT;

        S_COMP_H_AES_OP_GNT:
            next_state = S_COMP_H_FINISH;

        S_COMP_H_FINISH:
            next_state = S_INIT_X_AND_U;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialize X and U registers by mask
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_INIT_X_AND_U:
            next_state = S_LOAD_IV;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Load IV to AES input state
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_LOAD_IV:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Generate decrypt key for plain AES operation
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_GEN_DECRYPT_KEY_1:
            next_state = S_GEN_DECRYPT_KEY_2;

        S_GEN_DECRYPT_KEY_2:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Processing associated data
        ///////////////////////////////////////////////////////////////////////////////////////////
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ASS_DATA_ADD_A:
            next_state = S_ASS_DATA_MULT_START;

        S_ASS_DATA_MULT_START:
            next_state = S_ASS_DATA_MULT_FINISH;

        S_ASS_DATA_MULT_FINISH:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Processing plaintext/ciphertext
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_INCREMENT_GCM_CNT:
            next_state = S_TEXT_AES_OP_REQ;

        S_TEXT_AES_OP_REQ:
            next_state = S_TEXT_AES_OP_GNT;

        S_TEXT_AES_OP_GNT:
            // For encryption, we need to add to tag computation the output (ciphertext is output)
            // For decryption, we need to add to tag computation the input (ciphertext is input)
            if (op_type_q) begin
                next_state = S_TEXT_ADD_TEXT_IN;
            end else begin
                next_state = S_TEXT_ADD_TEXT_OUT_1;
            end

        S_TEXT_ADD_TEXT_IN:
            next_state = S_TEXT_MULT_START;

        S_TEXT_ADD_TEXT_OUT_1:
            next_state = S_TEXT_ADD_TEXT_OUT_2;

        S_TEXT_ADD_TEXT_OUT_2:
            next_state = S_TEXT_REMASK_1;

        S_TEXT_REMASK_1:
            next_state = S_TEXT_REMASK_2;

        S_TEXT_REMASK_2:
            next_state = S_TEXT_MULT_START;

        S_TEXT_MULT_START:
            next_state = S_TEXT_MULT_FINISH;

        S_TEXT_MULT_FINISH:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Finalizing tag computation
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_ADD_LEN_ENCODE:
            next_state = S_TAG_MULT_START;

        S_TAG_MULT_START:
            next_state = S_TAG_MULT_FINISH;

        S_TAG_MULT_FINISH:
            next_state = S_TAG_RELOAD_IV;

        S_TAG_RELOAD_IV:
            next_state = S_TAG_AES_OP_REQ;

        S_TAG_AES_OP_REQ:
            next_state = S_TAG_AES_OP_GNT;

        S_TAG_AES_OP_GNT:
            next_state = S_TAG_FINISH_1;

        S_TAG_FINISH_1:
            next_state = S_TAG_FINISH_2;

        S_TAG_FINISH_2:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Plain encrypt / decrypt
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ED_INIT:
            next_state = S_ED_AES_OP_REQ;

        S_ED_AES_OP_REQ:
            next_state = S_ED_AES_OP_GNT;

        S_ED_AES_OP_GNT:
            next_state = S_ED_REMASK;

        S_ED_REMASK:
            next_state = S_IDLE;

        default:
            next_state = S_IDLE;

        endcase
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Current state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        curr_state_ce = 1'b0;

        cnt_ce = 1'b0;
        cnt_d = cnt_q - 1;

        rbh_start = 1'b0;
        rbh_fresh = 1'b0;

        aes_state_in_mask_ce = '0;
        load_tag_mask_word = '0;

        aes_key_clear_req_set = '0;
        aes_key_clear_req_clr = '0;

        aes_data_out_clear_req_set = '0;
        aes_data_out_clear_req_clr = '0;

        aes_out_ready_i_set = SP2V_LOW;
        aes_out_ready_i_clr = SP2V_LOW;

        aes_dec_key_gen_i_set = SP2V_LOW;
        aes_dec_key_gen_i_clr = SP2V_LOW;

        aes_prng_reseed_i_req_set = '0;
        aes_prng_reseed_i_req_clr = '0;

        busy_clr = '0;

        aes_in_valid_set = SP2V_LOW;
        aes_in_valid_clr = SP2V_LOW;

        aes_state_in_lsb_32_ce = '0;
        aes_state_in_msb_96_ce = '0;

        aes_crypt_i_d = SP2V_LOW;

        load_hash_key = '0;
        aes_state_ungate_d = aes_state_ungate;
        compute_mult = '0;
        text_out_ce = '0;
        len_c_ce = '0;
        len_a_ce = '0;

        u_ce = '0;
        x_ce = '0;

        sel_u_d = '0;
        sel_x_d_xored = '0;
        sel_x_xor_src = P_SEL_X_TEXT_IN;
        sel_aes_in_reg_iv = '0;
        sel_aes_gcm_next = '0;
        sel_output_aes_mask = '0;
        sel_aes_text_in = '0;
        sel_raw_text_out = '0;

        tag_pipeline_rst = '0;

        aes_core_ce = '0;

        case (curr_state)

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Wait for an input to kick-off an action
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_IDLE:
        begin
            if (init_computation_q) begin
                tag_pipeline_rst = 1'b1;
            end

            if (init_computation_q | gcm_load_ass_data_q | gcm_load_text_q |
                gcm_finish_tag_q | enc_dec_block_q) begin
                curr_state_ce = 1'b1;
            end

            if (gcm_load_ass_data_q) begin
                len_a_ce = 1'b1;
            end

            if (gcm_load_text_q) begin
                len_c_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reset GCM pipeline
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_RST_GCM_PIPELINE:
        begin
            cnt_d = P_NUM_TO_LOAD_AES_DATA_MASK;
            cnt_ce = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Load 4 x 32 bits of AES data mask
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_LOAD_MASK_AES_DATA:
        begin
            rbh_start = 1'b1;
            if (cnt_q == P_NUM_TO_LOAD_AES_DATA_MASK) begin
                rbh_fresh = 1'b1;
            end

            if (rbh_done) begin
                cnt_ce = 1'b1;

                if (cnt_is_zero) begin
                    curr_state_ce = 1'b1;
                    cnt_d = P_NUM_TO_LOAD_GCM_DATA_MASK;

                    // For plain AES goes directly to AES Core clear!
                    if (alg_type_q) begin
                        aes_in_valid_set = SP2V_HIGH;
                        aes_key_clear_req_set = 1'b1;
                        aes_data_out_clear_req_set = 1'b1;
                    end
                end
            end

            if (rbh_sample) begin
                aes_state_in_mask_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Load 4 x 32 bits of GCM mask (M)
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_LOAD_MASK_GCM_DATA:
        begin
            rbh_start = 1'b1;
            if (rbh_done) begin
                cnt_ce = 1'b1;

                if (cnt_is_zero) begin
                    curr_state_ce = 1'b1;
                    aes_in_valid_set = SP2V_HIGH;
                    aes_key_clear_req_set = 1'b1;
                    aes_data_out_clear_req_set = 1'b1;
                end
            end

            if (rbh_sample) begin
                load_tag_mask_word = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clear key register and data in AES Core
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_CLEAR_KEY_AND_DATA_REQ:
        begin
            aes_core_ce = 1'b1;
            if (aes_out_valid_o == SP2V_HIGH) begin
                aes_out_ready_i_set = SP2V_HIGH;
                curr_state_ce = 1'b1;
                aes_in_valid_clr = SP2V_HIGH;
            end
        end

        S_CLEAR_KEY_AND_DATA_GNT:
        begin
            curr_state_ce = 1'b1;
            aes_core_ce = 1'b1;

            aes_key_clear_req_clr = 1'b1;
            aes_data_out_clear_req_clr = 1'b1;

            aes_in_valid_set = SP2V_HIGH;
            aes_prng_reseed_i_req_set = 1'b1;

            aes_out_ready_i_clr = SP2V_HIGH;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reseed PRNG in AES Core
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_RESEED_AES_REQ:
        begin
            aes_core_ce = 1'b1;
            if (aes_prng_reseed_o) begin
                curr_state_ce = 1'b1;
                aes_prng_reseed_i_req_clr = 1'b1;
                aes_out_ready_i_set = SP2V_HIGH;
            end
        end

        S_RESEED_AES_GNT:
        begin
            aes_core_ce = 1'b1;
            if (aes_out_valid_o == SP2V_HIGH) begin
                curr_state_ce = 1'b1;
                aes_in_valid_clr = SP2V_HIGH;
                aes_out_ready_i_clr = SP2V_HIGH;

                // Launch decrypt key generation for plain AES round
                if (alg_type_q & op_type_q) begin
                    aes_in_valid_set = SP2V_HIGH;
                    aes_dec_key_gen_i_set = SP2V_HIGH;
                end

                // Finish when not going to generate decrypt key
                if (alg_type_q & !op_type_q) begin
                    busy_clr = 1'b1;
                end
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Apply mask to 128 zero bits of AES GCM input
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_COMP_H_INIT:
        begin
            aes_state_in_lsb_32_ce = 1'b1;
            aes_state_in_msb_96_ce = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute AES
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_COMP_H_AES_OP_REQ:
        begin
            aes_core_ce = 1'b1;
            aes_crypt_i_d = SP2V_HIGH;
            aes_in_valid_set = SP2V_HIGH;
            curr_state_ce = 1'b1;
        end

        S_COMP_H_AES_OP_GNT:
        begin
            aes_core_ce = 1'b1;
            aes_in_valid_clr = SP2V_HIGH;
            if (aes_out_valid_o == SP2V_HIGH) begin
                aes_crypt_i_d = SP2V_LOW;
                aes_state_ungate_d = 1'b1;
                aes_out_ready_i_set = SP2V_HIGH;
                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Store the H into a register in pipeline
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_COMP_H_FINISH:
        begin
            aes_core_ce = 1'b1;
            aes_out_ready_i_clr = SP2V_HIGH;
            aes_state_ungate_d = 1'b0;
            load_hash_key = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Preload X and U registers by mask M
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_INIT_X_AND_U:
        begin
            u_ce = 1'b1;
            x_ce = 1'b1;

            sel_u_d = 1'b1;
            sel_x_xor_src = P_SEL_X_M;
            sel_x_d_xored = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Load initialization vector
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_LOAD_IV:
        begin
            aes_state_in_lsb_32_ce = 1'b1;
            aes_state_in_msb_96_ce = 1'b1;
            sel_aes_in_reg_iv = 1'b1;

            busy_clr = 1'b1;
            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Generate decrypt key for plain AES operation
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_GEN_DECRYPT_KEY_1:
        begin
            aes_core_ce = 1'b1;
            if (aes_out_valid_o == SP2V_HIGH) begin
                aes_in_valid_clr = SP2V_HIGH;
                aes_dec_key_gen_i_clr = SP2V_HIGH;
                aes_out_ready_i_set = SP2V_HIGH;

                curr_state_ce = 1'b1;
            end
        end

        S_GEN_DECRYPT_KEY_2:
        begin
            aes_core_ce = 1'b1;
            aes_out_ready_i_clr = SP2V_HIGH;

            busy_clr = 1'b1;
            curr_state_ce = 1'b1;
        end


        ///////////////////////////////////////////////////////////////////////////////////////////
        // Add Associated data A to register X
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ASS_DATA_ADD_A:
        begin
            x_ce = 1'b1;
            sel_x_xor_src = P_SEL_X_TEXT_IN;
            sel_x_d_xored = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Multiply content of U and X (both) by H
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ASS_DATA_MULT_START:
        begin
            compute_mult = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Wait until multiply is done, store result/mask to X/U
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ASS_DATA_MULT_FINISH:
        begin
            if (!busy_pipeline) begin
                x_ce = 1'b1;
                u_ce = 1'b1;

                busy_clr = 1'b1;
                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Increment initialization vector by 1
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_INCREMENT_GCM_CNT:
        begin
            aes_state_in_lsb_32_ce = 1'b1;
            sel_aes_gcm_next = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Kick-off encryption
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TEXT_AES_OP_REQ:
        begin
            aes_core_ce = 1'b1;
            aes_crypt_i_d = SP2V_HIGH;
            aes_in_valid_set = SP2V_HIGH;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Wait for encryption to finish, ungate its output when done and sample output mask
        // This computes plaintext/ciphertext
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TEXT_AES_OP_GNT:
        begin
            aes_core_ce = 1'b1;
            aes_in_valid_clr = SP2V_HIGH;
            if (aes_out_valid_o == SP2V_HIGH) begin
                aes_crypt_i_d = SP2V_LOW;
                aes_state_ungate_d = 1'b1;
                aes_out_ready_i_set = SP2V_HIGH;

                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Add text_in (encryption, text_in=ciphertext) to X register
        // Load AES output to text_out register
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TEXT_ADD_TEXT_IN:
        begin
            aes_core_ce = 1'b1;
            aes_out_ready_i_clr = SP2V_HIGH;
            text_out_ce = 1'b1;
            x_ce = 1'b1;
            sel_x_d_xored = 1'b1;
            sel_x_xor_src = P_SEL_X_TEXT_IN;
            aes_state_ungate_d = 1'b0;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Load AES output to text_out register
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TEXT_ADD_TEXT_OUT_1:
        begin
            aes_core_ce = 1'b1;
            aes_out_ready_i_clr = SP2V_HIGH;
            text_out_ce = 1'b1;
            aes_state_ungate_d = 1'b0;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Add text_out to X register
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TEXT_ADD_TEXT_OUT_2:
        begin
            x_ce = 1'b1;
            sel_x_d_xored = 1'b1;
            sel_x_xor_src = P_SEL_X_TEXT_OUT;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Unmask AES data input and sample next data mask from AES Core
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TEXT_REMASK_1:
        begin
            // Unmask data input
            aes_state_in_lsb_32_ce = 1'b1;
            aes_state_in_msb_96_ce = 1'b1;

            // Store new mask
            aes_state_in_mask_ce = 1'b1;
            sel_output_aes_mask = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Mask the input data again by new mask
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TEXT_REMASK_2:
        begin
            // Mask data input
            aes_state_in_lsb_32_ce = 1'b1;
            aes_state_in_msb_96_ce = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute multiplication
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TEXT_MULT_START:
        begin
            compute_mult = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Wait until multiplication is computed store its result/mask back to X/U
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TEXT_MULT_FINISH:
        begin
            if (!busy_pipeline) begin
                x_ce = 1'b1;
                u_ce = 1'b1;

                busy_clr = 1'b1;
                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Add len(A) || len(C) to X register
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_ADD_LEN_ENCODE:
        begin
            x_ce = 1'b1;
            sel_x_d_xored = 1'b1;
            sel_x_xor_src = P_SEL_X_LEN_ENCODE;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Kick-off last multiplication
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_MULT_START:
        begin
            compute_mult = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Finish last multiplication and store the result/mask back to register X
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_MULT_FINISH:
        begin
            if (!busy_pipeline) begin
                curr_state_ce = 1'b1;
                x_ce = 1'b1;
                u_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reload the original initialization vector (needed to compute last add value)
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_RELOAD_IV:
        begin
            sel_aes_in_reg_iv = 1'b1;
            aes_state_in_lsb_32_ce = 1'b1;
            aes_state_in_msb_96_ce = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Start AES encryption of the dummy counter value
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_AES_OP_REQ:
        begin
            aes_core_ce = 1'b1;
            aes_crypt_i_d = SP2V_HIGH;
            aes_in_valid_set = SP2V_HIGH;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Wait till encryption is done
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_AES_OP_GNT:
        begin
            aes_core_ce = 1'b1;
            aes_in_valid_clr = SP2V_HIGH;
            if (aes_out_valid_o == SP2V_HIGH) begin
                aes_crypt_i_d = SP2V_LOW;
                aes_state_ungate_d = 1'b1;
                aes_out_ready_i_set = SP2V_HIGH;

                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Add encryption result to X
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_FINISH_1:
        begin
            aes_state_ungate_d = 1'b0;
            aes_core_ce = 1'b1;
            x_ce = 1'b1;
            sel_x_d_xored = 1'b1;
            sel_x_xor_src = P_SEL_X_AES_OUT;
            aes_out_ready_i_clr = SP2V_HIGH;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Unmask the resulting tag (Add U to X register)
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_TAG_FINISH_2:
        begin
            x_ce = 1'b1;
            sel_x_d_xored = 1'b1;
            sel_x_xor_src = P_SEL_X_U;

            busy_clr = 1'b1;
            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Store the input text into AES input data register (masks the data too)
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ED_INIT:
        begin
            sel_aes_text_in = 1'b1;
            aes_state_in_lsb_32_ce = 1'b1;
            aes_state_in_msb_96_ce = 1'b1;

            curr_state_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute plain AES round
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_ED_AES_OP_REQ:
        begin
            aes_crypt_i_d = SP2V_HIGH;
            aes_in_valid_set = SP2V_HIGH;
            aes_core_ce = 1'b1;

            curr_state_ce = 1'b1;
        end

        S_ED_AES_OP_GNT:
        begin
            aes_core_ce = 1'b1;
            aes_in_valid_clr = SP2V_HIGH;

            if (aes_out_valid_o == SP2V_HIGH) begin
                aes_crypt_i_d = SP2V_LOW;
                aes_state_ungate_d = 1'b1;
                aes_out_ready_i_set = SP2V_HIGH;
                curr_state_ce = 1'b1;
            end
        end

        S_ED_REMASK:
        begin
            // Sample the output data from AES Core to Text out register
            aes_core_ce = 1'b1;
            sel_raw_text_out = 1'b1;
            text_out_ce = 1'b1;
            aes_state_ungate_d = 1'b0;

            aes_out_ready_i_clr = SP2V_HIGH;

            // Store new mask - We don't need to unmask the data here first since we don't
            // need to keep the data in AES input text register! Thus we may make the current
            // content of AES Core input register invalid since for next OP_AES_RW we load the
            // whole input register again!
            aes_state_in_mask_ce = 1'b1;
            sel_output_aes_mask = 1'b1;

            curr_state_ce = 1'b1;
            busy_clr = 1'b1;
        end

        default:
            curr_state_ce = 1'b1;

        endcase

    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            curr_state <= S_IDLE;
        end else begin
            if (curr_state_ce) begin
                curr_state <= next_state;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            cnt_q <= '0;
        end else begin
            if (cnt_ce) begin
                cnt_q <= cnt_d;
            end
        end
    end

    assign cnt_is_zero = (cnt_q == {7{1'b0}});


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Busy indication
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign busy_set = init_computation | gcm_load_ass_data | gcm_load_text |
                      gcm_finish_tag | enc_dec_block;

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            busy <= '0;
        end else begin
            if (busy_set) begin
                busy <= 1'b1;
            end else if (busy_clr) begin
                busy <= 1'b0;
            end else begin
                busy <= busy;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Control signals for AES core
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            aes_key_clear_i <= '0;
            aes_data_out_clear_i <= '0;
            aes_in_valid_i <= SP2V_LOW;
            aes_prng_reseed_i <= '0;
            aes_out_ready_i <= SP2V_LOW;
            aes_crypt_i <= SP2V_LOW;
            aes_state_ungate <= 1'b0;
            aes_dec_key_gen_i <= SP2V_LOW;
        end else begin

            if (aes_key_clear_req_set) begin
                aes_key_clear_i <= 1'b1;
            end else if (aes_key_clear_req_clr) begin
                aes_key_clear_i <= 1'b0;
            end else begin
                aes_key_clear_i <= aes_key_clear_i;
            end

            if (aes_data_out_clear_req_set) begin
                aes_data_out_clear_i <= 1'b1;
            end else if (aes_data_out_clear_req_clr) begin
                aes_data_out_clear_i <= 1'b0;
            end else begin
                aes_data_out_clear_i <= aes_data_out_clear_i;
            end

            if (aes_in_valid_set == SP2V_HIGH) begin
                aes_in_valid_i <= SP2V_HIGH;
            end else if (aes_in_valid_clr == SP2V_HIGH) begin
                aes_in_valid_i <= SP2V_LOW;
            end else begin
                aes_in_valid_i <= aes_in_valid_i;
            end

            if (aes_prng_reseed_i_req_set) begin
                aes_prng_reseed_i <= 1'b1;
            end else if (aes_prng_reseed_i_req_clr) begin
                aes_prng_reseed_i <= 1'b0;
            end else begin
                aes_prng_reseed_i <= aes_prng_reseed_i;
            end

            if (aes_out_ready_i_set == SP2V_HIGH ) begin
                aes_out_ready_i <= SP2V_HIGH;
            end else if (aes_out_ready_i_clr == SP2V_HIGH) begin
                aes_out_ready_i <= SP2V_LOW;
            end else begin
                aes_out_ready_i <= aes_out_ready_i;
            end

            if (aes_dec_key_gen_i_set == SP2V_HIGH) begin
                aes_dec_key_gen_i <= SP2V_HIGH;
            end else if (aes_dec_key_gen_i_clr == SP2V_HIGH) begin
                aes_dec_key_gen_i <= SP2V_LOW;
            end else begin
                aes_dec_key_gen_i <= aes_dec_key_gen_i;
            end

            aes_crypt_i <= aes_crypt_i_d;
            aes_state_ungate <= aes_state_ungate_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Set direction of encrypt for AES core
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        // For plain aes -> Need to choose between encrypt and decrypt
        if (alg_type_q) begin
            if (op_type_q) begin
                aes_op_i = CIPH_INV;
            end else begin
                aes_op_i = CIPH_FWD;
            end

        // For AES-GCM, the AES cipher core always operates in encrypt regime
        end else begin
            aes_op_i = CIPH_FWD;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on

endmodule

