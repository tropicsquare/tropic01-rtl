/**************************************************************************************************
* SPECT Data RAM Out
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module spect_data_ram_out
    import spect_pkg::*;
(
    input   logic                                   clk_sys,
    input   logic [C_DATA_RAM_OUT_ADDR_WIDTH-1 : 0] i_address,
    input   logic                                   i_write,
    input   logic                                   i_read,
    input   logic [31:0]                            i_data,
    output  logic [31:0]                            o_data,

    // MBIST Interface
    input   logic                                   mbist_en,
    input   logic                                   mbist_clk,
    input   logic                                   mbist_cs,
    input   logic                                   mbist_write,
    input   logic [C_DATA_RAM_OUT_ADDR_WIDTH-1 : 0] mbist_addr,
    input   logic [31:0]                            mbist_wdata,
    output  logic [31:0]                            mbist_rdata,

    // Just to keep interface compatible, no effect
    input   logic                                   scan_mode
);

    logic                                   cs;
    logic                                   fin_clk;
    logic                                   fin_cs;
    logic                                   fin_write;
    logic [C_DATA_RAM_OUT_ADDR_WIDTH-1 : 0] fin_addr;
    logic [31:0]                            fin_wdata;
    logic [31:0]                            fin_rdata;
    logic                                   fin_to_mem_write;
    logic                                   fin_to_mem_read;

    assign cs = i_write | i_read;

    // DFT WRAPPER
    ram_sp_dft_wrapper #(
        .G_DATA_WIDTH       (32                         ),
        .G_ADDR_WIDTH       (C_DATA_RAM_OUT_ADDR_WIDTH  )
    ) data_ram_out_dft_wrapper_inst (
        .scan_mode          (scan_mode                  ),

        // Application port
        .ram_clk            (clk_sys                    ),
        .ram_cs             (cs                         ),
        .ram_write          (i_write                    ),
        .ram_addr           (i_address                  ),
        .ram_wdata          (i_data                     ),
        .ram_rdata          (o_data                     ),
`ifdef TS_MBIST
        // MBIST port
        .mbist_en           (mbist_en                   ),
        .mbist_clk          (mbist_clk                  ),
        .mbist_cs           (mbist_cs                   ),
        .mbist_write        (mbist_write                ),
        .mbist_addr         (mbist_addr                 ),
        .mbist_wdata        (mbist_wdata                ),
        .mbist_rdata        (mbist_rdata                ),
`endif
        // Final port to the memory
        .tst_clk            (fin_clk                    ),
        .tst_cs             (fin_cs                     ),
        .tst_write          (fin_write                  ),
        .tst_addr           (fin_addr                   ),
        .tst_wdata          (fin_wdata                  ),
        .tst_rdata          (fin_rdata                  )
    );

    assign fin_to_mem_write = fin_write & fin_cs;
    assign fin_to_mem_read = (~fin_write) & fin_cs;

    ram_sp_reg_rd #(
        .G_DATA_WIDTH       (32                         ),
        .G_DEPTH            (C_DATA_RAM_OUT_DEPTH       ),
        .G_ADDR_WIDTH       (C_DATA_RAM_OUT_ADDR_WIDTH  )
    ) ram_inst (
        .clk                (fin_clk                    ),
        .data_in            (fin_wdata                  ),
        .address            (fin_addr                   ),
        .write              (fin_to_mem_write           ),
        .read               (fin_to_mem_read            ),
        .data_out           (fin_rdata                  )
    );

endmodule