/**************************************************************************************************
* FSS ISAP encryption.
*
* Implements:
*   - ISAP controller
*   - ISAP datapath
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_isap import ts_isap_k_128_pkg::*; import fss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys_stealed     ,
        input  logic            rst                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Configuration from register map
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [127:0]    isap_nonce          ,
        input  logic [7:0]      key_cfg_ktype       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status input
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            encrypt_req         ,
        input  logic            decrypt_req         ,
        output logic            isap_gnt            ,
        output logic [7:0]      enc_dec_ok          ,
        input  logic [15:0]     text_len            ,
        input  logic [9:0]      slot_index          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RAM interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]     isap_ram_wdata      ,
        output logic [8:0]      isap_ram_addr       ,
        output logic            isap_ram_wr_en      ,
        output logic            isap_ram_req        ,
        input  logic            isap_ram_gnt        ,
        input  logic [31:0]     ram_rdata           ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // K-BUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            kbus_req            ,
        input  logic            kbus_gnt            ,
        output logic [31:0]     kbus_wdata          ,
        input  logic [31:0]     kbus_rdata          ,
        output logic [3:0]      kbus_opcode         ,
        output logic [7:0]      kbus_type           ,
        output logic [7:0]      kbus_slot           ,
        output logic [7:0]      kbus_offset         ,
        input  logic            kbus_error          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // R-BUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            rbus_gnt            ,
        output logic            rbus_req            ,
        output logic            rbus_fresh          ,
        input  logic [31:0]     rbus_rdata          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            bit_flip_err        ,
        input  logic            scan_mode
    );

    // Datapath routing control signals
    t_isap_rctrl    rctrl                           ;

    // ISAP Core control signals
    t_isap_cctrl    cctrl                           ;

    logic           isap_busy                       ;

    logic           bit_flip_err_ctrl               ;
    logic           bit_flip_err_dtpth              ;

    logic           kbus_req_set                    ;
    logic           kbus_req_clr                    ;

    logic [7:0]     tag_ok                          ;


    ////////////////////////////////////////////////////////////////////////////////////////////////
    // Controller
    ////////////////////////////////////////////////////////////////////////////////////////////////
    fss_isap_controller i_fss_isap_controller (
        // Clock and reset
        .clk_sys_stealed        (clk_sys_stealed    ),
        .rst                    (rst                ),

        // Control / Status input to main controller
        .encrypt_req            (encrypt_req        ),
        .decrypt_req            (decrypt_req        ),
        .isap_gnt               (isap_gnt           ),
        .enc_dec_ok             (enc_dec_ok         ),

        .text_len               (text_len           ),

        // Control/Status signals to/from datapath
        .rctrl                  (rctrl              ),
        .cctrl                  (cctrl              ),

        .kbus_req_set           (kbus_req_set       ),
        .kbus_req_clr           (kbus_req_clr       ),

        .isap_busy              (isap_busy          ),
        .tag_ok                 (tag_ok             ),

        // RAM interface
        .isap_ram_addr          (isap_ram_addr      ),
        .isap_ram_wr_en         (isap_ram_wr_en     ),
        .isap_ram_req           (isap_ram_req       ),
        .isap_ram_gnt           (isap_ram_gnt       ),

        // K-BUS master interface
        .kbus_req               (kbus_req           ),
        .kbus_gnt               (kbus_gnt           ),
        .kbus_error             (kbus_error         ),

        // R-BUS master interface
        .rbus_gnt               (rbus_gnt           ),
        .rbus_req               (rbus_req           ),
        .rbus_fresh             (rbus_fresh         ),

        // Bit flip error
        .bit_flip_err           (bit_flip_err_ctrl  )
    );


    ////////////////////////////////////////////////////////////////////////////////////////////////
    // Datapath (ISAP core + routing)
    ////////////////////////////////////////////////////////////////////////////////////////////////
    fss_isap_datapath i_fss_isap_datapath (
        // Clock and reset
        .clk_sys_stealed        (clk_sys_stealed    ),
        .rst                    (rst                ),

        // Configuration from register map
        .isap_nonce             (isap_nonce         ),
        .key_cfg_ktype          (key_cfg_ktype      ),

        // Control / Status signals from/to Main Controller
        .slot_index             (slot_index         ),

        // Control signals from FSS ISAP Controller
        .rctrl                  (rctrl              ),

        .kbus_req_set           (kbus_req_set       ),
        .kbus_req_clr           (kbus_req_clr       ),

        // Control/Status of ISAP Core itself
        .cctrl                  (cctrl              ),
        .isap_busy              (isap_busy          ),
        .tag_ok                 (tag_ok             ),

        // Connection to RAM Buffer
        .isap_ram_wdata         (isap_ram_wdata     ),
        .ram_rdata              (ram_rdata          ),

        // K-BUS master interface
        .kbus_wdata             (kbus_wdata         ),
        .kbus_rdata             (kbus_rdata         ),
        .kbus_opcode            (kbus_opcode        ),
        .kbus_type              (kbus_type          ),
        .kbus_slot              (kbus_slot          ),
        .kbus_offset            (kbus_offset        ),

        // R-BUS master interface
        .rbus_rdata             (rbus_rdata         ),

        // Others
        .scan_mode              (scan_mode          ),
        .bit_flip_err           (bit_flip_err_dtpth )
    );

    assign bit_flip_err = bit_flip_err_dtpth | bit_flip_err_ctrl;

endmodule