/**************************************************************************************************
* Secure Channel Block - Controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module scb_controller import scb_pkg::*; (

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
        output logic            status_kberr_hwset,

        input  logic [7:0]      kbus_params_kslot,
        input  logic [7:0]      kbus_params_ktype,
        input  logic [7:0]      kbus_params_koff,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Status signals from crypto modules
        ///////////////////////////////////////////////////////////////////////////////////////////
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

        output logic            sha_256_hash_init,
        output logic            sha_256_compute_round,

        output logic            aes_gcm_init_computation,
        output logic            aes_gcm_load_ass_data,
        output logic            aes_gcm_load_text,
        output logic            aes_gcm_finish_tag,
        output logic            aes_gcm_enc_dec_block,
        output logic            aes_gcm_op_type,
        output logic            aes_gcm_alg_type,

        // AES-GCM core request
        input  logic            aes_gcm_rbus_req,
        output logic            aes_gcm_rbus_gnt,
        input  logic            aes_gcm_rbus_fresh,

        // Counter for addressing
        output logic [3:0]      cnt,

        // CI bus control
        output logic            ci_wdata_set,
        output logic            ci_wdata_clr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // KBUS control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            kbus_req,
        input  logic            kbus_gnt,
        output logic [3:0]      kbus_opcode,
        output logic [7:0]      kbus_type,
        output logic [7:0]      kbus_slot,
        output logic [7:0]      kbus_offset,
        input  logic            kbus_error,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RBUS control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            rbus_req,
        input  logic            rbus_gnt,
        output logic            rbus_fresh,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Command Interface control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            ci_req,
        input  logic            ci_gnt,
        output logic [7:0]      ci_address,
        output logic            ci_write,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Other signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            bit_flip_err,
        input  logic [31:0]     rubbish
    );

    logic           kbus_req_set;
    logic           kbus_req_clr;

    logic           fsm_rbus_req_set;
    logic           fsm_rbus_req_clr;
    logic           fsm_rbus_fresh;
    logic           fsm_rbus_gnt;

    logic           bit_flip_err_fsm;
    logic           bit_flip_err_hsk_handler;

    logic           ci_req_set;
    logic           ci_req_clr;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Main controller FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    scb_controller_fsm scb_controller_fsm_inst (

        // Clock and Reset
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),

        // Control/Status signals from/to register map
        .mode_op                    (mode_op),
        .mode_src                   (mode_src),
        .mode_dst                   (mode_dst),
        .mode_shin                  (mode_shin),
        .mode_cidr                  (mode_cidr),
        .mode_aedr                  (mode_aedr),
        .mode_xval                  (mode_xval),
        .mode_aealg                 (mode_aealg),

        .command_opexec             (command_opexec),

        .status_opd_set             (status_opd_set),

        // Status signals from out of the core or crypto modules
        .kbus_gnt                   (kbus_gnt),
        .ci_gnt                     (ci_gnt),
        .sha_256_busy               (sha_256_busy),
        .aes_gcm_busy               (aes_gcm_busy),

        // Control signals to datapath
        .sel_src                    (sel_src),
        .sel_xor                    (sel_xor),
        .sel_xor_val                (sel_xor_val),
        .sel_ra_shift_ci            (sel_ra_shift_ci),
        .sel_rb_kbus                (sel_rb_kbus),
        .sel_rc_in                  (sel_rc_in),
        .sel_key_src                (sel_key_src),

        .hsk_hash_ce                (hsk_hash_ce),
        .k_mask_ce                  (k_mask_ce),
        .k_cmd_ce                   (k_cmd_ce),
        .k_res_ce                   (k_res_ce),
        .ra_ce                      (ra_ce),
        .rb_ce                      (rb_ce),
        .rc_ce                      (rc_ce),
        .rd_ce                      (rd_ce),
        .re_ce                      (re_ce),
        .comp_data_out_ce           (comp_data_out_ce),
        .aes_gcm_iv_ce              (aes_gcm_iv_ce),

        .datapath_registers_ce      (datapath_registers_ce),
        .sha_256_ce                 (sha_256_ce),
        .aes_gcm_ce                 (aes_gcm_ce),

        .kbus_req_set               (kbus_req_set),
        .kbus_req_clr               (kbus_req_clr),
        .cnt                        (cnt),

        .ci_req_set                 (ci_req_set),
        .ci_req_clr                 (ci_req_clr),
        .ci_wdata_set               (ci_wdata_set),
        .ci_wdata_clr               (ci_wdata_clr),

        .fsm_rbus_req_set           (fsm_rbus_req_set),
        .fsm_rbus_req_clr           (fsm_rbus_req_clr),
        .fsm_rbus_fresh             (fsm_rbus_fresh),
        .fsm_rbus_gnt               (fsm_rbus_gnt),

        .sha_256_hash_init          (sha_256_hash_init),
        .sha_256_compute_round      (sha_256_compute_round),

        .aes_gcm_init_computation   (aes_gcm_init_computation),
        .aes_gcm_load_ass_data      (aes_gcm_load_ass_data),
        .aes_gcm_load_text          (aes_gcm_load_text),
        .aes_gcm_finish_tag         (aes_gcm_finish_tag),
        .aes_gcm_enc_dec_block      (aes_gcm_enc_dec_block),
        .aes_gcm_op_type            (aes_gcm_op_type),
        .aes_gcm_alg_type           (aes_gcm_alg_type),

        // Remaining signals
        .bit_flip_err               (bit_flip_err_fsm)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Handshake handler
    ///////////////////////////////////////////////////////////////////////////////////////////////
    scb_handshake_handler scb_handshake_handler_inst (

        // Clock and Reset
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),

        // Configuration from register map
        .kbus_params_kslot          (kbus_params_kslot),
        .kbus_params_ktype          (kbus_params_ktype),
        .kbus_params_koff           (kbus_params_koff),

        .mode_cidr                  (mode_cidr),

        .status_kberr_hwset         (status_kberr_hwset),

        // Control/Status signals from FSM
        .kbus_req_set               (kbus_req_set),
        .kbus_req_clr               (kbus_req_clr),

        .ci_req_set                 (ci_req_set),
        .ci_req_clr                 (ci_req_clr),

        .fsm_rbus_req_set           (fsm_rbus_req_set),
        .fsm_rbus_req_clr           (fsm_rbus_req_clr),
        .fsm_rbus_fresh             (fsm_rbus_fresh),
        .fsm_rbus_gnt               (fsm_rbus_gnt),

        .cnt                        (cnt),

        // RBUS port from AES-GCM
        .aes_gcm_rbus_req           (aes_gcm_rbus_req),
        .aes_gcm_rbus_gnt           (aes_gcm_rbus_gnt),
        .aes_gcm_rbus_fresh         (aes_gcm_rbus_fresh),

        // Buses to/from outside of SCB
        .kbus_req                   (kbus_req),
        .kbus_gnt                   (kbus_gnt),
        .kbus_opcode                (kbus_opcode),
        .kbus_type                  (kbus_type),
        .kbus_slot                  (kbus_slot),
        .kbus_offset                (kbus_offset),
        .kbus_error                 (kbus_error),

        .rbus_req                   (rbus_req),
        .rbus_gnt                   (rbus_gnt),
        .rbus_fresh                 (rbus_fresh),

        .ci_req                     (ci_req),
        .ci_gnt                     (ci_gnt),
        .ci_address                 (ci_address),
        .ci_write                   (ci_write),

        .bit_flip_err               (bit_flip_err_hsk_handler),
        .rubbish                    (rubbish)
    );

    assign bit_flip_err = bit_flip_err_fsm |
                          bit_flip_err_hsk_handler;

endmodule

