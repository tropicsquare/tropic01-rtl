/**************************************************************************************************
* Secure Channel Block - Controller FSM
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module scb_controller_fsm import scb_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys_stealed,
        input  logic            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control/Status signals from/to register map
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [3:0]      mode_op,
        input  logic [3:0]      mode_src,
        input  logic [3:0]      mode_dst,
        input  logic            mode_shin,
        input  logic            mode_cidr,
        input  logic            mode_aedr,
        input  logic            mode_xval,
        input  logic            mode_aealg,

        input  logic [1:0]      command_opexec,

        output logic            status_opd_set,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Status signals from out of the core or crypto modules
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            ci_gnt,
        input  logic            kbus_gnt,
        input  logic            sha_256_busy,
        input  logic            aes_gcm_busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals to datapath
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [2:0]      sel_src,
        output logic            sel_xor,
        output logic            sel_xor_val,
        output logic            sel_ra_shift_ci,
        output logic            sel_rb_kbus,
        output logic [2:0]      sel_rc_in,
        output logic            sel_key_src,

        output logic            hsk_hash_ce,
        output logic            k_mask_ce,
        output logic            k_cmd_ce,
        output logic            k_res_ce,
        output logic            ra_ce,
        output logic            rb_ce,
        output logic            rc_ce,
        output logic            rd_ce,
        output logic            re_ce,
        output logic            comp_data_out_ce,
        output logic            aes_gcm_iv_ce,

        output logic            datapath_registers_ce,
        output logic            sha_256_ce,
        output logic            aes_gcm_ce,

        output logic            kbus_req_set,
        output logic            kbus_req_clr,
        output logic [3:0]      cnt,

        output logic            ci_req_set,
        output logic            ci_req_clr,

        output logic            ci_wdata_set,
        output logic            ci_wdata_clr,

        output logic            fsm_rbus_req_set,
        output logic            fsm_rbus_req_clr,
        output logic            fsm_rbus_fresh,
        input  logic            fsm_rbus_gnt,

        output logic            sha_256_hash_init,
        output logic            sha_256_compute_round,

        output logic            aes_gcm_init_computation,
        output logic            aes_gcm_load_ass_data,
        output logic            aes_gcm_load_text,
        output logic            aes_gcm_finish_tag,
        output logic            aes_gcm_enc_dec_block,
        output logic            aes_gcm_op_type,
        output logic            aes_gcm_alg_type,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Remaining signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            bit_flip_err
    );

    typedef enum logic [9:0] {
        S_IDLE                      = 10'b1101101011,

        // OP_MOV or OP_XOR
        S_OP_MOV_XOR                = 10'b1000100010,

        // OP_KRD
        S_OP_KRD_INIT               = 10'b0000011100,
        S_OP_KRD_REQ                = 10'b0011000100,
        S_OP_KRD_GNT                = 10'b1011100001,

        // OP_CI
        S_OP_CI_INIT                = 10'b0101001000,
        S_OP_CI_REQ                 = 10'b0000110111,
        S_OP_CI_GNT                 = 10'b0011111101,

        // OP_SHA
        S_OP_SHA_CTX_CLR_START      = 10'b1101100100,
        S_OP_SHA_CTX_CLR_FINISH     = 10'b1000101101,
        S_OP_SHA_COMPUTE_START      = 10'b0111110011,
        S_OP_SHA_COMPUTE_FINISH     = 10'b1111001101,

        // OP_AES_AI
        S_OP_AES_AI_START           = 10'b1100110001,
        S_OP_AES_AI_FINISH          = 10'b1001001110,

        // OP_AES_AD
        S_OP_AES_AD_START           = 10'b0010001011,
        S_OP_AES_AD_FINISH          = 10'b1110110110,

        // OP_AES_ED
        S_OP_AES_ED_START           = 10'b1111011010,
        S_OP_AES_ED_FINISH          = 10'b0101111110,

        // OP_AES_rw
        S_OP_AES_RW_START           = 10'b0100010010,
        S_OP_AES_RW_FINISH          = 10'b1001010011,

        // OP_AES_TG
        S_OP_AES_TG_START           = 10'b1100011111,
        S_OP_AES_TG_FINISH          = 10'b0110101100,

        // OP_RRD
        S_OP_RRD_INIT               = 10'b0100000101,
        S_OP_RRD_REQ                = 10'b1010010101,
        S_OP_RRD_GNT                = 10'b1110000000
    } t_fsm;

    t_fsm           curr_state;
    t_fsm           next_state;
    logic           curr_state_ce;

    logic [3:0]     cnt_d;
    logic [3:0]     cnt_q;
    logic           cnt_clear;
    logic           cnt_ce;
    logic [3:0]     cnt_target;
    logic           cnt_expired;

    // AES-GCM operation type (encrypt/decrypt)
    logic           aes_gcm_op_type_ce;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin : next_state_proc
        next_state = curr_state;

        case (curr_state)

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Wait for a COMMAND[OPEXEC] to kick-off an action
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_IDLE:
        begin
            if (command_opexec == P_COMPL_ACTIVE) begin
                case (mode_op)
                P_OP_MOV:
                    next_state = S_OP_MOV_XOR;
                P_OP_XOR:
                    next_state = S_OP_MOV_XOR;
                P_OP_KRD:
                    next_state = S_OP_KRD_INIT;
                P_OP_CI:
                    next_state = S_OP_CI_INIT;
                P_OP_SHA:
                    if (mode_shin) begin
                        next_state = S_OP_SHA_CTX_CLR_START;
                    end else begin
                        next_state = S_OP_SHA_COMPUTE_START;
                    end
                P_OP_AES_AI:
                    next_state = S_OP_AES_AI_START;
                P_OP_AES_AD:
                    next_state = S_OP_AES_AD_START;
                P_OP_AES_ED:
                    next_state = S_OP_AES_ED_START;
                P_OP_AES_RW:
                    next_state = S_OP_AES_RW_START;
                P_OP_AES_TG:
                    next_state = S_OP_AES_TG_START;
                P_OP_RRD:
                    next_state = S_OP_RRD_INIT;
                default:
                    next_state = S_IDLE;
                endcase;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_MOV, OP_XOR
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_MOV_XOR:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_KRD
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_KRD_INIT:
            next_state = S_OP_KRD_REQ;

        S_OP_KRD_REQ:
            next_state = S_OP_KRD_GNT;

        S_OP_KRD_GNT:
            if (cnt_expired) begin
                next_state = S_IDLE;
            end else begin
                next_state = S_OP_KRD_REQ;
            end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_CI
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_CI_INIT:
            next_state = S_OP_CI_REQ;

        S_OP_CI_REQ:
            next_state = S_OP_CI_GNT;

        S_OP_CI_GNT:
            if (cnt_expired) begin
                next_state = S_IDLE;
            end else begin
                next_state = S_OP_CI_REQ;
            end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_SHA
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_SHA_CTX_CLR_START:
            next_state = S_OP_SHA_CTX_CLR_FINISH;

        S_OP_SHA_CTX_CLR_FINISH:
            next_state = S_OP_SHA_COMPUTE_START;

        S_OP_SHA_COMPUTE_START:
            next_state = S_OP_SHA_COMPUTE_FINISH;

        S_OP_SHA_COMPUTE_FINISH:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_AES_AI
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_AI_START:
            next_state = S_OP_AES_AI_FINISH;

        S_OP_AES_AI_FINISH:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_AES_AD
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_AD_START:
            next_state = S_OP_AES_AD_FINISH;

        S_OP_AES_AD_FINISH:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_AES_ED
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_ED_START:
            next_state = S_OP_AES_ED_FINISH;

        S_OP_AES_ED_FINISH:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_AES_RW
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_RW_START:
            next_state = S_OP_AES_RW_FINISH;

        S_OP_AES_RW_FINISH:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_AES_TG
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_TG_START:
            next_state = S_OP_AES_TG_FINISH;

        S_OP_AES_TG_FINISH:
            next_state = S_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_RRD
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_RRD_INIT:
            next_state = S_OP_RRD_REQ;

        S_OP_RRD_REQ:
            next_state = S_OP_RRD_GNT;

        S_OP_RRD_GNT:
            if (cnt_expired) begin
                next_state = S_IDLE;
            end else begin
                next_state = S_OP_RRD_REQ;
            end

        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Current state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin : curr_state_proc

        curr_state_ce = 1'b0;

        sel_src = P_SRC_RA;
        sel_xor = '0;
        sel_xor_val = '0;
        sel_ra_shift_ci = '0;
        sel_rb_kbus = '0;
        sel_rc_in = P_RC_D_SEL_SRC;
        sel_key_src = '0;

        hsk_hash_ce = '0;
        k_mask_ce = '0;
        k_cmd_ce = '0;
        k_res_ce = '0;
        ra_ce = '0;
        rb_ce = '0;
        rc_ce = '0;
        rd_ce = '0;
        re_ce = '0;
        comp_data_out_ce = '0;

        cnt_ce = 1'b0;
        cnt_clear = 1'b0;
        cnt_target = '0;

        kbus_req_set = 1'b0;
        kbus_req_clr = 1'b0;

        ci_req_set = 1'b0;
        ci_req_clr = 1'b0;

        ci_wdata_set = 1'b0;
        ci_wdata_clr = 1'b0;

        bit_flip_err = 1'b0;

        fsm_rbus_req_set = 1'b0;
        fsm_rbus_req_clr = 1'b0;
        fsm_rbus_fresh = 1'b0;

        sha_256_hash_init = 1'b0;
        sha_256_compute_round = 1'b0;

        aes_gcm_init_computation = 1'b0;
        aes_gcm_load_ass_data = 1'b0;
        aes_gcm_load_text = 1'b0;
        aes_gcm_finish_tag = 1'b0;
        aes_gcm_enc_dec_block = 1'b0;

        status_opd_set = 1'b0;

        datapath_registers_ce = 1'b0;
        sha_256_ce = 1'b0;
        aes_gcm_ce = 1'b0;

        aes_gcm_op_type_ce = 1'b0;
        aes_gcm_iv_ce = 1'b0;

        case (curr_state)

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Wait till COMMAND[OPEXEC] fires an operation
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_IDLE:
        begin
            if (command_opexec == P_COMPL_ACTIVE) begin
                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Execute OP_MOV or OP_XOR
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_MOV_XOR:
        begin
            curr_state_ce = 1'b1;
            status_opd_set = 1'b1;
            sel_src = mode_src;
            datapath_registers_ce = 1'b1;

            if (mode_op == P_OP_XOR) begin
                sel_xor = 1'b1;
                sel_xor_val = mode_xval;
            end

            case (mode_dst)
            P_DST_RA:               ra_ce = 1'b1;
            P_DST_RB:               rb_ce = 1'b1;
            P_DST_RC:               rc_ce = 1'b1;
            P_DST_RD:               rd_ce = 1'b1;
            P_DST_RE:               re_ce = 1'b1;
            P_DST_HSK_HASH:         hsk_hash_ce = 1'b1;
            P_DST_KCMD:
            begin
                k_cmd_ce = 1'b1;
                sel_xor_val = 1'b1;
                sel_xor = 1'b1;
            end
            P_DST_KRES:
            begin
                k_res_ce = 1'b1;
                sel_xor_val = 1'b1;
                sel_xor = 1'b1;
            end
            P_DST_COMP_DATA_OUT:    comp_data_out_ce = 1'b1;
            endcase;

        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Execute 8x32 bit transfers to read in 256 bit key via KBUS, store to RB
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_KRD_INIT:
        begin
            cnt_ce = 1'b1;
            kbus_req_set = 1'b1;

            curr_state_ce = 1'b1;
        end

        S_OP_KRD_REQ:
        begin
            if (kbus_gnt) begin
                kbus_req_clr = 1'b1;
                // Shift in read data
                sel_rb_kbus = 1'b1;
                rb_ce = 1'b1;
                datapath_registers_ce = 1'b1;

                curr_state_ce = 1'b1;
            end
        end

        S_OP_KRD_GNT:
        begin
            cnt_target = P_NUM_KRD_TRANSFERS;
            if (!kbus_gnt) begin
                if (cnt_expired) begin
                    status_opd_set = 1'b1;
                    cnt_clear = 1'b1;
                end else begin
                    kbus_req_set = 1'b1;
                end

                cnt_ce = 1'b1;
                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Execute 4x32 bit transfers to read/write 128 bits via CI, store to RA
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_CI_INIT:
        begin
            cnt_ce = 1'b1;
            ci_req_set = 1'b1;
            if (mode_cidr) begin
                ci_wdata_set = 1'b1;
                datapath_registers_ce = 1'b1;
            end

            curr_state_ce = 1'b1;
        end

        S_OP_CI_REQ:
        begin
            if (ci_gnt) begin
                ci_req_clr = 1'b1;
                if (mode_cidr) begin
                    ci_wdata_clr = 1'b1;
                end else begin
                    sel_ra_shift_ci = 1'b1;
                    ra_ce = 1'b1;
                end

                datapath_registers_ce = 1'b1;
                curr_state_ce = 1'b1;
            end
        end

        S_OP_CI_GNT:
        begin
            cnt_target = P_NUM_CI_TRANSFERS;
            if (!ci_gnt) begin
                if (cnt_expired) begin
                    status_opd_set = 1'b1;
                    cnt_clear = 1'b1;
                end else begin
                    ci_req_set = 1'b1;
                    if (mode_cidr) begin
                        ci_wdata_set = 1'b1;
                        datapath_registers_ce = 1'b1;
                    end
                end

                cnt_ce = 1'b1;
                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialize and/or compute single round of SHA256, store result to RC
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_SHA_CTX_CLR_START:
        begin
            sha_256_ce = 1'b1;
            sha_256_hash_init = 1'b1;

            curr_state_ce = 1'b1;
        end

        S_OP_SHA_CTX_CLR_FINISH:
        begin
            sha_256_ce = 1'b1;
            if (!sha_256_busy) begin
                curr_state_ce = 1'b1;
            end
        end

        S_OP_SHA_COMPUTE_START:
        begin
            sha_256_ce = 1'b1;
            sha_256_compute_round = 1'b1;

            curr_state_ce = 1'b1;
        end

        S_OP_SHA_COMPUTE_FINISH:
        begin
            sha_256_ce = 1'b1;
            if (!sha_256_busy) begin
                rc_ce = 1'b1;
                sel_rc_in = P_RC_D_SEL_SHA_OUT;
                status_opd_set = 1'b1;
                datapath_registers_ce = 1'b1;

                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialize context of AES-GCM unit and wait until it is done
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_AI_START:
        begin
            aes_gcm_ce = 1'b1;
            aes_gcm_init_computation = 1'b1;
            aes_gcm_op_type_ce = 1'b1;
            aes_gcm_iv_ce = 1'b1;

            if (aes_gcm_alg_type) begin
                sel_key_src = 1'b1; // Use RD as key source
            end

            curr_state_ce = 1'b1;
        end

        S_OP_AES_AI_FINISH:
        begin
            aes_gcm_ce = 1'b1;

            // When computing plain AES, AES GCM computes decrypt key during OP_AES_AI. Thus,
            // it needs correct key on its input
            if (aes_gcm_alg_type) begin
                sel_key_src = 1'b1; // Use RD as key source
            end

            if (!aes_gcm_busy) begin
                status_opd_set = 1'b1;

                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_AES_AD
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_AD_START:
        begin
            aes_gcm_ce = 1'b1;
            aes_gcm_load_ass_data = 1'b1;

            curr_state_ce = 1'b1;
        end

        S_OP_AES_AD_FINISH:
        begin
            aes_gcm_ce = 1'b1;
            if (!aes_gcm_busy) begin
                status_opd_set = 1'b1;

                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_AES_ED
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_ED_START:
        begin
            aes_gcm_ce = 1'b1;
            aes_gcm_load_text = 1'b1;

            curr_state_ce = 1'b1;
        end

        S_OP_AES_ED_FINISH:
        begin
            aes_gcm_ce = 1'b1;
            if (!aes_gcm_busy) begin
                rc_ce = 1'b1;
                sel_rc_in = P_RC_D_SEL_AES_GCM_OUT;
                status_opd_set = 1'b1;
                datapath_registers_ce = 1'b1;

                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_AES_RW
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_RW_START:
        begin
            aes_gcm_ce = 1'b1;
            sel_key_src = 1'b1; // Use RD as key source
            aes_gcm_enc_dec_block = 1'b1;

            curr_state_ce = 1'b1;
        end

        S_OP_AES_RW_FINISH:
        begin
            aes_gcm_ce = 1'b1;
            sel_key_src = 1'b1; // Use RD as key source
            if (!aes_gcm_busy) begin
                rc_ce = 1'b1;
                sel_rc_in = P_RC_D_SEL_AES_GCM_OUT;
                status_opd_set = 1'b1;
                datapath_registers_ce = 1'b1;

                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OP_AES_TG
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_AES_TG_START:
        begin
            aes_gcm_ce = 1'b1;
            aes_gcm_finish_tag = 1'b1;

            curr_state_ce = 1'b1;
        end

        S_OP_AES_TG_FINISH:
        begin
            aes_gcm_ce = 1'b1;
            if (!aes_gcm_busy) begin
                status_opd_set = 1'b1;

                curr_state_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Execute 8 RBUS transfers
        ///////////////////////////////////////////////////////////////////////////////////////////
        S_OP_RRD_INIT:
        begin
            cnt_ce = 1'b1;
            fsm_rbus_req_set = 1'b1;
            fsm_rbus_fresh = 1'b1;

            curr_state_ce = 1'b1;
        end

        S_OP_RRD_REQ:
        begin
            if (fsm_rbus_gnt) begin
                fsm_rbus_req_clr = 1'b1;
                k_mask_ce = 1'b1;
                datapath_registers_ce = 1'b1;

                curr_state_ce = 1'b1;
            end
        end

        S_OP_RRD_GNT:
        begin
            cnt_target = P_NUM_RRD_TRANSFERS;
            if (!fsm_rbus_gnt) begin
                if (cnt_expired) begin
                    status_opd_set = 1'b1;
                    cnt_clear = 1'b1;
                end else begin
                    fsm_rbus_req_set = 1'b1;
                end

                cnt_ce = 1'b1;
                curr_state_ce = 1'b1;
            end
        end

        default:
        begin
            bit_flip_err = 1'b1;

            // Counter resets to zero, therefore before first counting it is zero.
            // In the moment of first KBUS/RBUS/CI transfer, counter is zero. Thus it is used as
            // offset of the transfer. If an error occurs during the transfer, it is better
            // to clear the counter because before next OP, the counter is NOT reset!
            cnt_clear = 1'b1;
        end

        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin : sate_reg_proc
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

    assign cnt_d = (cnt_clear) ? 4'b0000 : (cnt_q + 1);

    assign cnt_expired = (cnt_q == cnt_target) ? 1'b1 : 1'b0;
    assign cnt = cnt_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Caching of AES-GCM operation type
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            aes_gcm_op_type <= '0;
            aes_gcm_alg_type <= '0;
        end else begin
            // AES-GCM unit has inverted polarity of op_type compared to MODE[AEDR]
            if (aes_gcm_op_type_ce) begin
                aes_gcm_op_type <= ~mode_aedr;
                aes_gcm_alg_type <= mode_aealg;
            end else begin
                aes_gcm_op_type <= aes_gcm_op_type;
                aes_gcm_alg_type <= aes_gcm_alg_type;
            end
        end
    end

endmodule

