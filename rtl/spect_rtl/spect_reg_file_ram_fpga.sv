/**************************************************************************************************
* SPECT - DTPH - Register File RAM - FPGA model
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* RAM for Register File "spect_reg_file" for FPGA implementation.
* Instantiates "ram_dp_reg_rd" from ts-common-blocks.
*
* Dimensions:
*   data width ...... 256
*   depth ........... 32
*   address width ... 5
*
**************************************************************************************************/

module spect_reg_file_ram (
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic            clk_sys         ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Main RAM Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [4:0]      i_address       ,
    input  logic            i_write         ,
    input  logic            i_read          ,
    input  logic [255:0]    i_data          ,
    output logic [255:0]    o_data          ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Scan Mode (placeholder to make interface compatible)
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic            scan_mode       ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // MBIST Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [1:0]      mbist_en        ,
    input  logic [1:0]      mbist_clk       ,
    input  logic [1:0]      mbist_cs        ,
    input  logic            mbist_write     ,
    input  logic [4:0]      mbist_addr      ,
    input  logic [127:0]    mbist_wdata     ,
    output logic [255:0]    mbist_rdata
);

    logic           cs;

    logic [4:0]  fin_addr [1:0];

    logic [1:0]  fin_clk;
    logic [1:0]  fin_cs;
    logic [1:0]  fin_write;
    logic [1:0]  fin_to_mem_write;
    logic [1:0]  fin_to_mem_read;
    logic [255:0] fin_wdata;
    logic [255:0] fin_rdata;


    assign cs = i_write | i_read;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // MEMORIES
    ///////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (genvar I = 0; I <= 1; I++) begin : reg_file_ram_insts

            assign fin_to_mem_write[I] = fin_write[I] && fin_cs[I];
            assign fin_to_mem_read[I] = (!fin_write[I]) && fin_cs[I];

            // Instance of ram_sp_dft_wrapper
            ram_sp_dft_wrapper #(
                .G_DATA_WIDTH       (128),
                .G_ADDR_WIDTH       (5),
                .G_BYTE_EN_WIDTH    (1)
            ) reg_file_dft_wrapper_inst (
                .scan_mode          (scan_mode),
                .mbist_en           (mbist_en[I]),
                .ram_clk            (clk_sys),
                .ram_cs             (cs),
                .ram_write          (i_write),
                .ram_addr           (i_address),
                .ram_wdata          (i_data[(I*128) +: 128]),
                .ram_rdata          (o_data[(I*128) +: 128]),
                .mbist_clk          (mbist_clk[I]),
                .mbist_cs           (mbist_cs[I]),
                .mbist_write        (mbist_write),
                .mbist_addr         (mbist_addr),
                .mbist_wdata        (mbist_wdata),
                .mbist_rdata        (mbist_rdata[(I*128) +: 128]),
                .tst_clk            (fin_clk[I]),
                .tst_cs             (fin_cs[I]),
                .tst_write          (fin_write[I]),
                .tst_addr           (fin_addr[I]),
                .tst_wdata          (fin_wdata[(I*128) +: 128]),
                .tst_rdata          (fin_rdata[(I*128) +: 128])
            );

            // Instance of ram_sp_reg_rd
            ram_sp_reg_rd #(
                .G_DATA_WIDTH       (128),
                .G_DEPTH            (32),
                .G_ADDR_WIDTH       (5)
            ) ram_inst (
                .clk                (fin_clk[I]),
                .data_in            (fin_wdata[(I*128) +: 128]),
                .address            (fin_addr[I]),
                .write              (fin_to_mem_write[I]),
                .read               (fin_to_mem_read[I]),
                .data_out           (fin_rdata[(I*128) +: 128])
            );
        end
    endgenerate

endmodule