/**************************************************************************************************
* FLASH subsystem RAM buffer
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_ram_buf (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys                 ,
        input  logic            rst                     ,
        input  logic            scan_mode               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // MAIN Controller interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Access bus
        input  logic [31:0]     mctrl_ram_wdata         ,
        input  logic [08:0]     mctrl_ram_addr          ,
        input  logic            mctrl_ram_wr_en         ,
        input  logic            mctrl_ram_req           ,
        output logic            mctrl_ram_done          ,

        // Flush Request
        input  logic            do_ram_flush            ,
        output logic            ram_flush_done          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Flash Controller interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]     fctrl_ram_wdata         ,
        input  logic [08:0]     fctrl_ram_addr          ,
        input  logic            fctrl_ram_wr_en         ,
        input  logic            fctrl_ram_req           ,
        output logic            fctrl_ram_done          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // ISAP interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]     isap_ram_wdata          ,
        input  logic [08:0]     isap_ram_addr           ,
        input  logic            isap_ram_wr_en          ,
        input  logic            isap_ram_req            ,
        output logic            isap_ram_gnt            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Common read data output
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]     ram_rdata               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // ECC outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            ram_ecc_sec             ,
        output logic            ram_ecc_ded             ,
        input  logic            ram_ecc_ena             ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // MBIST interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            mbist_en                ,
        input  logic            mbist_clk               ,
        input  logic            mbist_cs                ,
        input  logic            mbist_write             ,
        input  logic [6:0]      mbist_addr              ,
        input  logic [38:0]     mbist_wdata             ,
        output logic [38:0]     mbist_rdata             ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]     rubbish                 ,
        output logic            bit_flip_err
    );

    // RAM Buffer Memory Datapath
    logic [31:0]     ram_wdata_32_reg                   ;
    logic [31:0]     ram_rdata_32_corr                  ;
    logic [31:0]     ram_rdata_32_bypass                ;
    logic [38:0]     ram_wdata_39                       ;
    logic [38:0]     ram_rdata_39                       ;

    // RAM Buffer control inputs
    logic            ram_cs_reg                         ;
    logic            ram_we_reg                         ;
    logic [6:0]      ram_addr_reg                       ;

    // ECC "raw output"
    logic            ecc_ded_int                        ;
    logic            ecc_sec_int                        ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RAM Buffer controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_ram_buf_ctrl i_fss_ram_buf_ctrl (
        // Clock and reset
        .clk_sys                (clk_sys                ),
        .rst                    (rst                    ),
        .scan_mode              (scan_mode              ),

        // MAIN Controller interface
        .mctrl_ram_wdata        (mctrl_ram_wdata        ),
        .mctrl_ram_addr         (mctrl_ram_addr         ),
        .mctrl_ram_wr_en        (mctrl_ram_wr_en        ),
        .mctrl_ram_req          (mctrl_ram_req          ),
        .mctrl_ram_done         (mctrl_ram_done         ),

        .do_ram_flush           (do_ram_flush           ),
        .ram_flush_done         (ram_flush_done         ),

        // Flash Controller interface
        .fctrl_ram_wdata        (fctrl_ram_wdata        ),
        .fctrl_ram_addr         (fctrl_ram_addr         ),
        .fctrl_ram_wr_en        (fctrl_ram_wr_en        ),
        .fctrl_ram_req          (fctrl_ram_req          ),
        .fctrl_ram_done         (fctrl_ram_done         ),

        // ISAP interface
        .isap_ram_wdata         (isap_ram_wdata         ),
        .isap_ram_addr          (isap_ram_addr          ),
        .isap_ram_wr_en         (isap_ram_wr_en         ),
        .isap_ram_req           (isap_ram_req           ),
        .isap_ram_gnt           (isap_ram_gnt           ),

        // Common read data output
        .ram_rdata              (ram_rdata              ),

        // ECC outputs
        .ram_ecc_sec            (ram_ecc_sec            ),
        .ram_ecc_ded            (ram_ecc_ded            ),
        .ram_ecc_ena            (ram_ecc_ena            ),

        // Interface to RAM Buffer Memory and ECC
        .ram_wdata_32_reg       (ram_wdata_32_reg       ),
        .ram_rdata_32_corr      (ram_rdata_32_corr      ),
        .ram_rdata_32_bypass    (ram_rdata_32_bypass    ),

        .ram_cs_reg             (ram_cs_reg             ),
        .ram_we_reg             (ram_we_reg             ),
        .ram_addr_reg           (ram_addr_reg           ),

        .ecc_ded_int            (ecc_ded_int            ),
        .ecc_sec_int            (ecc_sec_int            ),

        // Others
        .rubbish                (rubbish                ),
        .bit_flip_err           (bit_flip_err           )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ECC encode / decode modules
    ///////////////////////////////////////////////////////////////////////////////////////////////
    prim_secded_39_32_enc i_prim_secded_39_32_enc(
        .data_i                 (ram_wdata_32_reg       ),
        .data_o                 (ram_wdata_39           )
    );

    prim_secded_39_32_dec i_prim_secded_39_32_dec (
        .data_i                 (ram_rdata_39           ),
        .data_o                 (ram_rdata_32_corr      ),
        .syndrome_o             (                       ),
        .err_o                  ({ecc_ded_int,
                                  ecc_sec_int}          )
    );

    assign ram_rdata_32_bypass = ram_rdata_39[31:0];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RAM Memory
    ///////////////////////////////////////////////////////////////////////////////////////////////
    fss_ram_buf_mem i_fss_ram_buf_mem(
        // Functional
        .ram_clk                (clk_sys                ),
        .ram_cs                 (ram_cs_reg             ),
        .ram_we                 (ram_we_reg             ),
        .ram_addr               (ram_addr_reg           ),
        .ram_wdata              (ram_wdata_39           ),
        .ram_rdata              (ram_rdata_39           ),

        // MBIST
        .mbist_en               (mbist_en               ),
        .mbist_clk              (mbist_clk              ),
        .mbist_cs               (mbist_cs               ),
        .mbist_write            (mbist_write            ),
        .mbist_addr             (mbist_addr             ),
        .mbist_wdata            (mbist_wdata            ),
        .mbist_rdata            (mbist_rdata            ),

        // Scan mode
        .scan_mode              (scan_mode              )
    );

endmodule