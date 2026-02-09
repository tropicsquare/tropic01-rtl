/**************************************************************************************************
* ISAP controller
*
* Implements:
*   - Controller FSM
*   - Handshake Handler
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_isap_controller import ts_isap_k_128_pkg::*; import fss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys_stealed             ,
        input  logic            rst                         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status input to main controller
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            encrypt_req                 ,
        input  logic            decrypt_req                 ,

        output logic            isap_gnt                    ,
        output logic [7:0]      enc_dec_ok                  ,

        input  logic [15:0]     text_len                    ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control/Status signals to/from datapath
        ///////////////////////////////////////////////////////////////////////////////////////////
        output t_isap_rctrl     rctrl                       ,
        output t_isap_cctrl     cctrl                       ,

        output logic            kbus_req_set                ,
        output logic            kbus_req_clr                ,

        input  logic            isap_busy                   ,
        input  logic [7:0]      tag_ok                      ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RAM interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [8:0]      isap_ram_addr               ,
        output logic            isap_ram_wr_en              ,
        output logic            isap_ram_req                ,
        input  logic            isap_ram_gnt                ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // K-BUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            kbus_req                    ,
        input  logic            kbus_gnt                    ,
        input  logic            kbus_error                  ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // R-BUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            rbus_gnt                    ,
        output logic            rbus_req                    ,
        output logic            rbus_fresh                  ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            bit_flip_err
    );

    logic               hsk_start                           ;
    logic               hsk_done                            ;
    logic               hsk_sample                          ;
    t_isap_hsk_kind     hsk_kind                            ;

    logic               bit_flip_err_hsk_handler            ;
    logic               bit_flip_err_fsm                    ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Handshake handler
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_isap_controller_hsk_handler i_fss_isap_controller_hsk_handler (
        // Clock and reset
        .clk_sys_stealed        (clk_sys_stealed            ),
        .rst                    (rst                        ),

        // Interface to ISAP Controller FSM
        .hsk_start              (hsk_start                  ),
        .hsk_kind               (hsk_kind                   ),
        .hsk_done               (hsk_done                   ),
        .hsk_sample             (hsk_sample                 ),
        .rbus_fresh_d           (rctrl.rbus_fresh_d         ),

        // Interface to Datapath and Handshake interfaces
        .kbus_req               (kbus_req                   ),
        .kbus_gnt               (kbus_gnt                   ),
        .kbus_req_set           (kbus_req_set               ),
        .kbus_req_clr           (kbus_req_clr               ),

        .rbus_req               (rbus_req                   ),
        .rbus_gnt               (rbus_gnt                   ),
        .rbus_fresh             (rbus_fresh                 ),

        .isap_ram_req           (isap_ram_req               ),
        .isap_ram_gnt           (isap_ram_gnt               ),

        // Other
        .bit_flip_err           (bit_flip_err_hsk_handler   )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_isap_controller_fsm i_fss_isap_controller_fsm (
        // Clock and reset
        .clk_sys_stealed        (clk_sys_stealed            ),
        .rst                    (rst                        ),

        // Control / Status input to Main controller
        .encrypt_req            (encrypt_req                ),
        .decrypt_req            (decrypt_req                ),

        .isap_gnt               (isap_gnt                   ),
        .enc_dec_ok             (enc_dec_ok                     ),

        .text_len               (text_len                   ),

        // Control / Status signals to/from datapath
        .rctrl                  (rctrl                      ),
        .cctrl                  (cctrl                      ),

        .isap_busy              (isap_busy                  ),
        .tag_ok                 (tag_ok                     ),

        // Communication with Handshake handler
        .hsk_start              (hsk_start                  ),
        .hsk_kind               (hsk_kind                   ),
        .hsk_done               (hsk_done                   ),
        .hsk_sample             (hsk_sample                 ),

        // RAM interface
        .isap_ram_addr          (isap_ram_addr              ),
        .isap_ram_wr_en         (isap_ram_wr_en             ),

        // K-BUS master interface
        .kbus_error             (kbus_error                 ),

        // Others
        .bit_flip_err           (bit_flip_err_fsm           )
    );

    assign bit_flip_err = bit_flip_err_fsm | bit_flip_err_hsk_handler;

endmodule