/**************************************************************************************************
* FLASH subsystem register map
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_reg_map import fss_pkg::*;(

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk_sys                         ,
        input  logic                        rst                             ,
        input  logic                        scan_mode                       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB Bus
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                 rm_ahb_hwdata                   ,
        input  logic                        rm_ahb_hsel                     ,
        input  logic                        rm_ahb_hwrite                   ,
        input  logic [C_RM_ADDR_WIDTH -1:0] rm_ahb_haddr                    ,
        input  logic [2:0]                  rm_ahb_hsize                    ,
        input  logic [1:0]                  rm_ahb_htrans                   ,
        input  logic                        rm_ahb_hready_in                ,

        output logic                        rm_ahb_hready                   ,
        output logic [31:0]                 rm_ahb_hrdata                   ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map inputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [15:0]                 block_id_id_code_w              ,
        input  logic [3:0]                  block_id_rev_code_w             ,

        input  logic                        status_active_w                 ,
        input  logic                        status_idle_w                   ,
        input  logic                        status_trim_sts_w               ,
        input  logic                        status_op_auth_err_hwset        ,
        input  logic                        status_op_done_hwset            ,
        input  logic                        status_decrypt_err_hwset        ,
        input  logic                        status_encrypt_err_hwset        ,
        input  logic                        status_verf_err_hwset           ,
        input  logic                        status_ecc_sec_f_hwset          ,
        input  logic                        status_ecc_ded_f_hwset          ,
        input  logic                        status_vt_rec_hwset             ,
        input  logic                        status_ecc_sec_r_hwset          ,
        input  logic                        status_ecc_ded_r_hwset          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        config_fss_en                   ,
        output logic                        config_drr_en                   ,
        output logic [2:0]                  config_page                     ,
        output logic                        config_ecc_en                   ,
        output logic                        config_vta_en                   ,
        output logic [1:0]                  config_read_mode                ,
        output logic                        config_tmen                     ,
        output logic [1:0]                  config_debug_en                 ,

        output logic [1:0]                  command_prog_one                ,
        output logic [1:0]                  command_sector_erase            ,
        output logic [1:0]                  command_block_erase             ,
        output logic [1:0]                  command_chip_erase              ,
        output logic [1:0]                  command_verf_erase              ,
        output logic [1:0]                  command_prog_raw                ,
        output logic [1:0]                  command_prog_enc                ,
        output logic [1:0]                  command_read_to_ram             ,
        output logic [1:0]                  command_read_decrypt            ,
        output logic [1:0]                  command_flush_ram               ,
        output logic [1:0]                  command_do_trim                 ,
        output logic [1:0]                  command_do_hck                  ,
        output logic [1:0]                  command_do_sec_ref              ,

        output logic [31:0]                 rm_prog_data                    ,
        output logic [18:0]                 rm_address                      ,

        output logic [7:0]                  timing_course_10ns              ,
        output logic [15:0]                 timing_course_1us               ,

        output t_flash_timing               timing                          ,

        output t_flash_ctrl_sigs            debug_sigs                      ,
        output logic [16:0]                 debug_addr                      ,
        output logic [38:0]                 debug_data_in                   ,
        input  logic [38:0]                 debug_data_out                  ,


        output logic [127:0]                rm_prog_mask                    ,

        output logic [3:0]                  sector_scram [7]                ,
        output logic [3:0]                  page_scram   [10]               ,

        output logic [127:0]                isap_nonce                      ,
        output logic [7:0]                  isap_cfg_ktype                  ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Other signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        int_fss                         ,
        output logic                        bit_flip_err

    );

    // Register map clocking
    logic            reg_map_clk_en_reg_map         ;
    logic            clk_sys_reg_map                ;
    logic            clk_en_command                 ;

    // Interrupt generation statuses + enable
    logic            status_op_auth_err             ;
    logic            status_op_done                 ;
    logic            status_decrypt_err             ;
    logic            status_encrypt_err             ;
    logic            status_verf_err                ;
    logic            status_ecc_sec_f               ;
    logic            status_ecc_ded_f               ;
    logic            status_vt_rec                  ;
    logic            status_ecc_sec_r               ;
    logic            status_ecc_ded_r               ;

    logic            int_en_op_auth_err_en          ;
    logic            int_en_op_done_en              ;
    logic            int_en_decrypt_err_en          ;
    logic            int_en_encrypt_err_en          ;
    logic            int_en_verf_err_en             ;
    logic            int_en_ecc_sec_f_en            ;
    logic            int_en_ecc_ded_f_en            ;
    logic            int_en_vt_res_en               ;
    logic            int_en_ecc_sec_r_en            ;
    logic            int_en_ecc_ded_r_en            ;

    logic [1:0]      command_prog_one_w             ;
    logic [1:0]      command_sector_erase_w         ;
    logic [1:0]      command_block_erase_w          ;
    logic [1:0]      command_chip_erase_w           ;
    logic [1:0]      command_verf_erase_w           ;
    logic [1:0]      command_prog_raw_w             ;
    logic [1:0]      command_prog_enc_w             ;
    logic [1:0]      command_read_to_ram_w          ;
    logic [1:0]      command_read_decrypt_w         ;
    logic [1:0]      command_flush_ram_w            ;
    logic [1:0]      command_do_trim_w              ;
    logic [1:0]      command_do_hck_w               ;
    logic [1:0]      command_do_sec_ref_w           ;

    assign command_prog_one_w       = (command_prog_one       == C_CMD_HI) ? C_CMD_LO: command_prog_one    ;
    assign command_sector_erase_w   = (command_sector_erase   == C_CMD_HI) ? C_CMD_LO: command_sector_erase;
    assign command_block_erase_w    = (command_block_erase    == C_CMD_HI) ? C_CMD_LO: command_block_erase ;
    assign command_chip_erase_w     = (command_chip_erase     == C_CMD_HI) ? C_CMD_LO: command_chip_erase  ;
    assign command_verf_erase_w     = (command_verf_erase     == C_CMD_HI) ? C_CMD_LO: command_verf_erase  ;
    assign command_prog_raw_w       = (command_prog_raw       == C_CMD_HI) ? C_CMD_LO: command_prog_raw    ;
    assign command_prog_enc_w       = (command_prog_enc       == C_CMD_HI) ? C_CMD_LO: command_prog_enc    ;
    assign command_read_to_ram_w    = (command_read_to_ram    == C_CMD_HI) ? C_CMD_LO: command_read_to_ram ;
    assign command_read_decrypt_w   = (command_read_decrypt   == C_CMD_HI) ? C_CMD_LO: command_read_decrypt;
    assign command_flush_ram_w      = (command_flush_ram      == C_CMD_HI) ? C_CMD_LO: command_flush_ram   ;
    assign command_do_trim_w        = (command_do_trim        == C_CMD_HI) ? C_CMD_LO: command_do_trim     ;
    assign command_do_hck_w         = (command_do_hck         == C_CMD_HI) ? C_CMD_LO: command_do_hck      ;
    assign command_do_sec_ref_w     = (command_do_sec_ref     == C_CMD_HI) ? C_CMD_LO: command_do_sec_ref  ;

    assign clk_en_command = (command_prog_one     == C_CMD_HI ||
                             command_sector_erase == C_CMD_HI ||
                             command_block_erase  == C_CMD_HI ||
                             command_chip_erase   == C_CMD_HI ||
                             command_verf_erase   == C_CMD_HI ||
                             command_prog_raw     == C_CMD_HI ||
                             command_prog_enc     == C_CMD_HI ||
                             command_read_to_ram  == C_CMD_HI ||
                             command_read_decrypt == C_CMD_HI ||
                             command_flush_ram    == C_CMD_HI ||
                             command_do_trim      == C_CMD_HI ||
                             command_do_hck       == C_CMD_HI ||
                             command_do_sec_ref   == C_CMD_HI ) ? 1'b1 : 1'b0;

    assign bit_flip_err   =
            ((command_prog_one     == C_CMD_INVAL1) || (command_prog_one     == C_CMD_INVAL2 )||
             (command_sector_erase == C_CMD_INVAL1) || (command_sector_erase == C_CMD_INVAL2 )||
             (command_block_erase  == C_CMD_INVAL1) || (command_block_erase  == C_CMD_INVAL2 )||
             (command_chip_erase   == C_CMD_INVAL1) || (command_chip_erase   == C_CMD_INVAL2 )||
             (command_verf_erase   == C_CMD_INVAL1) || (command_verf_erase   == C_CMD_INVAL2 )||
             (command_prog_raw     == C_CMD_INVAL1) || (command_prog_raw     == C_CMD_INVAL2 )||
             (command_prog_enc     == C_CMD_INVAL1) || (command_prog_enc     == C_CMD_INVAL2 )||
             (command_read_to_ram  == C_CMD_INVAL1) || (command_read_to_ram  == C_CMD_INVAL2 )||
             (command_read_decrypt == C_CMD_INVAL1) || (command_read_decrypt == C_CMD_INVAL2 )||
             (command_flush_ram    == C_CMD_INVAL1) || (command_flush_ram    == C_CMD_INVAL2 )||
             (command_do_trim      == C_CMD_INVAL1) || (command_do_trim      == C_CMD_INVAL2 )||
             (command_do_hck       == C_CMD_INVAL1) || (command_do_hck       == C_CMD_INVAL2 )||
             (command_do_sec_ref   == C_CMD_INVAL1) || (command_do_sec_ref   == C_CMD_INVAL2 )) ? 1'b1 : 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Generated register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_pio i_fss_pio(

        //------- inputs
        .uclk                                       (clk_sys                            ),
        .gclk                                       (clk_sys_reg_map                    ),

        .reset                                      (rst                                ),

        .h2l_r_block_id_f_id_code_w                 (block_id_id_code_w                 ),
        .h2l_r_block_id_f_rev_code_w                (block_id_rev_code_w                ),

        .h2l_r_command_f_prog_one_w                 (command_prog_one_w                 ),
        .h2l_r_command_f_sector_erase_w             (command_sector_erase_w             ),
        .h2l_r_command_f_block_erase_w              (command_block_erase_w              ),
        .h2l_r_command_f_chip_erase_w               (command_chip_erase_w               ),
        .h2l_r_command_f_verf_erase_w               (command_verf_erase_w               ),
        .h2l_r_command_f_prog_raw_w                 (command_prog_raw_w                 ),
        .h2l_r_command_f_prog_enc_w                 (command_prog_enc_w                 ),
        .h2l_r_command_f_read_to_ram_w              (command_read_to_ram_w              ),
        .h2l_r_command_f_read_decrypt_w             (command_read_decrypt_w             ),
        .h2l_r_command_f_flush_ram_w                (command_flush_ram_w                ),
        .h2l_r_command_f_do_trim_w                  (command_do_trim_w                  ),
        .h2l_r_command_f_do_hck_w                   (command_do_hck_w                   ),
        .h2l_r_command_f_do_sec_ref_w               (command_do_sec_ref_w               ),

        .h2l_r_status_f_active_w                    (status_active_w                    ),
        .h2l_r_status_f_idle_w                      (status_idle_w                      ),
        .h2l_r_status_f_trim_sts_w                  (status_trim_sts_w                  ),
        .h2l_r_status_f_op_auth_err_hwset           (status_op_auth_err_hwset           ),
        .h2l_r_status_f_op_done_hwset               (status_op_done_hwset               ),
        .h2l_r_status_f_decrypt_err_hwset           (status_decrypt_err_hwset           ),
        .h2l_r_status_f_encrypt_err_hwset           (status_encrypt_err_hwset           ),
        .h2l_r_status_f_verf_err_hwset              (status_verf_err_hwset              ),
        .h2l_r_status_f_ecc_sec_f_hwset             (status_ecc_sec_f_hwset             ),
        .h2l_r_status_f_ecc_ded_f_hwset             (status_ecc_ded_f_hwset             ),
        .h2l_r_status_f_vt_rec_hwset                (status_vt_rec_hwset                ),
        .h2l_r_status_f_ecc_sec_r_hwset             (status_ecc_sec_r_hwset             ),
        .h2l_r_status_f_ecc_ded_r_hwset             (status_ecc_ded_r_hwset             ),

        .h2l_r_debug_flash_dout_31_0_f_dout_31_0_w  (debug_data_out[31:00]              ),
        .h2l_r_debug_flash_dout_38_32_f_dout_38_32_w(debug_data_out[38:32]              ),

        .ahb_hwdata                                 (rm_ahb_hwdata                      ),
        .ahb_hsel                                   (rm_ahb_hsel                        ),
        .ahb_hwrite                                 (rm_ahb_hwrite                      ),
        .ahb_haddr                                  (rm_ahb_haddr [C_RM_ADDR_WIDTH-1:2] ),
        .ahb_hsize                                  (rm_ahb_hsize                       ),
        .ahb_htrans                                 (rm_ahb_htrans                      ),
        .ahb_hready_in                              (rm_ahb_hready_in                   ),

        //------- outputs
        .gclk_en                                    (reg_map_clk_en_reg_map             ),

        .l2h_r_config_f_fss_en_r                    (config_fss_en                      ),
        .l2h_r_config_f_drr_en_r                    (config_drr_en                      ),
        .l2h_r_config_f_page_r                      (config_page                        ),
        .l2h_r_config_f_ecc_en_r                    (config_ecc_en                      ),
        .l2h_r_config_f_vta_en_r                    (config_vta_en                      ),
        .l2h_r_config_f_read_mode_r                 (config_read_mode                   ),
        .l2h_r_config_f_tmen_r                      (config_tmen                        ),
        .l2h_r_config_f_debug_en_r                  (config_debug_en                    ),

        .l2h_r_command_f_prog_one_r                 (command_prog_one                   ),
        .l2h_r_command_f_sector_erase_r             (command_sector_erase               ),
        .l2h_r_command_f_block_erase_r              (command_block_erase                ),
        .l2h_r_command_f_chip_erase_r               (command_chip_erase                 ),
        .l2h_r_command_f_verf_erase_r               (command_verf_erase                 ),
        .l2h_r_command_f_prog_raw_r                 (command_prog_raw                   ),
        .l2h_r_command_f_prog_enc_r                 (command_prog_enc                   ),
        .l2h_r_command_f_read_to_ram_r              (command_read_to_ram                ),
        .l2h_r_command_f_read_decrypt_r             (command_read_decrypt               ),
        .l2h_r_command_f_flush_ram_r                (command_flush_ram                  ),
        .l2h_r_command_f_do_trim_r                  (command_do_trim                    ),
        .l2h_r_command_f_do_hck_r                   (command_do_hck                     ),
        .l2h_r_command_f_do_sec_ref_r               (command_do_sec_ref                 ),

        .l2h_r_status_f_op_auth_err_r               (status_op_auth_err                 ),
        .l2h_r_status_f_op_done_r                   (status_op_done                     ),
        .l2h_r_status_f_decrypt_err_r               (status_decrypt_err                 ),
        .l2h_r_status_f_encrypt_err_r               (status_encrypt_err                 ),
        .l2h_r_status_f_verf_err_r                  (status_verf_err                    ),
        .l2h_r_status_f_ecc_sec_f_r                 (status_ecc_sec_f                   ),
        .l2h_r_status_f_ecc_ded_f_r                 (status_ecc_ded_f                   ),
        .l2h_r_status_f_vt_rec_r                    (status_vt_rec                      ),
        .l2h_r_status_f_ecc_sec_r_r                 (status_ecc_sec_r                   ),
        .l2h_r_status_f_ecc_ded_r_r                 (status_ecc_ded_r                   ),

        .l2h_r_int_en_f_op_auth_err_en_r            (int_en_op_auth_err_en              ),
        .l2h_r_int_en_f_op_done_en_r                (int_en_op_done_en                  ),
        .l2h_r_int_en_f_decrypt_err_en_r            (int_en_decrypt_err_en              ),
        .l2h_r_int_en_f_encrypt_err_en_r            (int_en_encrypt_err_en              ),
        .l2h_r_int_en_f_verf_err_en_r               (int_en_verf_err_en                 ),
        .l2h_r_int_en_f_ecc_sec_f_en_r              (int_en_ecc_sec_f_en                ),
        .l2h_r_int_en_f_ecc_ded_f_en_r              (int_en_ecc_ded_f_en                ),
        .l2h_r_int_en_f_vt_res_en_r                 (int_en_vt_res_en                   ),
        .l2h_r_int_en_f_ecc_sec_r_en_r              (int_en_ecc_sec_r_en                ),
        .l2h_r_int_en_f_ecc_ded_r_en_r              (int_en_ecc_ded_r_en                ),

        .l2h_r_prog_data_f_prog_data_r              (rm_prog_data                       ),

        .l2h_r_address_f_address_r                  (rm_address                         ),

        .l2h_r_timing_course_f_10ns_r               (timing_course_10ns                 ),
        .l2h_r_timing_course_f_1us_r                (timing_course_1us                  ),

        .l2h_r_timing_0_f_erase_sector_r            (timing.erase_sector                ),
        .l2h_r_timing_0_f_erase_block_r             (timing.erase_block                 ),
        .l2h_r_timing_1_f_erase_chip_r              (timing.erase_chip                  ),
        .l2h_r_timing_2_f_dpdh_r                    (timing.dpdh                        ),
        .l2h_r_timing_2_f_rhr_r                     (timing.rhr                         ),
        .l2h_r_timing_2_f_prog_r                    (timing.prog                        ),
        .l2h_r_timing_2_f_pgs_r                     (timing.pgs                         ),
        .l2h_r_timing_3_f_rcv_er_r                  (timing.rcv_er                      ),
        .l2h_r_timing_3_f_rcv_pr_r                  (timing.rcv_pr                      ),
        .l2h_r_timing_3_f_nvs_er_r                  (timing.nvs_er                      ),
        .l2h_r_timing_3_f_nvs_pr_r                  (timing.nvs_pr                      ),
        .l2h_r_timing_4_f_cfs_r                     (timing.cfs                         ),
        .l2h_r_timing_4_f_confen_r                  (timing.confen                      ),
        .l2h_r_timing_4_f_cfh_r                     (timing.cfh                         ),
        .l2h_r_timing_4_f_cfl_r                     (timing.cfl                         ),
        .l2h_r_timing_5_f_aa_r                      (timing.aa                          ),
        .l2h_r_timing_5_f_aar_r                     (timing.aar                         ),
        .l2h_r_timing_5_f_aa_vr0_r                  (timing.aa_vr0                      ),
        .l2h_r_timing_5_f_aa_vr1_r                  (timing.aa_vr1                      ),
        .l2h_r_timing_6_f_rc_r                      (timing.rc                          ),
        .l2h_r_timing_6_f_rcr_r                     (timing.rcr                         ),
        .l2h_r_timing_6_f_rc_vr0_r                  (timing.rc_vr0                      ),
        .l2h_r_timing_6_f_rc_vr1_r                  (timing.rc_vr1                      ),
        .l2h_r_timing_7_f_rt_r                      (timing.rt                          ),
        .l2h_r_timing_7_f_rw_r                      (timing.rw                          ),
        .l2h_r_timing_7_f_rr_recall_r               (timing.rr_recall                   ),
        .l2h_r_timing_7_f_rr_vrd01_r                (timing.rr_vrd01                    ),
        .l2h_r_timing_8_f_rs_recall_r               (timing.rs_recall                   ),
        .l2h_r_timing_8_f_rs_vrd01_r                (timing.rs_vrd01                    ),
        .l2h_r_timing_8_f_aps_r                     (timing.aps_ads                     ),
        .l2h_r_timing_8_f_aph_r                     (timing.aph_pgh                     ),

        .l2h_r_prog_mask_31_0_f_mask_31_0_r         (rm_prog_mask[31 :0 ]               ),
        .l2h_r_prog_mask_63_32_f_mask_63_32_r       (rm_prog_mask[63 :32]               ),
        .l2h_r_prog_mask_95_64_f_mask_95_64_r       (rm_prog_mask[95 :64]               ),
        .l2h_r_prog_mask_127_96_f_mask_127_96_r     (rm_prog_mask[127:96]               ),

        .l2h_r_sector_scram_f_addr_0_r              (sector_scram[0]                    ),
        .l2h_r_sector_scram_f_addr_1_r              (sector_scram[1]                    ),
        .l2h_r_sector_scram_f_addr_2_r              (sector_scram[2]                    ),
        .l2h_r_sector_scram_f_addr_3_r              (sector_scram[3]                    ),
        .l2h_r_sector_scram_f_addr_4_r              (sector_scram[4]                    ),
        .l2h_r_sector_scram_f_addr_5_r              (sector_scram[5]                    ),
        .l2h_r_sector_scram_f_addr_6_r              (sector_scram[6]                    ),

        .l2h_r_page_scram_0_f_addr_0_r              (page_scram[0]                      ),
        .l2h_r_page_scram_0_f_addr_1_r              (page_scram[1]                      ),
        .l2h_r_page_scram_0_f_addr_2_r              (page_scram[2]                      ),
        .l2h_r_page_scram_0_f_addr_3_r              (page_scram[3]                      ),
        .l2h_r_page_scram_0_f_addr_4_r              (page_scram[4]                      ),
        .l2h_r_page_scram_0_f_addr_5_r              (page_scram[5]                      ),
        .l2h_r_page_scram_0_f_addr_6_r              (page_scram[6]                      ),
        .l2h_r_page_scram_0_f_addr_7_r              (page_scram[7]                      ),

        .l2h_r_page_scram_1_f_addr_8_r              (page_scram[8]                      ),
        .l2h_r_page_scram_1_f_addr_9_r              (page_scram[9]                      ),

        .l2h_r_isap_nonce_0_f_nonce_val_31_0_r      (isap_nonce[31 :0 ]                 ),
        .l2h_r_isap_nonce_1_f_nonce_val_63_32_r     (isap_nonce[63 :32]                 ),
        .l2h_r_isap_nonce_2_f_nonce_val_95_64_r     (isap_nonce[95 :64]                 ),
        .l2h_r_isap_nonce_3_f_nonce_val_127_96_r    (isap_nonce[127:96]                 ),

        .l2h_r_isap_cfg_ktype_f_ktype_r             (isap_cfg_ktype                     ),

        .l2h_r_debug_flash_ctrl_f_ae_r              (debug_sigs.sig1                      ),
        .l2h_r_debug_flash_ctrl_f_nvr_r             (debug_sigs.sig2                     ),
        .l2h_r_debug_flash_ctrl_f_ceb_r             (debug_sigs.sig3                     ),
        .l2h_r_debug_flash_ctrl_f_web_r             (debug_sigs.sig4                     ),
        .l2h_r_debug_flash_ctrl_f_prog_r            (debug_sigs.sig5                    ),
        .l2h_r_debug_flash_ctrl_f_prog2_r           (debug_sigs.sig6                   ),
        .l2h_r_debug_flash_ctrl_f_erase_r           (debug_sigs.sig7                   ),
        .l2h_r_debug_flash_ctrl_f_chip_r            (debug_sigs.sig8                    ),
        .l2h_r_debug_flash_ctrl_f_block_r           (debug_sigs.sig9                   ),
        .l2h_r_debug_flash_ctrl_f_dpd_r             (debug_sigs.sig10                     ),
        .l2h_r_debug_flash_ctrl_f_confen_r          (debug_sigs.sig11                  ),
        .l2h_r_debug_flash_ctrl_f_recall_r          (debug_sigs.sig12                  ),
        .l2h_r_debug_flash_ctrl_f_arrdn_r           (debug_sigs.sig13                   ),
        .l2h_r_debug_flash_ctrl_f_porb_r            (debug_sigs.sig14                    ),
        .l2h_r_debug_flash_ctrl_f_tmen_r            (debug_sigs.sig15                    ),
        .l2h_r_debug_flash_ctrl_f_vread0_r          (debug_sigs.sig16                  ),
        .l2h_r_debug_flash_ctrl_f_vread1_r          (debug_sigs.sig17                  ),
        .l2h_r_debug_flash_ctrl_f_prepg_r           (debug_sigs.sig18                   ),
        .l2h_r_debug_flash_addr_f_addr_r            (debug_addr                         ),
        .l2h_r_debug_flash_din_31_0_f_din_31_0_r    (debug_data_in [31:00]              ),
        .l2h_r_debug_flash_din_38_32_f_din_38_32_r  (debug_data_in [38:32]              ),

        .ahb_hready                                 (rm_ahb_hready                      ),
        .ahb_hrdata                                 (rm_ahb_hrdata                      )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map clock gater
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE("BYPASS")
    ) i_reg_map_ck(
        .clk_in     (clk_sys),
        .clk_en     (reg_map_clk_en_reg_map | clk_en_command),
        .tst_en     (scan_mode),
        .clk_out    (clk_sys_reg_map)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt generation
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign int_fss =
            (status_op_auth_err & int_en_op_auth_err_en ) |
            (status_op_done     & int_en_op_done_en     ) |
            (status_decrypt_err & int_en_decrypt_err_en ) |
            (status_encrypt_err & int_en_encrypt_err_en ) |
            (status_verf_err    & int_en_verf_err_en    ) |
            (status_ecc_sec_f   & int_en_ecc_sec_f_en   ) |
            (status_ecc_ded_f   & int_en_ecc_ded_f_en   ) |
            (status_vt_rec      & int_en_vt_res_en      ) |
            (status_ecc_sec_r   & int_en_ecc_sec_r_en   ) |
            (status_ecc_ded_r   & int_en_ecc_ded_r_en   );

endmodule