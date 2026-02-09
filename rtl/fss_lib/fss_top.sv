/**************************************************************************************************
* FLASH subsystem top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_top import fss_pkg::*; #(
        // Number of DMI interfaces
        parameter int                               G_NUM_DMIS                   = 2,

        // Access enabled of i-th DMI interface to j-th slot
        parameter logic [1023:0]                    G_DMI_RIGHTS    [G_NUM_DMIS] = C_DEFAULT_DMI_RIGHTS,

        // Encryption enable from i-th DMI interface to j-th slot
        parameter logic [1023:0]                    G_DMI_ENCRYPT   [G_NUM_DMIS] = C_DEFAULT_DMI_ENCRYPT,

        // Access enabled from AHB interface to i-th slot
        parameter logic [1023:0]                    G_AHB_RIGHTS                 = C_DEFAULT_AHB_RIGHTS,

        // Access/Lock key for manufacturing testability
        parameter logic [31:0]                      G_LOCK_KEY                   = C_DEFAULT_LOCK_BUS
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock, reset and power
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys             ,
        input  logic            clk_sys_stealed     ,
        input  logic            rst                 ,
        input  logic [2:0]      power_state         , // [vdd_1v7_0_en, vdd_1v7_1_en, vdd_1v0_en]

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB Slave interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            fss_ahb_hsel        , // AHB bus select signal
        input  logic            fss_ahb_hwrite      , // AHB bus write signal
        input  logic [2:0]      fss_ahb_hsize       , // AHB bus transfer size
        input  logic [1:0]      fss_ahb_htrans      , //
        input  logic [19:0]     fss_ahb_haddr       , // AHB bus address
        input  logic [31:0]     fss_ahb_hwdata      , // AHB bus write data
        input  logic            fss_ahb_hready_in   , // AHB bus ready signal
        output logic [31:0]     fss_ahb_hrdata      , // AHB bus read data
        output logic            fss_ahb_hready      , // AHB bus ready response signal

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interrupt(s)
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            int_fss             ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            dmi_req             [G_NUM_DMIS],
        output logic            dmi_gnt             [G_NUM_DMIS],
        input  logic [31:0]     dmi_wdata           [G_NUM_DMIS],
        output logic [31:0]     dmi_rdata           [G_NUM_DMIS],
        input  logic [31:0]     dmi_address         [G_NUM_DMIS],
        input  logic [3:0]      dmi_opcode          [G_NUM_DMIS],
        output logic            dmi_error           [G_NUM_DMIS],

        ///////////////////////////////////////////////////////////////////////////////////////////
        // KBUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            kbus_req           ,
        input  logic            kbus_gnt           ,
        output logic [31:0]     kbus_wdata         ,
        input  logic [31:0]     kbus_rdata         ,
        output logic [3:0]      kbus_opcode        ,
        output logic [7:0]      kbus_type          ,
        output logic [7:0]      kbus_slot          ,
        output logic [7:0]      kbus_offset        ,
        input  logic            kbus_error         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RBUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            rbus_gnt           ,
        output logic            rbus_req           ,
        output logic            rbus_fresh         ,
        input  logic [31:0]     rbus_rdata         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // MBIST interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            mbist_en            ,
        input  logic            mbist_clk           ,
        input  logic            mbist_cs            ,
        input  logic            mbist_write         ,
        input  logic [6:0]      mbist_addr          ,
        input  logic [38:0]     mbist_wdata         ,
        output logic [38:0]     mbist_rdata         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            scan_mode           ,
        input  logic            flash_test_mode     ,
        input  logic [3:0]      fss_rev_code        ,
        input  logic [31:0]     rubbish             ,
        output logic            bit_flip_err        ,
        input  logic [31:0]     lock_bus
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Generated Reset signals (Internal)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                           rst_fctrl                       ;
    logic                           rst_mctrl                       ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB Interfaces
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Crossbar <-> Register map
    logic                           rm_ahb_hsel                     ;
    logic [C_RM_ADDR_WIDTH-1:0]     rm_ahb_haddr                    ;
    logic                           rm_ahb_hwrite                   ;
    logic [  2:0]                   rm_ahb_hsize                    ;
    logic [  1:0]                   rm_ahb_htrans                   ;
    logic [ 31:0]                   rm_ahb_hwdata                   ;
    logic [ 31:0]                   rm_ahb_hrdata                   ;
    logic                           rm_ahb_hready_in                ;
    logic                           rm_ahb_hready                   ;

    // Crossbar <-> Main Controller
    logic                           mctrl_ahb_hsel                  ;
    logic [C_MCTRL_ADDR_WIDTH-1:0]  mctrl_ahb_haddr                 ;
    logic                           mctrl_ahb_hwrite                ;
    logic [  2:0]                   mctrl_ahb_hsize                 ;
    logic [  1:0]                   mctrl_ahb_htrans                ;
    logic [ 31:0]                   mctrl_ahb_hwdata                ;
    logic [ 31:0]                   mctrl_ahb_hrdata                ;
    logic                           mctrl_ahb_hready_in             ;
    logic                           mctrl_ahb_hready                ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map signals
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // CONFIG
    logic                           config_fss_en                   ;
    logic                           config_drr_en                   ;
    logic [2:0]                     config_page                     ;
    logic                           config_ecc_en                   ;
    logic                           config_vta_en                   ;
    logic [1:0]                     config_read_mode                ;
    logic                           config_tmen                     ;
    logic [1:0]                     config_debug_en                 ;

    // STATUS
    logic                           status_idle_w                   ;
    logic                           status_trim_sts_w               ;
    logic                           status_op_auth_err_hwset        ;
    logic                           status_op_done_hwset            ;
    logic                           status_decrypt_err_hwset        ;
    logic                           status_encrypt_err_hwset        ;
    logic                           status_verf_err_hwset           ;
    logic                           status_ecc_sec_f_hwset          ;
    logic                           status_ecc_ded_f_hwset          ;
    logic                           status_vt_rec_hwset             ;
    logic                           status_ecc_sec_r_hwset          ;
    logic                           status_ecc_ded_r_hwset          ;

    // COMMAND
    logic [  1:0]                   command_prog_one                ;
    logic [  1:0]                   command_sector_erase            ;
    logic [  1:0]                   command_block_erase             ;
    logic [  1:0]                   command_chip_erase              ;
    logic [  1:0]                   command_verf_erase              ;
    logic [  1:0]                   command_prog_raw                ;
    logic [  1:0]                   command_prog_enc                ;
    logic [  1:0]                   command_read_to_ram             ;
    logic [  1:0]                   command_read_decrypt            ;
    logic [  1:0]                   command_flush_ram               ;
    logic [  1:0]                   command_do_trim                 ;
    logic [  1:0]                   command_do_hck                  ;
    logic [  1:0]                   command_do_sec_ref              ;

    // Status
    logic                           status_mctrl_idle               ;

    // Program related signals (Address, data and mask)
    logic [ 31:0]                   rm_prog_data                    ;
    logic [ 18:0]                   rm_address                      ;
    logic [127:0]                   rm_prog_mask                    ;

    // Timing registers
    t_flash_timing                  timing                          ;
    logic [  7:0]                   timing_course_10ns              ;
    logic [ 15:0]                   timing_course_1us               ;

    // ISAP
    logic [127:0]                   isap_nonce                      ;
    logic [  7:0]                   isap_cfg_ktype                  ;

    // FLASH Scrambling
    logic [  3:0]                   sector_scram [7]                ;
    logic [  3:0]                   page_scram   [10]               ;

    // Bit flip error
    logic                           bit_flip_err_rm                 ;
    logic                           bit_flip_err_fctrl              ;
    logic                           bit_flip_err_isap               ;
    logic                           bit_flip_err_ram                ;
    logic                           bit_flip_err_mctrl              ;

    // FLASH debug signals
    t_flash_ctrl_sigs               debug_sigs                      ;
    logic [16:0]                    debug_addr                      ;
    logic [38:0]                    debug_data_in                   ;
    logic [38:0]                    debug_data_out                  ;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // RAM buffer signals
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Main controller <-> RAM Bufer
    // Pulse on mctrl_ram_done ends the transfer
    //                     __    __    __    __    __    __
    // clk_sys          __|  |__|  |__|  |__|  |__|  |__|  |__
    //                     _____________________________
    // mctrl_ram_req    __|                             |______
    //                                             _____
    // mctrl_ram_done   __________________________|     |______
    // mctr_wdata       X | Write data                  | XXXXX
    // mctrl_addr       X | Address                     | XXXXX
    // mctrl_rdata      XXXXXXXXXXXXXXXXXXXXXXXXXX|RData| XXXXX

    logic [ 31:0]                   mctrl_ram_wdata                 ;
    logic [  8:0]                   mctrl_ram_addr                  ;
    logic                           mctrl_ram_wr_en                 ;
    logic                           mctrl_ram_req                   ;
    logic                           mctrl_ram_done                  ;

    // Flash controller <-> RAM Bufer
    // Pulse on fctrl_ram_done ends the transfer
    //                     __    __    __    __    __    __
    // clk_sys          __|  |__|  |__|  |__|  |__|  |__|  |__
    //                     _____________________________
    // fctrl_ram_req    __|                             |______
    //                                             _____
    // fctrl_ram_done   __________________________|     |______
    // fctr_wdata       X | Write data                  | XXXXX
    // fctrl_addr       X | Address                     | XXXXX
    // fctrl_rdata      XXXXXXXXXXXXXXXXXXXXXXXXXX|RData| XXXXX
    logic [ 31:0]                   fctrl_ram_wdata                 ;
    logic [  8:0]                   fctrl_ram_addr                  ;
    logic                           fctrl_ram_wr_en                 ;
    logic                           fctrl_ram_req                   ;
    logic                           fctrl_ram_done                  ;

    // ISAP <-> RAM Bufer
    // 4-Phase handshake
    //                     __    __    __    __    __    __
    // clk_sys          __|  |__|  |__|  |__|  |__|  |__|  |__
    //                     ___________
    // isap_ram_req     __|           |_______________________
    //                           _________________
    // isap_ram_gnt     ________|                 |___________
    // fctr_wdata       X | Write data| XXXXXXXXXXXXXXXXXXXXXX
    // fctrl_addr       X | Address   | XXXXXXXXXXXXXXXXXXXXXX
    // fctrl_rdata      XXXXXXXX|      RData      | XXXXXXXXXX
    logic [ 31:0]                   isap_ram_wdata                  ;
    logic [  8:0]                   isap_ram_addr                   ;
    logic                           isap_ram_wr_en                  ;
    logic                           isap_ram_req                    ;
    logic                           isap_ram_gnt                    ;

    logic [ 31:0]                   ram_rdata                       ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MCTRL <-> FCTRL interconnect
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Flash controller <-> RAM Bufer
    // Pulse on fctrl_done ends the operation requested by MCTRL
    //                     __    __    __    __    __    __
    // clk_sys          __|  |__|  |__|  |__|  |__|  |__|  |__
    //                     _____________________________
    // do_*             __|                             |______
    //                                             _____
    // fctrl_done       __________________________|     |______
    // fl_* inputs      X | Valid data                  | XXXXX
    // fl_rdata         XXXXXXXXXXXXXXXXXXXXXXXXXX|RData| XXXXX
    logic [  1:0]                    do_trim                        ;
    logic [  1:0]                    do_prog                        ;
    logic [  1:0]                    do_read                        ;
    logic [  1:0]                    do_erase                       ;
    logic [  1:0]                    do_verf_erase                  ;
    logic [  1:0]                    fctrl_done                     ;
    logic                            fctrl_verif_err                ;

    t_erase_kind                     fl_erase_kind                  ;
    t_src_kind                       fl_read_src                    ;
    t_src_kind                       fl_prog_src                    ;
    logic [127:0]                    fl_prog_mask                   ;
    logic [ 31:0]                    fl_wdata                       ;
    logic [ 18:0]                    fl_address                     ;
    logic [ 31:0]                    fl_rdata                       ;

    logic [  2:0]                    fl_page_sel                    ;


    logic                            status_active                  ;
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MCTRL <-> ISAP interconnect (4 phase handshake)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    //                     __    __    __    __    __    __
    // clk_sys          __|  |__|  |__|  |__|  |__|  |__|  |__
    //                     ___________
    // *crypt_req       __|           |_______________________
    //                           _________________
    // isap_gnt         ________|                 |___________
    // text_len         X |   Valid   | XXXXXXXXXXXXXXXXXXXXXX
    // enc_dec_ok       XXXXXXXX|      Valid      | XXXXXXXXXX
    logic                            encrypt_req                    ;
    logic                            decrypt_req                    ;
    logic                            isap_gnt                       ;
    logic [  7:0]                    enc_dec_ok                     ;

    logic [ 15:0]                    text_len                       ;

    logic [  9:0]                    slot_index                     ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MCTRL <-> RAM buffer Flush
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Pulse on ram_flush_done ends the transfer
    //                     __    __    __    __    __    __
    // clk_sys          __|  |__|  |__|  |__|  |__|  |__|  |__
    //                     _____________________________
    // do_ram_flush     __|                             |______
    //                                             _____
    // ram_flush_done   __________________________|     |______
    logic                            do_ram_flush                   ;
    logic                            ram_flush_done                 ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FCTRL <-> Flash Macro
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [ 16:0]                    flash_a                        ;
    logic [ 38:0]                    flash_din                      ;
    logic [ 38:0]                    flash_dout                     ;
    t_flash_ctrl_sigs                flash                          ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB Crossbar
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_ahb_crossbar i_fss_ahb_crossbar (

        // Slave interfaces (Connects to Master)
        .ahb_hsel                   (fss_ahb_hsel                   ),
        .ahb_haddr                  (fss_ahb_haddr                  ),
        .ahb_hwrite                 (fss_ahb_hwrite                 ),
        .ahb_hsize                  (fss_ahb_hsize                  ),
        .ahb_htrans                 (fss_ahb_htrans                 ),
        .ahb_hwdata                 (fss_ahb_hwdata                 ),
        .ahb_hrdata                 (fss_ahb_hrdata                 ),
        .ahb_hready                 (fss_ahb_hready                 ),

        // Master interfaces (Connects to Slave)
        .rm_ahb_hsel                (rm_ahb_hsel                    ),
        .rm_ahb_haddr               (rm_ahb_haddr                   ),
        .rm_ahb_hwrite              (rm_ahb_hwrite                  ),
        .rm_ahb_hsize               (rm_ahb_hsize                   ),
        .rm_ahb_htrans              (rm_ahb_htrans                  ),
        .rm_ahb_hwdata              (rm_ahb_hwdata                  ),
        .rm_ahb_hrdata              (rm_ahb_hrdata                  ),
        .rm_ahb_hready_in           (rm_ahb_hready_in               ),
        .rm_ahb_hready              (rm_ahb_hready                  ),

        .mctrl_ahb_hsel             (mctrl_ahb_hsel                 ),
        .mctrl_ahb_haddr            (mctrl_ahb_haddr                ),
        .mctrl_ahb_hwrite           (mctrl_ahb_hwrite               ),
        .mctrl_ahb_hsize            (mctrl_ahb_hsize                ),
        .mctrl_ahb_htrans           (mctrl_ahb_htrans               ),
        .mctrl_ahb_hwdata           (mctrl_ahb_hwdata               ),
        .mctrl_ahb_hrdata           (mctrl_ahb_hrdata               ),
        .mctrl_ahb_hready_in        (mctrl_ahb_hready_in            ),
        .mctrl_ahb_hready           (mctrl_ahb_hready               ),

        .clk                        (clk_sys                        ),
        .rst                        (rst                            )
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_reg_map i_fss_reg_map (

        // Clock and reset
        .clk_sys                    (clk_sys                        ),
        .rst                        (rst                            ),
        .scan_mode                  (scan_mode                      ),

        // AHB Bus
        .rm_ahb_hwdata              (rm_ahb_hwdata                  ),
        .rm_ahb_hsel                (rm_ahb_hsel                    ),
        .rm_ahb_hwrite              (rm_ahb_hwrite                  ),
        .rm_ahb_haddr               (rm_ahb_haddr                   ),
        .rm_ahb_hsize               (rm_ahb_hsize                   ),
        .rm_ahb_htrans              (rm_ahb_htrans                  ),
        .rm_ahb_hready_in           (rm_ahb_hready_in               ),

        .rm_ahb_hready              (rm_ahb_hready                  ),
        .rm_ahb_hrdata              (rm_ahb_hrdata                  ),

        // Register map inputs
        .block_id_id_code_w         (C_FSS_ID_CODE                  ),
        .block_id_rev_code_w        (fss_rev_code                   ),

        .status_active_w            (status_active                  ),
        .status_idle_w              (status_idle_w                  ),
        .status_trim_sts_w          (status_trim_sts_w              ),
        .status_op_auth_err_hwset   (status_op_auth_err_hwset       ),
        .status_op_done_hwset       (status_op_done_hwset           ),
        .status_decrypt_err_hwset   (status_decrypt_err_hwset       ),
        .status_encrypt_err_hwset   (status_encrypt_err_hwset       ),
        .status_verf_err_hwset      (status_verf_err_hwset          ),
        .status_ecc_sec_f_hwset     (status_ecc_sec_f_hwset         ),
        .status_ecc_ded_f_hwset     (status_ecc_ded_f_hwset         ),
        .status_vt_rec_hwset        (status_vt_rec_hwset            ),
        .status_ecc_sec_r_hwset     (status_ecc_sec_r_hwset         ),
        .status_ecc_ded_r_hwset     (status_ecc_ded_r_hwset         ),

        // Register map outputs
        .config_fss_en              (config_fss_en                  ),
        .config_drr_en              (config_drr_en                  ),
        .config_page                (config_page                    ),
        .config_ecc_en              (config_ecc_en                  ),
        .config_vta_en              (config_vta_en                  ),
        .config_read_mode           (config_read_mode               ),
        .config_tmen                (config_tmen                    ),
        .config_debug_en            (config_debug_en                ),

        .command_prog_one           (command_prog_one               ),
        .command_sector_erase       (command_sector_erase           ),
        .command_block_erase        (command_block_erase            ),
        .command_chip_erase         (command_chip_erase             ),
        .command_verf_erase         (command_verf_erase             ),
        .command_prog_raw           (command_prog_raw               ),
        .command_prog_enc           (command_prog_enc               ),
        .command_read_to_ram        (command_read_to_ram            ),
        .command_read_decrypt       (command_read_decrypt           ),
        .command_flush_ram          (command_flush_ram              ),
        .command_do_trim            (command_do_trim                ),
        .command_do_hck             (command_do_hck                 ),
        .command_do_sec_ref         (command_do_sec_ref             ),

        .rm_prog_data               (rm_prog_data                   ),
        .rm_address                 (rm_address                     ),

        .timing_course_10ns         (timing_course_10ns             ),
        .timing_course_1us          (timing_course_1us              ),

        .timing                     (timing                         ),

        .debug_sigs                 (debug_sigs                     ),
        .debug_addr                 (debug_addr                     ),
        .debug_data_in              (debug_data_in                  ),
        .debug_data_out             (debug_data_out                 ),

        .rm_prog_mask               (rm_prog_mask                   ),

        .sector_scram               (sector_scram                   ),
        .page_scram                 (page_scram                     ),

        .isap_nonce                 (isap_nonce                     ),
        .isap_cfg_ktype             (isap_cfg_ktype                 ),

        .int_fss                    (int_fss                        ),

        .bit_flip_err               (bit_flip_err_rm                )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Main Controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_mctrl  #(
        .G_NUM_DMIS                 (G_NUM_DMIS                     ),
        .G_DMI_RIGHTS               (G_DMI_RIGHTS                   ),
        .G_DMI_ENCRYPT              (G_DMI_ENCRYPT                  ),
        .G_AHB_RIGHTS               (G_AHB_RIGHTS                   ),
        .G_LOCK_KEY                 (G_LOCK_KEY                     )
    ) i_fss_mctrl (

        // Clock and reset
        .clk_sys                    (clk_sys                        ),
        .rst_mctrl                  (rst_mctrl                      ),

        // Configuration/Status from/to regsiter map
        .command_prog_one           (command_prog_one               ),
        .command_sector_erase       (command_sector_erase           ),
        .command_block_erase        (command_block_erase            ),
        .command_chip_erase         (command_chip_erase             ),
        .command_verf_erase         (command_verf_erase             ),
        .command_prog_raw           (command_prog_raw               ),
        .command_prog_enc           (command_prog_enc               ),
        .command_read_to_ram        (command_read_to_ram            ),
        .command_read_decrypt       (command_read_decrypt           ),
        .command_flush_ram          (command_flush_ram              ),
        .command_do_trim            (command_do_trim                ),
        .command_do_hck             (command_do_hck                 ),
        .command_do_sec_ref         (command_do_sec_ref             ),

        // Status register signals
        .status_op_auth_err_hwset   (status_op_auth_err_hwset       ),
        .status_op_done_hwset       (status_op_done_hwset           ),
        .rm_erase_verf_err_hwset    (status_verf_err_hwset          ),
        .rm_decrypt_err_hwset       (status_decrypt_err_hwset       ),
        .rm_encrypt_err_hwset       (status_encrypt_err_hwset       ),

        // Persisent configuration
        .config_drr_en              (config_drr_en                  ),
        .config_page                (config_page                    ),

        // IDLE state of MCTRL
        .status_mctrl_idle          (status_mctrl_idle              ),

        // Flash Memory access configruation
        .rm_prog_data               (rm_prog_data                   ),
        .rm_address                 (rm_address                     ),
        .rm_prog_mask               (rm_prog_mask                   ),

        // AHB Slave (from crossbar)
        .mctrl_ahb_hsel             (mctrl_ahb_hsel                 ),
        .mctrl_ahb_haddr            (mctrl_ahb_haddr                ),
        .mctrl_ahb_hwrite           (mctrl_ahb_hwrite               ),
        .mctrl_ahb_hsize            (mctrl_ahb_hsize                ),
        .mctrl_ahb_htrans           (mctrl_ahb_htrans               ),
        .mctrl_ahb_hwdata           (mctrl_ahb_hwdata               ),
        .mctrl_ahb_hrdata           (mctrl_ahb_hrdata               ),
        .mctrl_ahb_hready_in        (mctrl_ahb_hready_in            ),
        .mctrl_ahb_hready           (mctrl_ahb_hready               ),

        // DMI Interfaces
        .dmi_req                    (dmi_req                        ),
        .dmi_gnt                    (dmi_gnt                        ),
        .dmi_wdata                  (dmi_wdata                      ),
        .dmi_rdata                  (dmi_rdata                      ),
        .dmi_address                (dmi_address                    ),
        .dmi_opcode                 (dmi_opcode                     ),
        .dmi_error                  (dmi_error                      ),

        // Interface to RAM Buffer
        .mctrl_ram_wdata            (mctrl_ram_wdata                ),
        .mctrl_ram_addr             (mctrl_ram_addr                 ),
        .mctrl_ram_wr_en            (mctrl_ram_wr_en                ),
        .mctrl_ram_req              (mctrl_ram_req                  ),
        .mctrl_ram_rdata            (ram_rdata                      ),
        .mctrl_ram_done             (mctrl_ram_done                 ),

        .do_ram_flush               (do_ram_flush                   ),
        .ram_flush_done             (ram_flush_done                 ),

        // RAM buffer ecc DED error
        .ram_ecc_ded_hwset          (status_ecc_ded_r_hwset         ),

        // Control interface to Flash Controller
        .do_trim                    (do_trim                        ),
        .do_prog                    (do_prog                        ),
        .do_read                    (do_read                        ),
        .do_erase                   (do_erase                       ),
        .do_verf_erase              (do_verf_erase                  ),
        .fctrl_done                 (fctrl_done                     ),
        .fctrl_verif_err            (fctrl_verif_err                ),

        .fl_erase_kind              (fl_erase_kind                  ),
        .fl_read_src                (fl_read_src                    ),
        .fl_prog_src                (fl_prog_src                    ),

        .fl_prog_mask               (fl_prog_mask                   ),
        .fl_wdata                   (fl_wdata                       ),
        .fl_address                 (fl_address                     ),
        .fl_rdata                   (fl_rdata                       ),

        .fl_page_sel                (fl_page_sel                    ),

        // FLASH ecc DED input
        .fl_ecc_ded_hwset           (status_ecc_ded_f_hwset         ),

        // Status signals from Flash controller
        .status_active              (status_active                  ),

        // Control interface to ISAP
        .encrypt_req                (encrypt_req                    ),
        .decrypt_req                (decrypt_req                    ),

        .isap_gnt                   (isap_gnt                       ),
        .enc_dec_ok                 (enc_dec_ok                     ),

        .text_len                   (text_len                       ),
        .slot_index                 (slot_index                     ),

        .lock_bus                   (lock_bus                       ),

        // Others
        .bit_flip_err               (bit_flip_err_mctrl             )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flash Controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_fctrl #(
        .G_LOCK_KEY                 (G_LOCK_KEY             )
    ) i_fss_fctrl (
        // Clock and reset
        .clk_sys                    (clk_sys                ),
        .rst_fctrl                  (rst_fctrl              ),

        // Main controller + configuration interface
        .do_trim                    (do_trim                ),
        .do_prog                    (do_prog                ),
        .do_read                    (do_read                ),
        .do_erase                   (do_erase               ),
        .do_verf_erase              (do_verf_erase          ),
        .fctrl_done                 (fctrl_done             ),
        .fctrl_verif_err            (fctrl_verif_err        ),

        .fl_erase_kind              (fl_erase_kind          ),
        .fl_read_src                (fl_read_src            ),
        .fl_prog_src                (fl_prog_src            ),

        .fl_prog_mask               (fl_prog_mask           ),
        .fl_wdata                   (fl_wdata               ),
        .fl_address                 (fl_address             ),
        .fl_rdata                   (fl_rdata               ),

        .fl_page_sel                (fl_page_sel            ),

        .status_active              (status_active          ),

        // Register map interface
        .config_ecc_en              (config_ecc_en          ),
        .config_vta_en              (config_vta_en          ),
        .config_read_mode           (config_read_mode       ),
        .config_tmen                (config_tmen            ),

        .status_trim_sts_w          (status_trim_sts_w      ),
        .status_ecc_sec_f_hwset     (status_ecc_sec_f_hwset ),
        .status_ecc_ded_f_hwset     (status_ecc_ded_f_hwset ),
        .status_vt_rec_hwset        (status_vt_rec_hwset    ),

        .timing_course_10ns         (timing_course_10ns     ),
        .timing_course_1us          (timing_course_1us      ),

        .timing                     (timing                 ),

        .sector_scram               (sector_scram           ),
        .page_scram                 (page_scram             ),

        // Direct macro control
        .debug_en                   (config_debug_en        ),
        .debug_sigs                 (debug_sigs             ),
        .debug_a                    (debug_addr             ),
        .debug_data_in              (debug_data_in          ),
        .debug_data_out             (debug_data_out         ),

        // RAM Buffer interface
        .fctrl_ram_req              (fctrl_ram_req          ),
        .fctrl_ram_done             (fctrl_ram_done         ),
        .fctrl_ram_wr_en            (fctrl_ram_wr_en        ),
        .fctrl_ram_addr             (fctrl_ram_addr         ),
        .fctrl_ram_wdata            (fctrl_ram_wdata        ),

        .ram_rdata                  (ram_rdata              ),

        // Flash memory macro interface
        .flash_a                    (flash_a                ),
        .flash_din                  (flash_din              ),
        .flash_dout                 (flash_dout             ),
        .flash                      (flash                  ),

        // Other signals
        .lock_bus                   (lock_bus               ),
        .bit_flip_err               (bit_flip_err_fctrl     )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP (Controller  + Encryption Core)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_isap i_fss_isap (

        // Clock and reset
        .clk_sys_stealed            (clk_sys_stealed        ),
        .rst                        (rst                    ),

        //confofuration from register
        .isap_nonce                 (isap_nonce             ),
        .key_cfg_ktype              (isap_cfg_ktype         ),

        // Control / Status input
        .encrypt_req                (encrypt_req            ),
        .decrypt_req                (decrypt_req            ),
        .isap_gnt                   (isap_gnt               ),
        .enc_dec_ok                 (enc_dec_ok             ),
        .slot_index                 (slot_index             ),

        // RAM interface
        .isap_ram_wdata             (isap_ram_wdata         ),
        .isap_ram_addr              (isap_ram_addr          ),
        .isap_ram_wr_en             (isap_ram_wr_en         ),
        .isap_ram_req               (isap_ram_req           ),
        .isap_ram_gnt               (isap_ram_gnt           ),
        .ram_rdata                  (ram_rdata              ),

        // K-BUS master interface
        .kbus_req                   (kbus_req               ),
        .kbus_gnt                   (kbus_gnt               ),
        .kbus_wdata                 (kbus_wdata             ),
        .kbus_rdata                 (kbus_rdata             ),
        .kbus_opcode                (kbus_opcode            ),
        .kbus_type                  (kbus_type              ),
        .kbus_slot                  (kbus_slot              ),
        .kbus_offset                (kbus_offset            ),
        .kbus_error                 (kbus_error             ),

        // R-BUS master interface
        .rbus_gnt                   (rbus_gnt               ),
        .rbus_req                   (rbus_req               ),
        .rbus_fresh                 (rbus_fresh             ),
        .rbus_rdata                 (rbus_rdata             ),

        // Main ctrl interface
        .text_len                   (text_len               ),

        // Others
        .bit_flip_err               (bit_flip_err_isap      ),
        .scan_mode                  (scan_mode              )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RAM Buffer
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_ram_buf i_fss_ram_buf (
        // Clock and reset
        .clk_sys                    (clk_sys                ),
        .rst                        (rst                    ),
        .scan_mode                  (scan_mode              ),

        // MAIN Controller interface
        .mctrl_ram_wdata            (mctrl_ram_wdata        ),
        .mctrl_ram_addr             (mctrl_ram_addr         ),
        .mctrl_ram_wr_en            (mctrl_ram_wr_en        ),
        .mctrl_ram_req              (mctrl_ram_req          ),
        .mctrl_ram_done             (mctrl_ram_done         ),

        // Flash Controller interface
        .fctrl_ram_wdata            (fctrl_ram_wdata        ),
        .fctrl_ram_addr             (fctrl_ram_addr         ),
        .fctrl_ram_wr_en            (fctrl_ram_wr_en        ),
        .fctrl_ram_req              (fctrl_ram_req          ),
        .fctrl_ram_done             (fctrl_ram_done         ),

        // ISAP interface
        .isap_ram_wdata             (isap_ram_wdata         ),
        .isap_ram_addr              (isap_ram_addr          ),
        .isap_ram_wr_en             (isap_ram_wr_en         ),
        .isap_ram_req               (isap_ram_req           ),
        .isap_ram_gnt               (isap_ram_gnt           ),

        // Common read data output
        .ram_rdata                  (ram_rdata              ),

        // ECC outputs
        .ram_ecc_sec                (status_ecc_sec_r_hwset ),
        .ram_ecc_ded                (status_ecc_ded_r_hwset ),
        .ram_ecc_ena                (config_ecc_en          ),

        // Pseudo random number input
        .rubbish                    (rubbish                ),

        // Buffer flush signals
        .do_ram_flush               (do_ram_flush           ),
        .ram_flush_done             (ram_flush_done         ),

        // MBIST interface
        .mbist_en                   (mbist_en               ),
        .mbist_clk                  (mbist_clk              ),
        .mbist_cs                   (mbist_cs               ),
        .mbist_write                (mbist_write            ),
        .mbist_addr                 (mbist_addr             ),
        .mbist_wdata                (mbist_wdata            ),
        .mbist_rdata                (mbist_rdata            ),

        // Bit Flip error
        .bit_flip_err               (bit_flip_err_ram       )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flash Memory Macro
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_flash_mem i_fss_flash_mem (
        // Clock and reset (for FPGA model only)
        .clk_sys                    (clk_sys                ),
        .rst                        (rst                    ),

        // FLASH functional interface
        .flash_a                    (flash_a                ),
        .flash_din                  (flash_din              ),
        .flash_dout                 (flash_dout             ),
        .flash                      (flash                  ),

        // Others
        .scan_mode                  (scan_mode              ),
        .flash_test_mode            (flash_test_mode        )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Reset controler
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_rst_ctrl i_fss_rst_ctrl (

        // Clock reset and scan mode
        .clk_sys                    (clk_sys                ),
        .rst                        (rst                    ),
        .scan_mode                  (scan_mode              ),

        // Reset contributors
        .power_state                (power_state            ),
        .fss_en                     (config_fss_en          ),

        // Reset outputs
        .rst_fctrl                  (rst_fctrl              ),
        .rst_mctrl                  (rst_mctrl              )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bit flip error merge
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            bit_flip_err <= '0;
        end else begin
            bit_flip_err <= bit_flip_err_rm       |
                            bit_flip_err_fctrl    |
                            bit_flip_err_isap     |
                            bit_flip_err_mctrl    |
                            bit_flip_err_ram;
        end
    end

    // Idle state merge
    assign status_idle_w = status_mctrl_idle;

endmodule