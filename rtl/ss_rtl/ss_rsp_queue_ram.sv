/**************************************************************************************************
* Serial subsystem - Response queue RAM (RTL implementation)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ss_rsp_queue_ram # (
        parameter G_RSP_QUEUE_DEPTH = 64
    )(
        input  logic                                    clk_write,
        input  logic                                    clk_read,
        input  logic [31:0]                             data_in,
        input  logic [$clog2(G_RSP_QUEUE_DEPTH)-1:0]    wr_address,
        input  logic [$clog2(G_RSP_QUEUE_DEPTH)-1:0]    rd_address,
        input  logic                                    write,
        input  logic                                    read,

        // Scan mode (not used on FPGA, only placeholder to keep interface)
        input  logic                                    scan_mode,

        output logic [31:0]                             data_out
`ifdef TS_MBIST
        ,
        // MBIST interface
        input  logic                                    mbist_en,
        input  logic                                    mbist_clk,
        input  logic                                    mbist_cs,
        input  logic                                    mbist_write,
        input  logic [$clog2(G_RSP_QUEUE_DEPTH)-1 : 0]  mbist_addr,
        input  logic [31:0]                             mbist_wdata,
        output logic [31:0]                             mbist_rdata
`endif
    );

    // Final port to the memory
    logic                                   fin_clk_rd;
    logic                                   fin_clk_wr;
    logic                                   fin_cs_rd;
    logic                                   fin_cs_wr;
    logic                                   fin_write;
    logic [$clog2(G_RSP_QUEUE_DEPTH)-1 : 0] fin_addr_rd;
    logic [$clog2(G_RSP_QUEUE_DEPTH)-1 : 0] fin_addr_wr;
    logic [31:0]                            fin_wdata;
    logic [31:0]                            fin_rdata;

    // DFT Wrapper
    ram_2p_dft_wrapper #(
        .G_DATA_WIDTH   (32),
        .G_ADDR_WIDTH   ($clog2(G_RSP_QUEUE_DEPTH))
    ) rspq_ram_2p_dft_wrapper_inst (
        .scan_mode      (scan_mode),
        // Application port
        .ram_clk_rd     (clk_read),
        .ram_clk_wr     (clk_write),
        .ram_cs_rd      (read),
        .ram_cs_wr      (write),
        .ram_write      (write),
        .ram_addr_rd    (rd_address),
        .ram_addr_wr    (wr_address),
        .ram_wdata      (data_in),
        .ram_rdata      (data_out),
`ifdef TS_MBIST
        // MBIST port
        .mbist_en       (mbist_en),
        .mbist_clk      (mbist_clk),
        .mbist_cs       (mbist_cs),
        .mbist_write    (mbist_write),
        .mbist_addr     (mbist_addr),
        .mbist_wdata    (mbist_wdata),
        .mbist_rdata    (mbist_rdata),
`endif
        // Final port to the memory
        .tst_clk_rd     (fin_clk_rd),
        .tst_clk_wr     (fin_clk_wr),
        .tst_cs_rd      (fin_cs_rd),
        .tst_cs_wr      (fin_cs_wr),
        .tst_write      (fin_write),
        .tst_addr_rd    (fin_addr_rd),
        .tst_addr_wr    (fin_addr_wr),
        .tst_wdata      (fin_wdata),
        .tst_rdata      (fin_rdata)
    );

    ram_dp_reg_rd #(
        .G_DATA_WIDTH   (32),
        .G_DEPTH        (G_RSP_QUEUE_DEPTH),
        .G_ADDR_WIDTH   ($clog2(G_RSP_QUEUE_DEPTH))
    ) rspq_ram_inst (
        .clk_write      (fin_clk_wr),
        .clk_read       (fin_clk_rd),
        .data_in        (fin_wdata),
        .wr_address     (fin_addr_wr),
        .rd_address     (fin_addr_rd),
        .write          (fin_cs_wr),
        .read           (fin_cs_rd),

        .data_out       (fin_rdata)
    );

endmodule