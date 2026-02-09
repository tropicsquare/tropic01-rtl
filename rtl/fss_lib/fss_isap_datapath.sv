/**************************************************************************************************
* ISAP Datapath
*
* Implements:
*   - ISAP Core
*   - ISAP Datapath routing
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_isap_datapath import ts_isap_k_128_pkg::*; import fss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys_stealed                     ,
        input  logic            rst                                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Configuration from register map
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [127:0]    isap_nonce                          ,
        input  logic [7:0]      key_cfg_ktype                       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status signals from/to Main Controller
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [9:0]      slot_index                          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals from FSS ISAP Controller
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control of ISAP datapath registers
        input  t_isap_rctrl     rctrl                               ,

        input  logic            kbus_req_set                        ,
        input  logic            kbus_req_clr                        ,

        // Control/Status of ISAP Core itself
        input  t_isap_cctrl     cctrl                               ,
        output logic            isap_busy                           ,
        output logic [7:0]      tag_ok                              ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Connection to RAM Buffer
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]     isap_ram_wdata                      ,
        input  logic [31:0]     ram_rdata                           ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // K-BUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]     kbus_wdata                          ,
        input  logic [31:0]     kbus_rdata                          ,
        output logic [3:0]      kbus_opcode                         ,
        output logic [7:0]      kbus_type                           ,
        output logic [7:0]      kbus_slot                           ,
        output logic [7:0]      kbus_offset                         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // R-BUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]     rbus_rdata                          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            scan_mode                           ,
        output logic            bit_flip_err
    );

    logic           clk_sys_isap                                    ;
    logic           clk_sys_routing                                 ;

    logic [15:0]    isap_data_in                                    ;
    logic [15:0]    isap_data_out                                   ;

    logic [127:0]   isap_tag_in                                     ;
    logic [127:0]   isap_tag_out                                    ;

    logic [127:0]   scratchpad_128                                  ;

    logic [127:0]   isap_key_in                                     ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP Datapath routing
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_isap_datapath_routing i_fss_isap_datapath_routing (
        // Clock and reset
        .clk_sys_stealed            (clk_sys_routing                ),
        .rst                        (rst                            ),

        // Configuration from register map
        .isap_nonce                 (isap_nonce                     ),
        .key_cfg_ktype              (key_cfg_ktype                  ),

        // Control / Status signals from/to Main Controller
        .slot_index                 (slot_index                     ),

        // Control signals from FSS ISAP Controller
        .rctrl                      (rctrl                          ),
        .kbus_req_set               (kbus_req_set                   ),
        .kbus_req_clr               (kbus_req_clr                   ),

        // Connection to ISAP core
        .isap_data_in               (isap_data_in                   ),
        .isap_key_in                (isap_key_in                    ),

        .scratchpad_128             (scratchpad_128                 ),

        .isap_data_out              (isap_data_out                  ),
        .isap_tag_out               (isap_tag_out                   ),

        // Connection to RAM Buffer
        .isap_ram_wdata             (isap_ram_wdata                 ),
        .ram_rdata                  (ram_rdata                      ),

        // K-BUS master interface
        .kbus_wdata                 (kbus_wdata                     ),
        .kbus_rdata                 (kbus_rdata                     ),
        .kbus_opcode                (kbus_opcode                    ),
        .kbus_type                  (kbus_type                      ),
        .kbus_slot                  (kbus_slot                      ),
        .kbus_offset                (kbus_offset                    ),

        // R-BUS master interface
        .rbus_rdata                 (rbus_rdata                     )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP Core
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_isap_k_128_top i_ts_isap_k_128_top (

        // Clock and synchronized reset
        .clk                        (clk_sys_isap                   ),
        .rst                        (rst                            ),

        // Manufacturing testability
        .scan_mode                  (scan_mode                      ),

        // Control / Status signals
        .data_in_valid              (cctrl.data_in_valid            ),
        .data_in_type               (cctrl.data_in_type             ),

        .compute_share_c            (cctrl.compute_share_c          ),
        .init_enc                   (cctrl.init_enc                 ),
        .init_mac                   (cctrl.init_mac                 ),

        .compute_enc_permutation    (cctrl.compute_enc_permutation  ),
        .compute_mac_permutation    (cctrl.compute_mac_permutation  ),

        .finish_ass_data            (cctrl.finish_ass_data          ),
        .finish_mac                 (cctrl.finish_mac               ),

        .busy                       (isap_busy                      ),

        // Datapath input / output
        .data_in                    (isap_data_in                   ),
        .key_in                     (isap_key_in                    ),
        .nonce_in                   (scratchpad_128                 ),
        .tag_in                     (scratchpad_128                 ),

        .data_out                   (isap_data_out                  ),
        .tag_out                    (isap_tag_out                   ),

        .tag_ok                     (tag_ok                         ),

        // Error output - Indicates bit flip on FSM state vector
        .bit_flip_err               (bit_flip_err                   )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP Core clock controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_isap_datapath_clk_ctrl i_fss_isap_datapath_clk_ctrl (
        // Clock and reset
        .rst                        (rst                            ),
        .clk_sys_stealed            (clk_sys_stealed                ),
        .clk_sys_isap               (clk_sys_isap                   ),
        .clk_sys_routing            (clk_sys_routing                ),

        // Conditions enabling clocks for the ISAP core
        .cctrl                      (cctrl                          ),
        .isap_busy                  (isap_busy                      ),

        // Conditions enabling clocks for the ISAP routing
        .scratchpad_128_ce          (rctrl.scratchpad_128_ce        ),
        .scratchpad_32_ce           (rctrl.scratchpad_32_ce         ),
        .isap_key_ce                (rctrl.isap_key_ce              ),
        .kbus_req_set               (kbus_req_set                   ),
        .kbus_req_clr               (kbus_req_clr                   ),

        // Others
        .scan_mode                  (scan_mode                      )
    );

endmodule