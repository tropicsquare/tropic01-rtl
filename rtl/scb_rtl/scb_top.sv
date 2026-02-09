/**************************************************************************************************
* Secure Channel Block - Top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module scb_top (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reset and clock
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys,
        input  logic            clk_sys_stealed,
        input  logic            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            ahb_hsel,
        input  logic            ahb_hwrite,
        input  logic [15:0]     ahb_haddr,
        input  logic [2:0]      ahb_hsize,
        input  logic [31:0]     ahb_hwdata,
        input  logic [1:0]      ahb_htrans,
        input  logic            ahb_hready,
        output logic            ahb_hready_out,
        output logic [31:0]     ahb_hrdata,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Key Bus (KBUS)
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            kbus_req,
        input  logic            kbus_gnt,
        output logic [31:0]     kbus_wdata,
        input  logic [31:0]     kbus_rdata,
        output logic [3:0]      kbus_opcode,
        output logic [7:0]      kbus_type,
        output logic [7:0]      kbus_slot,
        output logic [7:0]      kbus_offset,
        input  logic            kbus_error,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Random Number Bus (RBUS)
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            rbus_req,
        input  logic            rbus_gnt,
        input  logic [31:0]     rbus_data,
        output logic            rbus_fresh,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Command Interface (CI)
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            ci_req,
        input  logic            ci_gnt,
        output logic [7:0]      ci_address,
        output logic [31:0]     ci_wdata,
        input  logic [31:0]     ci_rdata,
        output logic            ci_write,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interrupts
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            int_scb,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DFT support
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            scan_mode,
        input  logic [31:0]     lock_bus,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [3:0]      scb_rev_code,
        input  logic [31:0]     rubbish,
        output logic            bit_flip_err
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map IOs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [3:0]             mode_op;
    logic [3:0]             mode_src;
    logic [3:0]             mode_dst;
    logic                   mode_cidr;
    logic                   mode_shin;
    logic                   mode_aeiv;
    logic                   mode_aesl;
    logic                   mode_aedr;
    logic                   mode_aeksz;
    logic                   mode_aealg;
    logic                   mode_xval;
    logic [4:0]             mode_data_size;
    logic                   mode_force_aes_mask;

    logic [1:0]             command_opexec;

    logic                   status_opd_set;
    logic                   status_kberr_hwset;

    logic [7:0]             kbus_params_kslot;
    logic [7:0]             kbus_params_ktype;
    logic [7:0]             kbus_params_koff;

    logic [255:0]           comp_data_in;

    logic [31:0]            nonce;
    logic [255:0]           comp_data_out;
    logic [255:0]           hsk_hash;
    logic [127:0]           tag;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Datapath Control signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [2:0]             sel_src;
    logic                   sel_xor;
    logic                   sel_xor_val;
    logic                   sel_ra_shift_ci;
    logic                   sel_rb_kbus;
    logic [2:0]             sel_rc_in;
    logic                   sel_key_src;

    logic                   hsk_hash_ce;
    logic                   k_mask_ce;
    logic                   k_cmd_ce;
    logic                   k_res_ce;
    logic                   ra_ce;
    logic                   rb_ce;
    logic                   rc_ce;
    logic                   rd_ce;
    logic                   re_ce;
    logic                   comp_data_out_ce;
    logic                   aes_gcm_iv_ce;

    logic                   datapath_registers_ce;
    logic                   sha_256_ce;
    logic                   aes_gcm_ce;

    logic                   ci_wdata_set;
    logic                   ci_wdata_clr;

    logic [3:0]             cnt;

    logic                   sha_256_hash_init;
    logic                   sha_256_compute_round;

    logic                   aes_gcm_init_computation;
    logic                   aes_gcm_load_ass_data;
    logic                   aes_gcm_load_text;
    logic                   aes_gcm_finish_tag;
    logic                   aes_gcm_enc_dec_block;
    logic                   aes_gcm_op_type;
    logic                   aes_gcm_alg_type;

    logic                   aes_gcm_rbus_req;
    logic                   aes_gcm_rbus_gnt;
    logic                   aes_gcm_rbus_fresh;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Datapath Status signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                   sha_256_busy;
    logic                   aes_gcm_busy;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Fault injection detection
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                   bit_flip_err_reg_map;
    logic                   bit_flip_err_controller;
    logic                   bit_flip_err_datapath;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    scb_reg_map scb_reg_map_inst (

        // Clock and Reset
        .clk_sys                    (clk_sys),
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),

        // AHB interface
        .ahb_hsel                   (ahb_hsel),
        .ahb_hwrite                 (ahb_hwrite),
        .ahb_haddr                  (ahb_haddr),
        .ahb_hsize                  (ahb_hsize),
        .ahb_hwdata                 (ahb_hwdata),
        .ahb_htrans                 (ahb_htrans),
        .ahb_hready                 (ahb_hready),
        .ahb_hready_out             (ahb_hready_out),
        .ahb_hrdata                 (ahb_hrdata),

        // To register map
        .rev_code                   (scb_rev_code),
        .status_opd_set             (status_opd_set),
        .status_kberr_hwset         (status_kberr_hwset),
        .nonce                      (nonce),
        .comp_data_out              (comp_data_out),
        .hsk_hash                   (hsk_hash),
        .tag                        (tag),

        // From register map
        .mode_op                    (mode_op),
        .mode_src                   (mode_src),
        .mode_dst                   (mode_dst),
        .mode_cidr                  (mode_cidr),
        .mode_shin                  (mode_shin),
        .mode_aeiv                  (mode_aeiv),
        .mode_aesl                  (mode_aesl),
        .mode_aedr                  (mode_aedr),
        .mode_aeksz                 (mode_aeksz),
        .mode_aealg                 (mode_aealg),
        .mode_xval                  (mode_xval),
        .mode_data_size             (mode_data_size),
        .mode_force_aes_mask        (mode_force_aes_mask),

        .command_opexec             (command_opexec),

        .kbus_params_kslot          (kbus_params_kslot),
        .kbus_params_ktype          (kbus_params_ktype),
        .kbus_params_koff           (kbus_params_koff),

        .comp_data_in               (comp_data_in),

        // Interrupt outputs
        .int_scb                    (int_scb),

        // Other signals
        .scan_mode                  (scan_mode),
        .bit_flip_err               (bit_flip_err_reg_map)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Controller
    ///////////////////////////////////////////////////////////////////////////////////////////
    scb_controller scb_controller_inst (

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
        .status_kberr_hwset         (status_kberr_hwset),

        .kbus_params_kslot          (kbus_params_kslot),
        .kbus_params_ktype          (kbus_params_ktype),
        .kbus_params_koff           (kbus_params_koff),

        // Status signals from out of the core or crypto modules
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

        .sha_256_hash_init          (sha_256_hash_init),
        .sha_256_compute_round      (sha_256_compute_round),

        .aes_gcm_init_computation   (aes_gcm_init_computation),
        .aes_gcm_load_ass_data      (aes_gcm_load_ass_data),
        .aes_gcm_load_text          (aes_gcm_load_text),
        .aes_gcm_finish_tag         (aes_gcm_finish_tag),
        .aes_gcm_enc_dec_block      (aes_gcm_enc_dec_block),
        .aes_gcm_op_type            (aes_gcm_op_type),
        .aes_gcm_alg_type           (aes_gcm_alg_type),

        .aes_gcm_rbus_req           (aes_gcm_rbus_req),
        .aes_gcm_rbus_gnt           (aes_gcm_rbus_gnt),
        .aes_gcm_rbus_fresh         (aes_gcm_rbus_fresh),

        .cnt                        (cnt),

        // CI bus control
        .ci_wdata_set               (ci_wdata_set),
        .ci_wdata_clr               (ci_wdata_clr),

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

        // Remaining signals
        .bit_flip_err               (bit_flip_err_controller),
        .rubbish                    (rubbish)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Datapath
    ///////////////////////////////////////////////////////////////////////////////////////////
    scb_datapath scb_datapath_inst (

        // Clock and Reset
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),

        // Control / Status signals
        .sha_256_compute_round      (sha_256_compute_round),
        .sha_256_hash_init          (sha_256_hash_init),

        .aes_gcm_init_computation   (aes_gcm_init_computation),
        .aes_gcm_load_ass_data      (aes_gcm_load_ass_data),
        .aes_gcm_load_text          (aes_gcm_load_text),
        .aes_gcm_finish_tag         (aes_gcm_finish_tag),
        .aes_gcm_enc_dec_block      (aes_gcm_enc_dec_block),
        .aes_gcm_op_type            (aes_gcm_op_type),
        .aes_gcm_alg_type           (aes_gcm_alg_type),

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

        .cnt                        (cnt),

        .ci_wdata_set               (ci_wdata_set),
        .ci_wdata_clr               (ci_wdata_clr),

        // To controller
        .sha_256_busy               (sha_256_busy),
        .aes_gcm_busy               (aes_gcm_busy),

        .aes_gcm_rbus_req           (aes_gcm_rbus_req),
        .aes_gcm_rbus_gnt           (aes_gcm_rbus_gnt),
        .aes_gcm_rbus_fresh         (aes_gcm_rbus_fresh),

        // From register map
        .mode_aesl                  (mode_aesl),
        .mode_aeiv                  (mode_aeiv),
        .mode_data_size             (mode_data_size),
        .mode_force_aes_mask        (mode_force_aes_mask),
        .mode_aeksz                 (mode_aeksz),

        // Datapath connections
        .comp_data_in               (comp_data_in),

        .nonce                      (nonce),
        .comp_data_out              (comp_data_out),
        .hsk_hash                   (hsk_hash),
        .tag                        (tag),

        // From outside of the core
        .rbus_data                  (rbus_data),
        .kbus_rdata                 (kbus_rdata),
        .kbus_wdata                 (kbus_wdata),
        .ci_rdata                   (ci_rdata),
        .ci_wdata                   (ci_wdata),

        // Others
        .scan_mode                  (scan_mode),
        .rubbish                    (rubbish),
        .bit_flip_err               (bit_flip_err_datapath)
    );

    assign bit_flip_err = bit_flip_err_reg_map |
                          bit_flip_err_datapath |
                          bit_flip_err_controller;

endmodule

