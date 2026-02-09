/**************************************************************************************************
* SPECT constants ROM - FPGA/RTL model
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module spect_const_rom
    import spect_pkg::*;
#(
    parameter string        G_CONST_ROM_PATH = ""
)(
    input  logic                                clk_sys,
    input  logic [C_CONST_ROM_ADDR_WIDTH-1:0]   i_address,
    input  logic                                i_read,
    output logic [31:0]                         o_data,

    // MBIST Interface
    input  logic                                mbist_en,
    input  logic                                mbist_clk,
    input  logic                                mbist_cs,
    input  logic [C_CONST_ROM_ADDR_WIDTH-1:0]   mbist_addr,
    output logic [31:0]                         mbist_rdata,

    input  logic                                scan_mode
);

    // Internal signals
    logic                               fin_clk;
    logic                               fin_cs;
    logic [C_CONST_ROM_ADDR_WIDTH-1:0]  fin_addr;
    logic [31:0]                        fin_rdata;

    // DFT wrapper
    rom_dft_wrapper #(
        .G_DATA_WIDTH           (32                         ),
        .G_ADDR_WIDTH           (C_CONST_ROM_ADDR_WIDTH     )
    ) const_rom_dft_wrapper_inst (
        .scan_mode              (scan_mode                  ),
        // Application port
        .rom_clk                (clk_sys                    ),
        .rom_cs                 (i_read                     ),
        .rom_addr               (i_address                  ),
        .rom_rdata              (o_data                     ),
        // MBIST port
        .mbist_en               (mbist_en                   ),
        .mbist_clk              (mbist_clk                  ),
        .mbist_cs               (mbist_cs                   ),
        .mbist_addr             (mbist_addr                 ),
        .mbist_rdata            (mbist_rdata                ),
        // DFTWRP <-> ROM
        .tst_clk                (fin_clk                    ),
        .tst_cs                 (fin_cs                     ),
        .tst_addr               (fin_addr                   ),
        .tst_rdata              (fin_rdata                  )
    );

    // ROM FPGA model
    rom_sp_reg_rd #(
        .G_DATA_WIDTH           (32                         ),
        .G_DEPTH                (C_CONST_ROM_DEPTH          ),
        .G_ADDR_WIDTH           (C_CONST_ROM_ADDR_WIDTH     ),
        .G_PRELOAD_FILE         (G_CONST_ROM_PATH           )
    ) const_rom_inst (
        .clk                    (fin_clk                    ),
        .address                (fin_addr                   ),
        .read                   (fin_cs                     ),
        .data_out               (fin_rdata                  )
    );

endmodule
