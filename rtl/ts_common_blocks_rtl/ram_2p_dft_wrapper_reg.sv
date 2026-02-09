/**************************************************************************************************
** Two-Port RAM DFT wrapper - With registered bypass
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ram_2p_dft_wrapper_reg #(
        parameter int G_DATA_WIDTH  = 32,
        parameter int G_ADDR_WIDTH  = 8
    )(
        // Control signals
        input  logic                        rst,
        input  logic                        scan_mode,

        // Application port
        input  logic                        ram_clk_rd,
        input  logic                        ram_clk_wr,
        input  logic                        ram_cs_rd,
        input  logic                        ram_cs_wr,
        input  logic                        ram_write,
        input  logic [G_ADDR_WIDTH - 1 : 0] ram_addr_rd,
        input  logic [G_ADDR_WIDTH - 1 : 0] ram_addr_wr,
        input  logic [G_DATA_WIDTH - 1 : 0] ram_wdata,
        output logic [G_DATA_WIDTH - 1 : 0] ram_rdata,
`ifdef TS_MBIST
        // MBIST port
        input  logic                        mbist_en,
        input  logic                        mbist_clk,
        input  logic                        mbist_cs,
        input  logic                        mbist_write,
        input  logic [G_ADDR_WIDTH - 1 : 0] mbist_addr,
        input  logic [G_DATA_WIDTH - 1 : 0] mbist_wdata,
        output logic [G_DATA_WIDTH - 1 : 0] mbist_rdata,
`endif
        // Final port to the memory
        output logic                        tst_clk_rd,
        output logic                        tst_clk_wr,
        output logic                        tst_cs_rd,
        output logic                        tst_cs_wr,
        output logic                        tst_write,
        output logic [G_ADDR_WIDTH - 1 : 0] tst_addr_rd,
        output logic [G_ADDR_WIDTH - 1 : 0] tst_addr_wr,
        output logic [G_DATA_WIDTH - 1 : 0] tst_wdata,
        input  logic [G_DATA_WIDTH - 1 : 0] tst_rdata
    );

    // Post MBIST mode stage
    logic                        stage_1_clk_rd;
    logic                        stage_1_clk_wr;
    logic                        stage_1_cs_rd;
    logic                        stage_1_cs_wr;
    logic                        stage_1_write;
    logic [G_ADDR_WIDTH - 1 : 0] stage_1_addr_rd;
    logic [G_ADDR_WIDTH - 1 : 0] stage_1_addr_wr;
    logic [G_DATA_WIDTH - 1 : 0] stage_1_wdata;

    // Post Scan mode stage
    logic                        stage_2_clk_rd;
    logic                        stage_2_clk_wr;
    logic                        stage_2_cs_rd;
    logic                        stage_2_cs_wr;

    logic [G_DATA_WIDTH - 1 : 0] bypass_data_d;
    logic [G_DATA_WIDTH - 1 : 0] bypass_data_q;

`ifdef TS_MBIST
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MBIST mode stage 1
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign stage_1_cs_rd    = mbist_en ? mbist_cs & !mbist_write    : ram_cs_rd;
    assign stage_1_cs_wr    = mbist_en ? mbist_cs & mbist_write     : ram_cs_wr;
    assign stage_1_write    = mbist_en ? mbist_write                : ram_write;
    assign stage_1_addr_rd  = mbist_en ? mbist_addr                 : ram_addr_rd;
    assign stage_1_addr_wr  = mbist_en ? mbist_addr                 : ram_addr_wr;
    assign stage_1_wdata    = mbist_en ? mbist_wdata                : ram_wdata;

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_stage_1_rd_inst (
        .a      (ram_clk_rd),
        .b      (mbist_clk),
        .sel    (mbist_en),

        .y      (stage_1_clk_rd)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_stage_1_wr_inst (
        .a      (ram_clk_wr),
        .b      (mbist_clk),
        .sel    (mbist_en),

        .y      (stage_1_clk_wr)
    );
`else
    assign stage_1_cs_rd    = ram_cs_rd;
    assign stage_1_cs_wr    = ram_cs_wr;
    assign stage_1_write    = ram_write;
    assign stage_1_addr_rd  = ram_addr_rd;
    assign stage_1_addr_wr  = ram_addr_wr;
    assign stage_1_wdata    = ram_wdata;
    assign stage_1_clk_rd   = ram_clk_rd;
    assign stage_1_clk_wr   = ram_clk_wr;
`endif

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SCAN mode stage
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign stage_2_cs_rd     = scan_mode ? 1'b0          : stage_1_cs_rd;
    assign stage_2_cs_wr     = scan_mode ? 1'b0          : stage_1_cs_wr;

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_stage_2_rd_inst (
        .a      (stage_1_clk_rd),
        .b      (1'b0),
        .sel    (scan_mode),

        .y      (stage_2_clk_rd)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_stage_2_wr_inst (
        .a      (stage_1_clk_wr),
        .b      (1'b0),
        .sel    (scan_mode),

        .y      (stage_2_clk_wr)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // XOR bypass
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Here we XOR different width vectors, it might be LINT warning, but it is OK and expected!
    assign bypass_data_d = stage_1_wdata ^
                           stage_1_addr_rd ^
                           stage_1_addr_wr ^
                           stage_1_cs_rd ^
                           stage_1_cs_wr ^
                           stage_1_write;

    always_ff @(posedge ram_clk_rd or posedge rst)
    begin
        if (rst) begin
            bypass_data_q <= '0;
        end else begin
            bypass_data_q <= bypass_data_d;
        end
    end

`ifdef TS_MBIST
    assign mbist_rdata = ( mbist_en ) ? tst_rdata : '0;
`endif

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bypass stage
    ///////////////////////////////////////////////////////////////////////////////////////////////
    gate_mux_2_vect #(
        .G_WIDTH        (G_DATA_WIDTH)
    ) gate_mux_2_vect_inst (
        .a              (tst_rdata),
        .b              (bypass_data_q),
        .sel            (scan_mode),

        .y              (ram_rdata)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Propagation to outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign tst_wdata    = stage_1_wdata;
    assign tst_addr_rd  = stage_1_addr_rd;
    assign tst_addr_wr  = stage_1_addr_wr;
    assign tst_cs_rd    = stage_2_cs_rd;
    assign tst_cs_wr    = stage_2_cs_wr;
    assign tst_clk_rd   = stage_2_clk_rd;
    assign tst_clk_wr   = stage_2_clk_wr;
    assign tst_write    = stage_1_write;

endmodule