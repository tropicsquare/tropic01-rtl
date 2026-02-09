/**************************************************************************************************
* CPU Subsystem - Data RAM (FPGA implementation)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cpuss_data_ram import cpuss_pkg::*; (
    input  logic                                rst,
    input  logic                                clk_sys_memories,

    input  logic [C_CPUSS_BUS_WIDTH-1:0]        data_ram_data_in,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  data_ram_data_in_intg,
    input  logic [C_CPUSS_DRAM_ADDR_WIDTH-1:0]  data_ram_address,
    input  logic                                data_ram_write,
    input  logic                                data_ram_read,
    input  logic [C_CPUSS_BYTE_CNT-1:0]         data_ram_byte_enable,
    input  logic                                data_ram_dirty_bit,

    // Only to keep interface
    input  logic                                scan_mode,

    output logic [C_CPUSS_BUS_WIDTH-1:0]        data_ram_data_out,
    output logic [C_CPUSS_DATA_INTG_WIDTH:0]    data_ram_data_out_intg
`ifdef TS_MBIST
    ,
    // MBIST Interface
    input  logic                                mbist_en,
    input  logic                                mbist_clk,
    input  logic                                mbist_cs,
    input  logic                                mbist_write,
    input  logic [C_CPUSS_DRAM_ADDR_WIDTH-3:0]  mbist_addr,
    input  logic [39:0]                         mbist_wdata,
    output logic [39:0]                         mbist_rdata
`endif
);

    // XPM memory initialization
    // - synthesis : .mem file should be loaded
    // - simulation: path to init files should be overwritten or .mem files has to be copied to simulation run directory
    localparam MEM_INIT_FILE         = "cpu_dram_init.mem";

    logic [4:0]     we;
    logic [4:0]     re;

    logic [39:0]    read_data_intg;
    logic           cs;
    logic [4:0]     write_be;
    logic [39:0]    write_data;
    logic [39:0]    read_data;

    // Final port to the memory
    logic                                   fin_clk;
    logic                                   fin_cs;
    logic [4:0]                             fin_write;
    logic [C_CPUSS_DRAM_ADDR_WIDTH-3 : 0]   fin_addr;
    logic [39:0]                            fin_wdata;
    logic [39:0]                            fin_rdata;
    logic                                   fin_we;

    assign cs = data_ram_write | data_ram_read;

    genvar i;
    for (i=0; i<4; i++) begin
        assign write_be[i] = data_ram_byte_enable[i] & data_ram_write;
    end


    assign write_be[4]       = (write_be[3:0] == 4'b0000) ? 1'b0 : 1'b1;
    assign write_data[31:0]  = data_ram_data_in;
    assign write_data[38:32] = data_ram_data_in_intg;
    assign write_data[39]    = data_ram_dirty_bit;

    assign data_ram_data_out      = read_data[31:0];
    assign data_ram_data_out_intg = read_data[39:32];


    ram_sp_dft_wrapper #(
        .G_DATA_WIDTH       (40),
        .G_ADDR_WIDTH       (C_CPUSS_DRAM_ADDR_WIDTH-2),
        .G_BYTE_EN_WIDTH    (5)
    ) data_ram_dft_wrapper_inst (
        .scan_mode          (scan_mode),

        // Application port
        .ram_clk            (clk_sys_memories),
        .ram_cs             (cs),
        .ram_write          (write_be),
        .ram_addr           (data_ram_address[C_CPUSS_DRAM_ADDR_WIDTH-1:2]),
        .ram_wdata          (write_data),
        .ram_rdata          (read_data),
`ifdef TS_MBIST
        // MBIST port
        .mbist_en           (mbist_en),
        .mbist_clk          (mbist_clk),
        .mbist_cs           (mbist_cs),
        .mbist_write        (mbist_write),
        .mbist_addr         (mbist_addr),
        .mbist_wdata        (mbist_wdata),
        .mbist_rdata        (mbist_rdata),
`endif
        // Final port to the memory
        .tst_clk            (fin_clk),
        .tst_cs             (fin_cs),
        .tst_write          (fin_write),
        .tst_addr           (fin_addr),
        .tst_wdata          (fin_wdata),
        .tst_rdata          (fin_rdata)
    );

    assign fin_we = (fin_write != 0);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RAM model instance - one instance for each byte
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (i = 0; i < 5; i++) begin : bytes

            assign we[i] = fin_cs & fin_we & fin_write[i];
            assign re[i] = fin_cs & !fin_we;

            ram_sp_reg_rd #(
                .G_DATA_WIDTH   (8),
                .G_DEPTH        (C_CPUSS_DRAM_DEPTH),
                .G_ADDR_WIDTH   (C_CPUSS_DRAM_ADDR_WIDTH-2)
            ) ram_sp_inst (
                .clk            (fin_clk),
                .data_in        (fin_wdata[i*8+7:i*8]),
                .address        (fin_addr),
                .write          (we[i]),
                .read           (re[i]),

                .data_out       (fin_rdata[i*8+7:i*8])
            );
        end
    endgenerate;

endmodule