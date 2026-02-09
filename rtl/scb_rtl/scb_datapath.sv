/**************************************************************************************************
* Secure Channel Block - Datapath
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module scb_datapath import scb_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys_stealed,
        input  logic            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // From controller
        input  logic            sha_256_compute_round,
        input  logic            sha_256_hash_init,

        input  logic            aes_gcm_init_computation,
        input  logic            aes_gcm_load_ass_data,
        input  logic            aes_gcm_load_text,
        input  logic            aes_gcm_finish_tag,
        input  logic            aes_gcm_op_type,
        input  logic            aes_gcm_enc_dec_block,
        input  logic            aes_gcm_alg_type,

        input  logic [2:0]      sel_src,
        input  logic            sel_xor,
        input  logic            sel_xor_val,
        input  logic            sel_ra_shift_ci,
        input  logic            sel_rb_kbus,
        input  logic [2:0]      sel_rc_in,
        input  logic            sel_key_src,

        input  logic            hsk_hash_ce,
        input  logic            k_mask_ce,
        input  logic            k_cmd_ce,
        input  logic            k_res_ce,
        input  logic            ra_ce,
        input  logic            rb_ce,
        input  logic            rc_ce,
        input  logic            rd_ce,
        input  logic            re_ce,
        input  logic            comp_data_out_ce,
        input  logic            aes_gcm_iv_ce,

        input  logic            datapath_registers_ce,
        input  logic            sha_256_ce,
        input  logic            aes_gcm_ce,

        input  logic [3:0]      cnt,

        input  logic            ci_wdata_set,
        input  logic            ci_wdata_clr,

        // To controller
        output logic            sha_256_busy,
        output logic            aes_gcm_busy,

        output logic            aes_gcm_rbus_req,
        input  logic            aes_gcm_rbus_gnt,
        output logic            aes_gcm_rbus_fresh,

        // From register map
        input  logic            mode_aesl,
        input  logic            mode_aeiv,
        input  logic [4:0]      mode_data_size,
        input  logic            mode_force_aes_mask,
        input  logic            mode_aeksz,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        ///////////////////////////////////////////////////////////////////////////////////////////
        // From register map
        input  logic [255:0]    comp_data_in,

        // To register map
        input  logic [31:0]     nonce,
        output logic [255:0]    comp_data_out,
        output logic [255:0]    hsk_hash,
        output logic [127:0]    tag,

        // From outside of the core
        input  logic [31:0]     rbus_data,
        input  logic [31:0]     kbus_rdata,
        output logic [31:0]     kbus_wdata,
        input  logic [31:0]     ci_rdata,
        output logic [31:0]     ci_wdata,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            scan_mode,
        input  logic [31:0]     rubbish,
        output logic            bit_flip_err
    );

    logic                       clk_sys_datapath_registers;
    logic                       clk_sys_sha_256;
    logic                       clk_sys_aes_gcm;

    logic                       datapath_registers_ce_merged;

    // Datapath signals
    logic [255:0]               sha_256_hash_val;
    logic [511:0]               sha_256_message;

    logic [95:0]                aes_gcm_iv;
    logic [7:0][31:0]           aes_gcm_key[2];
    logic [3:0][3:0][7:0]       aes_gcm_text_in;
    logic [3:0][3:0][7:0]       aes_gcm_text_out;

    // Bitflips
    logic                       bit_flip_err_sha_256;
    logic                       bit_flip_err_aes_gcm;
    logic                       bit_flip_err_datapath_regs;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SHA 256 core
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_sha_256_top ts_sha_256_top_inst (
        // Clock and synchronized reset
        .clk                    (clk_sys_sha_256),
        .rst                    (rst),

        // Control and status signals
        .compute_round          (sha_256_compute_round),
        .hash_init              (sha_256_hash_init),
        .busy                   (sha_256_busy),

        // Datapath
        .message                (sha_256_message),
        .hash_val               (sha_256_hash_val),

        // Manufacturing testability
        .scan_mode              (scan_mode),

        // Fault resistance
        .bit_flip_err           (bit_flip_err_sha_256)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AES GCM core
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_aes_gcm_top ts_aes_gcm_top_inst (

        // Clock and synchronized reset
        .clk                    (clk_sys_aes_gcm),
        .rst                    (rst),

        // Control/Status signals
        .init_computation       (aes_gcm_init_computation),
        .op_type                (aes_gcm_op_type),
        .alg_type               (aes_gcm_alg_type),
        .key_len                (mode_aeksz),
        .gcm_load_ass_data      (aes_gcm_load_ass_data),
        .gcm_load_text          (aes_gcm_load_text),
        .gcm_text_length        (mode_data_size),
        .gcm_finish_tag         (aes_gcm_finish_tag),
        .enc_dec_block          (aes_gcm_enc_dec_block),
        .busy                   (aes_gcm_busy),

        // Datapath connections
        .iv                     (aes_gcm_iv),
        .text_in                (aes_gcm_text_in),
        .key_in                 (aes_gcm_key),
        .text_out               (aes_gcm_text_out),

        .rbus_req               (aes_gcm_rbus_req),
        .rbus_gnt               (aes_gcm_rbus_gnt),
        .rbus_fresh             (aes_gcm_rbus_fresh),
        .rbus_data              (rbus_data),

        .tag                    (tag),

        // Other signals
        .rubbish                (rubbish),
        .scan_mode              (scan_mode),
        .aes_force_masks        (mode_force_aes_mask),
        .aes_alert_o            (),
        .bit_flip_err           (bit_flip_err_aes_gcm)
    );



    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Datapath registers
    ///////////////////////////////////////////////////////////////////////////////////////////////
    scb_datapath_registers scb_datapath_registers_inst (

        // Clock and reset
        .clk_sys_stealed        (clk_sys_datapath_registers),
        .rst                    (rst),

        // Control / Status signals
        .mode_aesl              (mode_aesl),
        .mode_aeiv              (mode_aeiv),

        // From controller
        .sel_src                (sel_src),
        .sel_xor                (sel_xor),
        .sel_xor_val            (sel_xor_val),
        .sel_ra_shift_ci        (sel_ra_shift_ci),
        .sel_rb_kbus            (sel_rb_kbus),
        .sel_rc_in              (sel_rc_in),
        .sel_key_src            (sel_key_src),

        .hsk_hash_ce            (hsk_hash_ce),
        .k_mask_ce              (k_mask_ce),
        .k_cmd_ce               (k_cmd_ce),
        .k_res_ce               (k_res_ce),
        .ra_ce                  (ra_ce),
        .rb_ce                  (rb_ce),
        .rc_ce                  (rc_ce),
        .rd_ce                  (rd_ce),
        .re_ce                  (re_ce),
        .comp_data_out_ce       (comp_data_out_ce),
        .aes_gcm_iv_ce          (aes_gcm_iv_ce),

        .ci_wdata_set           (ci_wdata_set),
        .ci_wdata_clr           (ci_wdata_clr),

        .cnt                    (cnt),

        .aes_gcm_op_type        (aes_gcm_op_type),

        // Datapath connections
        .comp_data_in           (comp_data_in),
        .comp_data_out          (comp_data_out),
        .hsk_hash               (hsk_hash),
        .nonce                  (nonce),

        .rbus_data              (rbus_data),
        .kbus_rdata             (kbus_rdata),
        .kbus_wdata             (kbus_wdata),
        .ci_rdata               (ci_rdata),
        .ci_wdata               (ci_wdata),

        .sha_256_hash_val       (sha_256_hash_val),
        .aes_gcm_text_out       (aes_gcm_text_out),

        // To crypto-cores
        .aes_gcm_text_in        (aes_gcm_text_in),
        .aes_gcm_iv             (aes_gcm_iv),
        .aes_gcm_key            (aes_gcm_key),
        .sha_256_message        (sha_256_message),

        // Remaining signals
        .scan_mode              (scan_mode),
        .bit_flip_err           (bit_flip_err_datapath_regs),
        .rubbish                (rubbish)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock gater for each sub-block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign datapath_registers_ce_merged = datapath_registers_ce | aes_gcm_iv_ce;


    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_datapath_registers_inst (
        .clk_in                 (clk_sys_stealed),
        .clk_en                 (datapath_registers_ce_merged),
        .tst_en                 (scan_mode),

        .clk_out                (clk_sys_datapath_registers)
    );

    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_sha_256_inst (
        .clk_in                 (clk_sys_stealed),
        .clk_en                 (sha_256_ce),
        .tst_en                 (scan_mode),

        .clk_out                (clk_sys_sha_256)
    );

    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_aes_gcm_inst (
        .clk_in                 (clk_sys_stealed),
        .clk_en                 (aes_gcm_ce),
        .tst_en                 (scan_mode),

        .clk_out                (clk_sys_aes_gcm)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Merge bit-flip errors
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign bit_flip_err = bit_flip_err_sha_256 |
                          bit_flip_err_aes_gcm |
                          bit_flip_err_datapath_regs;

endmodule

