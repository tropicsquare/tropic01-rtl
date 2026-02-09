/**************************************************************************************************
* CPU Subsystem - Instruction ROM (FPGA implementation)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cpuss_instruction_rom import cpuss_pkg::*; #(
    parameter G_ROM_CODE_PATH        = ""
)(
    input  logic                                    rst,
    input  logic                                    clk_sys_memories,

    input  logic [C_CPUSS_IROM_ADDR_WIDTH-1:0]      instr_rom_address,
    input  logic                                    instr_rom_read,

    // Only to keep interface
    input  logic                                    scan_mode,

    output logic [C_CPUSS_BUS_WITH_INTG_WIDTH-1:0]  instr_rom_data_out
`ifdef TS_MBIST
    ,
    // MBIST Interface
    input  logic                                    mbist_en,
    input  logic                                    mbist_clk,
    input  logic                                    mbist_cs,
    input  logic [C_CPUSS_IROM_ADDR_WIDTH-3:0]      mbist_addr,
    output logic [C_CPUSS_BUS_WITH_INTG_WIDTH-1:0]  mbist_rdata
`endif
);

    // Final port to the memory
    logic                                   fin_clk;
    logic                                   fin_cs;
    logic [C_CPUSS_IROM_ADDR_WIDTH-3:0]     fin_addr;
    logic [C_CPUSS_BUS_WITH_INTG_WIDTH-1:0] fin_rdata;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DFT WRAPPER
    ///////////////////////////////////////////////////////////////////////////////////////////////
    rom_dft_wrapper #(
        .G_DATA_WIDTH       (C_CPUSS_BUS_WITH_INTG_WIDTH),
        .G_ADDR_WIDTH       (C_CPUSS_IROM_ADDR_WIDTH-2)
    ) intruction_rom_dft_wrapper_inst (
        .scan_mode          (scan_mode),

        // Application port
        .rom_clk            (clk_sys_memories),
        .rom_cs             (instr_rom_read),
        .rom_addr           (instr_rom_address[C_CPUSS_DRAM_ADDR_WIDTH-1:2]),
        .rom_rdata          (instr_rom_data_out),
`ifdef TS_MBIST
        // MBIST port
        .mbist_en           (mbist_en),
        .mbist_clk          (mbist_clk),
        .mbist_cs           (mbist_cs),
        .mbist_addr         (mbist_addr),
        .mbist_rdata        (mbist_rdata),
`endif
        // Final port to the memory
        .tst_clk            (fin_clk),
        .tst_cs             (fin_cs),
        .tst_addr           (fin_addr),
        .tst_rdata          (fin_rdata)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ROM Instance
    ///////////////////////////////////////////////////////////////////////////////////////////////
    rom_sp_reg_rd #(
        .G_DATA_WIDTH   (C_CPUSS_BUS_WITH_INTG_WIDTH),
        .G_DEPTH        (C_CPUSS_IROM_DEPTH),
        .G_ADDR_WIDTH   (C_CPUSS_IROM_ADDR_WIDTH-2),
        .G_PRELOAD_FILE (G_ROM_CODE_PATH)
    ) rom_sp_reg_rd_inst (
        .clk            (fin_clk),
        .address        (fin_addr),
        .read           (fin_cs),
        .data_out       (fin_rdata)
    );

endmodule