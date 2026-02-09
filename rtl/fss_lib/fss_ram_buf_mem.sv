/**************************************************************************************************
* FLASH subsystem ram memory wrapper FPGA implementation
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_ram_buf_mem (
    // Functional
    input  logic            ram_clk     ,
    input  logic            ram_cs      ,
    input  logic            ram_we      ,
    input  logic [6:0]      ram_addr    ,
    input  logic [38:0]     ram_wdata   ,
    output logic [38:0]     ram_rdata   ,

    // MBIST
    input  logic            mbist_en    ,
    input  logic            mbist_clk   ,
    input  logic            mbist_cs    ,
    input  logic            mbist_write ,
    input  logic [6:0]      mbist_addr  ,
    input  logic [38:0]     mbist_wdata ,
    output logic [38:0]     mbist_rdata ,

    // Scan mode
    input logic             scan_mode
    );

    //memory connection signals
    logic                   tst_clk     ;
    logic                   tst_cs      ;
    logic                   tst_we      ;
    logic [6:0]             tst_addr    ;
    logic [38:0]            tst_wdata   ;
    logic [38:0]            tst_rdata   ;

    //ram_sp read and write
    logic                   ram_we_i;
    logic                   ram_re_i;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // DFT wrapper
    ///////////////////////////////////////////////////////////////////////////////////////////
    ram_sp_dft_wrapper  #(
        .G_DATA_WIDTH   (39             ),
        .G_ADDR_WIDTH   (7              ),
        .G_BYTE_EN_WIDTH(1              )
        ) i_ram_sp_dft_wrapper (
        // Control signals
        .scan_mode      (scan_mode      ),

        // Application port
        .ram_clk        (ram_clk        ),
        .ram_cs         (ram_cs         ),
        .ram_write      (ram_we         ),
        .ram_addr       (ram_addr       ),
        .ram_wdata      (ram_wdata      ),
        .ram_rdata      (ram_rdata      ),
`ifdef TS_MBIST
        // MBIST port
        .mbist_en       (mbist_en       ),
        .mbist_clk      (mbist_clk      ),
        .mbist_cs       (mbist_cs       ),
        .mbist_write    (mbist_write    ),
        .mbist_addr     (mbist_addr     ),
        .mbist_wdata    (mbist_wdata    ),
        .mbist_rdata    (mbist_rdata    ),
`endif
        // Final port to the memory
        .tst_clk        (tst_clk        ),
        .tst_cs         (tst_cs         ),
        .tst_write      (tst_we         ),
        .tst_addr       (tst_addr       ),
        .tst_wdata      (tst_wdata      ),
        .tst_rdata      (tst_rdata      )
    );

    assign ram_we_i   =  tst_cs &  tst_we;
    assign ram_re_i   =  tst_cs & !tst_we;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Inferrable RAM model itself
    ///////////////////////////////////////////////////////////////////////////////////////////
    ram_sp_reg_rd #(
        .G_DATA_WIDTH   (39),
        .G_DEPTH        (128),
        .G_ADDR_WIDTH   (7)
    ) ram_sp_inst (
        .clk            (tst_clk),
        .data_in        (tst_wdata),
        .address        (tst_addr),
        .write          (ram_we_i),
        .read           (ram_re_i),

        .data_out       (tst_rdata)
    );

endmodule