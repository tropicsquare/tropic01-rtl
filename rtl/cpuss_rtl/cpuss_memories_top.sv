/**************************************************************************************************
* CPU Subsystem - Memories (Instruction ROM/RAM, Data RAM)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cpuss_memories import cpuss_pkg::*; #(
    parameter G_ROM_CODE_PATH            = ""
)(
    input logic                                 clk_sys_memories,
    input logic                                 scan_mode,
    input logic                                 rst,

    // Instruction ROM
    input  logic [C_CPUSS_IROM_ADDR_WIDTH-1:0]  instr_rom_address,
    input  logic                                instr_rom_read,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        instr_rom_data_out,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  instr_rom_data_out_intg,

    // Instruction RAM
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        instr_ram_data_in,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  instr_ram_data_in_intg,
    input  logic [C_CPUSS_IRAM_ADDR_WIDTH-1:0]  instr_ram_address,
    input  logic                                instr_ram_write,
    input  logic                                instr_ram_read,
    input  logic [C_CPUSS_BYTE_CNT-1:0]         instr_ram_byte_enable,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        instr_ram_data_out,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  instr_ram_data_out_intg,

    // Data RAM
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        data_ram_data_in,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  data_ram_data_in_intg,
    input  logic [C_CPUSS_DRAM_ADDR_WIDTH-1:0]  data_ram_address,
    input  logic                                data_ram_write,
    input  logic                                data_ram_read,
    input  logic [C_CPUSS_BYTE_CNT-1:0]         data_ram_byte_enable,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        data_ram_data_out,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  data_ram_data_out_intg
`ifdef TS_MBIST
    ,
    // MBIST Interface
    input  logic [2:0]                              mbist_en,
    input  logic [2:0]                              mbist_clk,
    input  logic [2:0]                              mbist_cs,
    input  logic                                    mbist_write,
    input  logic [C_CPUSS_MBIST_ADDR_WIDTH-1:0]     mbist_addr,
    input  logic [C_CPUSS_MBIST_WDATA_WIDTH-1:0]    mbist_wdata,
    output logic [C_CPUSS_MBIST_RDATA_WIDTH-1:0]    mbist_rdata
`endif
);
    logic [C_CPUSS_BUS_WITH_INTG_WIDTH-1:0]     instr_rom_data_out_local;

    logic [C_CPUSS_DATA_INTG_WIDTH:0]           instr_ram_data_out_intg_local;
    logic [C_CPUSS_BUS_WIDTH-1:0]               instr_ram_data_out_local;
    logic                                       instr_ram_dirty_bit_local;

    logic [C_CPUSS_DATA_INTG_WIDTH:0]           data_ram_data_out_intg_local;
    logic [C_CPUSS_BUS_WIDTH-1:0]               data_ram_data_out_local;
    logic                                       data_ram_dirty_bit_local;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Instruction ROM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_instruction_rom #(
        .G_ROM_CODE_PATH        (G_ROM_CODE_PATH)
    ) cpuss_instruction_rom_inst (
        .rst                    (rst),
        .clk_sys_memories       (clk_sys_memories),

        .instr_rom_address      (instr_rom_address),
        .instr_rom_read         (instr_rom_read),

        .scan_mode              (scan_mode),

        .instr_rom_data_out     (instr_rom_data_out_local)
`ifdef TS_MBIST
        ,
        .mbist_en               (mbist_en[2]),
        .mbist_clk              (mbist_clk[2]),
        .mbist_cs               (mbist_cs[2]),
        .mbist_addr             (mbist_addr[C_CPUSS_IROM_ADDR_WIDTH-3:0]),
        .mbist_rdata            (mbist_rdata[C_CPUSS_MBIST_IROM_I+38:C_CPUSS_MBIST_IROM_I])
`endif
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Instruction RAM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_instruction_ram cpuss_instruction_ram_inst(
        .rst                    (rst),
        .clk_sys_memories       (clk_sys_memories),

        .instr_ram_data_in      (instr_ram_data_in),
        .instr_ram_data_in_intg (instr_ram_data_in_intg),
        .instr_ram_address      (instr_ram_address),
        .instr_ram_write        (instr_ram_write),
        .instr_ram_read         (instr_ram_read),
        .instr_ram_byte_enable  (instr_ram_byte_enable),
        .instr_ram_dirty_bit    (instr_ram_dirty_bit_local),

        .scan_mode              (scan_mode),

        .instr_ram_data_out     (instr_ram_data_out_local),
        .instr_ram_data_out_intg(instr_ram_data_out_intg_local)
`ifdef TS_MBIST
        ,
        .mbist_en               (mbist_en[1]),
        .mbist_clk              (mbist_clk[1]),
        .mbist_cs               (mbist_cs[1]),
        .mbist_write            (mbist_write),
        .mbist_addr             (mbist_addr[C_CPUSS_IRAM_ADDR_WIDTH-3:0]),
        .mbist_wdata            (mbist_wdata[39:0]),
        .mbist_rdata            (mbist_rdata[C_CPUSS_MBIST_IRAM_I+39:C_CPUSS_MBIST_IRAM_I])
`endif
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Data RAM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_data_ram cpuss_data_ram_inst(
        .rst                    (rst),
        .clk_sys_memories       (clk_sys_memories),

        .data_ram_data_in       (data_ram_data_in),
        .data_ram_data_in_intg  (data_ram_data_in_intg),
        .data_ram_address       (data_ram_address),
        .data_ram_write         (data_ram_write),
        .data_ram_read          (data_ram_read),
        .data_ram_byte_enable   (data_ram_byte_enable),
        .data_ram_dirty_bit     (data_ram_dirty_bit_local),

        .scan_mode              (scan_mode),

        .data_ram_data_out      (data_ram_data_out_local),
        .data_ram_data_out_intg (data_ram_data_out_intg_local)
`ifdef TS_MBIST
        ,
        .mbist_en               (mbist_en[0]),
        .mbist_clk              (mbist_clk[0]),
        .mbist_cs               (mbist_cs[0]),
        .mbist_write            (mbist_write),
        .mbist_addr             (mbist_addr[C_CPUSS_DRAM_ADDR_WIDTH-3:0]),
        .mbist_wdata            (mbist_wdata[39:0]),
        .mbist_rdata            (mbist_rdata[C_CPUSS_MBIST_DRAM_I+39:C_CPUSS_MBIST_DRAM_I])
`endif
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Memory read logic
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_memories_read_logic cpuss_memories_read_logic_inst(
        .clk_sys_memories           (clk_sys_memories),
        .rst                        (rst),

    // Instruction ROM
        .i_instr_rom_read           (instr_rom_read),
        .i_instr_rom_data_out       (instr_rom_data_out_local),
        .o_instr_rom_data_out       (instr_rom_data_out),
        .o_instr_rom_data_out_intg  (instr_rom_data_out_intg),

    // Instruction RAM
        .i_instr_ram_write          (instr_ram_write),
        .i_instr_ram_read           (instr_ram_read),
        .o_instr_ram_dirty_bit      (instr_ram_dirty_bit_local),
        .i_instr_ram_byte_enable    (instr_ram_byte_enable),
        .i_instr_ram_data_out       (instr_ram_data_out_local),
        .o_instr_ram_data_out       (instr_ram_data_out),
        .i_instr_ram_data_out_intg  (instr_ram_data_out_intg_local),
        .o_instr_ram_data_out_intg  (instr_ram_data_out_intg),

    // Data RAM
        .i_data_ram_write           (data_ram_write),
        .i_data_ram_read            (data_ram_read),
        .o_data_ram_dirty_bit       (data_ram_dirty_bit_local),
        .i_data_ram_byte_enable     (data_ram_byte_enable),
        .i_data_ram_data_out        (data_ram_data_out_local),
        .o_data_ram_data_out        (data_ram_data_out),
        .i_data_ram_data_out_intg   (data_ram_data_out_intg_local),
        .o_data_ram_data_out_intg   (data_ram_data_out_intg)
);


endmodule