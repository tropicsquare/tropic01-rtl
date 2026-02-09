/**************************************************************************************************
** Single port RAM DFT wrapper - With registered bypass
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ram_sp_dft_wrapper_reg #(
        parameter int G_DATA_WIDTH      = 32,
        parameter int G_ADDR_WIDTH      = 8,
        parameter int G_BYTE_EN_WIDTH   = 1
    )(
        // Control signals
        input  logic                            rst,
        input  logic                            scan_mode,

        // Application port
        input  logic                            ram_clk,
        input  logic                            ram_cs,
        input  logic [G_BYTE_EN_WIDTH - 1 : 0]  ram_write,
        input  logic [G_ADDR_WIDTH - 1 : 0]     ram_addr,
        input  logic [G_DATA_WIDTH - 1 : 0]     ram_wdata,
        output logic [G_DATA_WIDTH - 1 : 0]     ram_rdata,
`ifdef TS_MBIST
        // MBIST port
        input  logic                            mbist_en,
        input  logic                            mbist_clk,
        input  logic                            mbist_cs,
        input  logic                            mbist_write,
        input  logic [G_ADDR_WIDTH - 1 : 0]     mbist_addr,
        input  logic [G_DATA_WIDTH - 1 : 0]     mbist_wdata,
        output logic [G_DATA_WIDTH - 1 : 0]     mbist_rdata,
`endif
        // Final port to the memory
        output logic                            tst_clk,
        output logic                            tst_cs,
        output logic [G_BYTE_EN_WIDTH - 1 : 0]  tst_write,
        output logic [G_ADDR_WIDTH - 1 : 0]     tst_addr,
        output logic [G_DATA_WIDTH - 1 : 0]     tst_wdata,
        input  logic [G_DATA_WIDTH - 1 : 0]     tst_rdata
    );

    // Post MBIST mode stage
    logic                           stage_1_clk;
    logic                           stage_1_cs;
    logic [G_BYTE_EN_WIDTH - 1 : 0] stage_1_write;
    logic [G_ADDR_WIDTH - 1 : 0]    stage_1_addr;
    logic [G_DATA_WIDTH - 1 : 0]    stage_1_wdata;

    // Post Scan mode stage
    logic                           stage_2_clk;
    logic                           stage_2_cs;

    logic [G_DATA_WIDTH - 1 : 0]    bypass_data_d;
    logic [G_DATA_WIDTH - 1 : 0]    bypass_data_q;

`ifdef TS_MBIST
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MBIST mode stage 1
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [G_BYTE_EN_WIDTH - 1 : 0] mbist_write_ext;
    assign mbist_write_ext = {G_BYTE_EN_WIDTH{mbist_write}};

    assign stage_1_cs       = mbist_en ? mbist_cs           : ram_cs;
    assign stage_1_write    = mbist_en ? mbist_write_ext    : ram_write;
    assign stage_1_addr     = mbist_en ? mbist_addr         : ram_addr;
    assign stage_1_wdata    = mbist_en ? mbist_wdata        : ram_wdata;

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_stage_1_inst (
        .a      (ram_clk),
        .b      (mbist_clk),
        .sel    (mbist_en),

        .y      (stage_1_clk)
    );
`else
    assign stage_1_cs       = ram_cs;
    assign stage_1_write    = ram_write;
    assign stage_1_addr     = ram_addr;
    assign stage_1_wdata    = ram_wdata;
    assign stage_1_clk      = ram_clk;
`endif


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SCAN mode stage
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign stage_2_cs = scan_mode ? 1'b0 : stage_1_cs;

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_stage_2_inst (
        .a      (stage_1_clk),
        .b      (1'b0),
        .sel    (scan_mode),

        .y      (stage_2_clk)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // XOR bypass
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Here we XOR different width vectors, it might be LINT warning, but it is OK and expected!
    assign bypass_data_d = stage_1_wdata ^ stage_1_addr ^ stage_1_cs ^ stage_1_write;

    always_ff @(posedge ram_clk or posedge rst)
    begin
        if (rst) begin
            bypass_data_q <= '0;
        end else begin
            bypass_data_q <= bypass_data_d;
        end
    end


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

`ifdef TS_MBIST
    assign mbist_rdata = mbist_en ? tst_rdata : '0;
`endif

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Propagation to outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign tst_wdata    = stage_1_wdata;
    assign tst_addr     = stage_1_addr;
    assign tst_cs       = stage_2_cs;
    assign tst_clk      = stage_2_clk;
    assign tst_write    = stage_1_write;

endmodule