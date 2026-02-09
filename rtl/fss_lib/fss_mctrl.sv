/**************************************************************************************************
* FLASH Main controller 
* Implements:
*   - Main controller FSM
*   - Firewall 
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_mctrl import fss_pkg::*; import ts_isap_k_128_pkg::*; #(
        // Number of DMI interfaces
        parameter int                           G_NUM_DMIS,

        // Access enabled of i-th DMI interface to j-th slot
        parameter logic [1023:0]                G_DMI_RIGHTS    [G_NUM_DMIS],

        // Encryption enable from i-th DMI interface to j-th slot
        parameter logic [1023:0]                G_DMI_ENCRYPT   [G_NUM_DMIS],

        // Access enabled from AHB interface to i-th slot
        parameter logic [1023:0]                G_AHB_RIGHTS,

        // Access/Lock key for manufacturing testability
        parameter logic [31:0]                  G_LOCK_KEY
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys                         ,
        input  logic                            rst_mctrl                       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Configuration/Status from/to regsiter map
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Commands to execute an action
        input  logic [1:0]                      command_prog_one                ,
        input  logic [1:0]                      command_sector_erase            ,
        input  logic [1:0]                      command_block_erase             ,
        input  logic [1:0]                      command_chip_erase              ,
        input  logic [1:0]                      command_verf_erase              ,
        input  logic [1:0]                      command_prog_raw                ,
        input  logic [1:0]                      command_prog_enc                ,
        input  logic [1:0]                      command_read_to_ram             ,
        input  logic [1:0]                      command_read_decrypt            ,
        input  logic [1:0]                      command_flush_ram               ,
        input  logic [1:0]                      command_do_trim                 ,
        input  logic [1:0]                      command_do_hck                  ,
        input  logic [1:0]                      command_do_sec_ref              ,

        // Persisent configuration
        input  logic                            config_drr_en                   ,
        input  logic [2:0]                      config_page                     ,

        // Flash Memory access configruation
        input  logic [31:0]                     rm_prog_data                    ,
        input  logic [18:0]                     rm_address                      ,
        input  logic [127:0]                    rm_prog_mask                    ,

        // Status signals
        output logic                            status_op_auth_err_hwset        ,
        output logic                            status_op_done_hwset            ,
        output logic                            rm_erase_verf_err_hwset         ,
        output logic                            rm_decrypt_err_hwset            ,
        output logic                            rm_encrypt_err_hwset            ,

        // IDLE state of MCTRL
        output logic                            status_mctrl_idle               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB Slave (from crossbar)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            mctrl_ahb_hsel                  ,
        input  logic [C_MCTRL_ADDR_WIDTH-1:0]   mctrl_ahb_haddr                 ,
        input  logic                            mctrl_ahb_hwrite                ,
        input  logic [2:0]                      mctrl_ahb_hsize                 ,
        input  logic [1:0]                      mctrl_ahb_htrans                ,
        input  logic [31:0]                     mctrl_ahb_hwdata                ,
        output logic [31:0]                     mctrl_ahb_hrdata                ,
        input  logic                            mctrl_ahb_hready_in             ,
        output logic                            mctrl_ahb_hready                ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            dmi_req         [G_NUM_DMIS]    ,
        output logic                            dmi_gnt         [G_NUM_DMIS]    ,
        input  logic [31:0]                     dmi_wdata       [G_NUM_DMIS]    ,
        output logic [31:0]                     dmi_rdata       [G_NUM_DMIS]    ,
        input  logic [31:0]                     dmi_address     [G_NUM_DMIS]    ,
        input  logic [3:0]                      dmi_opcode      [G_NUM_DMIS]    ,
        output logic                            dmi_error       [G_NUM_DMIS]    ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interface to RAM Buffer
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]                     mctrl_ram_wdata                 ,
        output logic [08:0]                     mctrl_ram_addr                  ,
        output logic                            mctrl_ram_wr_en                 ,
        output logic                            mctrl_ram_req                   ,
        input  logic [31:0]                     mctrl_ram_rdata                 ,
        input  logic                            mctrl_ram_done                  ,

        output logic                            do_ram_flush                    ,
        input  logic                            ram_flush_done                  ,

        // RAM buffer ecc DED error
        input  logic                            ram_ecc_ded_hwset               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control interface to Flash Controller
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Commands to kick-off an action
        output logic [1:0]                      do_trim                         ,
        output logic [1:0]                      do_prog                         ,
        output logic [1:0]                      do_read                         ,
        output logic [1:0]                      do_erase                        ,
        output logic [1:0]                      do_verf_erase                   ,
        input  logic [1:0]                      fctrl_done                      ,
        input  logic                            fctrl_verif_err                 ,

        // Metadata
        output t_erase_kind                     fl_erase_kind                   ,
        output t_src_kind                       fl_read_src                     ,
        output t_src_kind                       fl_prog_src                     ,

        output logic [127:0]                    fl_prog_mask                    ,
        output logic [31:0]                     fl_wdata                        ,
        output logic [18:0]                     fl_address                      ,
        input  logic [31:0]                     fl_rdata                        ,

        // Configuration replaced by MCTRL
        output logic [2:0]                      fl_page_sel                     ,

        // FLASH ecc DED input
        input  logic                            fl_ecc_ded_hwset                ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Status signals from Flash controller
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            status_active                   ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control interface to ISAP
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            encrypt_req                     ,
        output logic                            decrypt_req                     ,

        input  logic                            isap_gnt                        ,
        input  logic [7:0]                      enc_dec_ok                      ,

        // Metadata
        output logic [15:0]                     text_len                        ,
        output logic [9:0]                      slot_index                      ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Lock bus
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                     lock_bus                        ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output  logic                           bit_flip_err
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MCTRL FW signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                            ahb_req                    ;
    logic [31:0]                     ahb_wdata                  ;
    logic [4:0]                      ahb_opcode                 ;
    logic [18:0]                     ahb_addr                   ;
    logic                            ahb_auth                   ;
    logic                            ahb_done                   ;
    logic [31:0]                     ahb_rdata                  ;

    logic                            dmi_mctrl_req              ;
    logic [31:0]                     dmi_mctrl_wdata            ;
    logic [4:0]                      dmi_mctrl_opcode           ;
    logic [31:0]                     dmi_mctrl_addr             ;
    logic                            dmi_mctrl_auth             ;
    logic                            dmi_mctrl_done             ;
    logic [31:0]                     dmi_mctrl_rdata            ;
    logic                            dmi_mctrl_error            ;

    logic                            rm_req                     ;
    logic [31:0]                     rm_wdata                   ;
    logic [4:0]                      rm_opcode                  ;
    logic [18:0]                     rm_addr                    ;
    logic                            rm_auth                    ;
    logic                            rm_done                    ;
    logic                            rm_erase_verf_err          ;
    logic                            rm_decrypt_err             ;
    logic                            rm_encrypt_err             ;

    logic [$clog2(G_NUM_DMIS)-1:0]   dmi_index                  ;


    fss_mctrl_firewall #(
        .G_NUM_DMIS                 (G_NUM_DMIS             ),
        .G_DMI_RIGHTS               (G_DMI_RIGHTS           ),
        .G_DMI_ENCRYPT              (G_DMI_ENCRYPT          ),
        .G_AHB_RIGHTS               (G_AHB_RIGHTS           ),
        .G_LOCK_KEY                 (G_LOCK_KEY             )
    ) i_fss_mctrl_firewall (
        // Clock and reset
        .clk_sys                    (clk_sys                ),
        .rst_mctrl                  (rst_mctrl              ),

        // AHB Slave (from crossbar)
        .mctrl_ahb_hsel             (mctrl_ahb_hsel         ),
        .mctrl_ahb_haddr            (mctrl_ahb_haddr        ),
        .mctrl_ahb_hwrite           (mctrl_ahb_hwrite       ),
        .mctrl_ahb_hsize            (mctrl_ahb_hsize        ),
        .mctrl_ahb_htrans           (mctrl_ahb_htrans       ),
        .mctrl_ahb_hwdata           (mctrl_ahb_hwdata       ),
        .mctrl_ahb_hrdata           (mctrl_ahb_hrdata       ),
        .mctrl_ahb_hready_in        (mctrl_ahb_hready_in    ),
        .mctrl_ahb_hready           (mctrl_ahb_hready       ),

        // FW <-> MCTRL

        // AHB
        .ahb_req                    (ahb_req                ),
        .ahb_wdata                  (ahb_wdata              ),
        .ahb_opcode                 (ahb_opcode             ),
        .ahb_addr                   (ahb_addr               ),
        .ahb_auth                   (ahb_auth               ),

        .ahb_done                   (ahb_done               ),
        .ahb_rdata                  (ahb_rdata              ),

        // DMI
        .dmi_mctrl_req              (dmi_mctrl_req          ),
        .dmi_mctrl_wdata            (dmi_mctrl_wdata        ),
        .dmi_mctrl_opcode           (dmi_mctrl_opcode       ),
        .dmi_mctrl_addr             (dmi_mctrl_addr         ),
        .dmi_mctrl_auth             (dmi_mctrl_auth         ),

        .dmi_mctrl_done             (dmi_mctrl_done         ),
        .dmi_mctrl_rdata            (dmi_mctrl_rdata        ),
        .dmi_mctrl_error            (dmi_mctrl_error        ),

        // Register map
        .rm_req                     (rm_req                 ),
        .rm_wdata                   (rm_wdata               ),
        .rm_opcode                  (rm_opcode              ),
        .rm_addr                    (rm_addr                ),
        .rm_auth                    (rm_auth                ),

        .rm_done                    (rm_done                ),
        .rm_erase_verf_err          (rm_erase_verf_err      ),
        .rm_decrypt_err             (rm_decrypt_err         ),
        .rm_encrypt_err             (rm_encrypt_err         ),

        //DMI interface index
        .dmi_index                  (dmi_index              ),

        // DMI Interfaces
        .dmi_req                    (dmi_req                ),
        .dmi_gnt                    (dmi_gnt                ),
        .dmi_wdata                  (dmi_wdata              ),
        .dmi_rdata                  (dmi_rdata              ),
        .dmi_address                (dmi_address            ),
        .dmi_opcode                 (dmi_opcode             ),
        .dmi_error                  (dmi_error              ),

        // Register map interface

        // Commands to execute an action
        .command_prog_one           (command_prog_one       ),
        .command_sector_erase       (command_sector_erase   ),
        .command_block_erase        (command_block_erase    ),
        .command_chip_erase         (command_chip_erase     ),
        .command_verf_erase         (command_verf_erase     ),
        .command_prog_raw           (command_prog_raw       ),
        .command_prog_enc           (command_prog_enc       ),
        .command_read_to_ram        (command_read_to_ram    ),
        .command_read_decrypt       (command_read_decrypt   ),
        .command_flush_ram          (command_flush_ram      ),
        .command_do_trim            (command_do_trim        ),
        .command_do_hck             (command_do_hck         ),
        .command_do_sec_ref         (command_do_sec_ref     ),

        // Flash Memory address
        .rm_op_address              (rm_address             ),
        // Flash Memory data
        .rm_prog_data               (rm_prog_data           ),

        // Flash Memory page
        .config_page                (config_page            ),

        // Status register hw_sets
        .rm_op_done_hwset           (status_op_done_hwset   ),
        .rm_erase_verf_err_hwset    (rm_erase_verf_err_hwset),
        .rm_decrypt_err_hwset       (rm_decrypt_err_hwset   ),
        .rm_encrypt_err_hwset       (rm_encrypt_err_hwset   ),
        .lock_bus                   (lock_bus               )
    );

    fss_mctrl_fsm # (
        .G_NUM_DMIS                 (G_NUM_DMIS             )
        ) i_fss_mctrl_fsm (
        // Clock and reset
        .clk_sys                    (clk_sys                ),
        .rst_mctrl                  (rst_mctrl              ),

        // Persisent configuration
        .config_drr_en              (config_drr_en          ),
        .config_page                (config_page            ),
        .rm_prog_mask               (rm_prog_mask           ),

        // State
        .status_mctrl_idle          (status_mctrl_idle      ),

        // FW <-> MCTRL

        // AHB
        .ahb_req                    (ahb_req                ),
        .ahb_wdata                  (ahb_wdata              ),
        .ahb_opcode                 (ahb_opcode             ),
        .ahb_addr                   (ahb_addr               ),
        .ahb_auth                   (ahb_auth               ),

        .ahb_done                   (ahb_done               ),
        .ahb_rdata                  (ahb_rdata              ),

        // DMI
        .dmi_mctrl_req              (dmi_mctrl_req          ),
        .dmi_mctrl_wdata            (dmi_mctrl_wdata        ),
        .dmi_mctrl_opcode           (dmi_mctrl_opcode       ),
        .dmi_mctrl_addr             (dmi_mctrl_addr         ),
        .dmi_mctrl_auth             (dmi_mctrl_auth         ),

        .dmi_mctrl_done             (dmi_mctrl_done         ),
        .dmi_mctrl_rdata            (dmi_mctrl_rdata        ),
        .dmi_mctrl_error            (dmi_mctrl_error        ),

        // Register map
        .rm_req                     (rm_req                 ),
        .rm_wdata                   (rm_wdata               ),
        .rm_opcode                  (rm_opcode              ),
        .rm_addr                    (rm_addr                ),
        .rm_auth                    (rm_auth                ),

        .rm_done                    (rm_done                ),
        .rm_erase_verf_err          (rm_erase_verf_err      ),
        .rm_decrypt_err             (rm_decrypt_err         ),
        .rm_encrypt_err             (rm_encrypt_err         ),

        .dmi_index                  (dmi_index              ),

        .auth_err_hwset             (status_op_auth_err_hwset),

        // MCTRL <-> FCTRL

        .do_trim                    (do_trim                ),
        .do_prog                    (do_prog                ),
        .do_read                    (do_read                ),
        .do_erase                   (do_erase               ),
        .do_verf_erase              (do_verf_erase          ),

        .fctrl_done                 (fctrl_done             ),
        .fctrl_verif_err            (fctrl_verif_err        ),

        // Metadata
        .fl_erase_kind              (fl_erase_kind          ),
        .fl_read_src                (fl_read_src            ),
        .fl_prog_src                (fl_prog_src            ),
        .fl_prog_mask               (fl_prog_mask           ),
        .fl_wdata                   (fl_wdata               ),
        .fl_address                 (fl_address             ),
        .fl_rdata                   (fl_rdata               ),

        // Configuration replaced by MCTRL
        .fl_page_sel                (fl_page_sel            ),

        // FLASH ecc ded hwset signal
        .fl_ecc_ded_hwset           (fl_ecc_ded_hwset       ),

        // MCTRL <-> RAM

        .mctrl_ram_wdata            (mctrl_ram_wdata        ),
        .mctrl_ram_addr             (mctrl_ram_addr         ),
        .mctrl_ram_wr_en            (mctrl_ram_wr_en        ),
        .mctrl_ram_req              (mctrl_ram_req          ),
        .mctrl_ram_rdata            (mctrl_ram_rdata        ),
        .mctrl_ram_done             (mctrl_ram_done         ),
        .do_ram_flush               (do_ram_flush           ),
        .ram_flush_done             (ram_flush_done         ),

        .ram_ecc_ded_hwset          (ram_ecc_ded_hwset      ),

        // MCTRL <-> ISAP

        .encrypt_req                (encrypt_req            ),
        .decrypt_req                (decrypt_req            ),

        .isap_gnt                   (isap_gnt               ),
        .enc_dec_ok                 (enc_dec_ok             ),

        // Metadata
        .text_len                   (text_len               ),
        .slot_index                 (slot_index             ),

        // Others
        .bit_flip_err               (bit_flip_err           )
    );

endmodule