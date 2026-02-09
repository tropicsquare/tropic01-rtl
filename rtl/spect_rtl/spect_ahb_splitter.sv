/**************************************************************************************************
* SPECT - AHB Splitter
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  Samples hsel for RegMap and SPECT Memories by haddr. By this sampled hsel, passes output
*  of SPECT Memories or RegMap back to AHB Interface.
*
**************************************************************************************************/

module spect_ahb_splitter
    import spect_pkg::*;
(
    input  logic            clk_sys,
    input  logic            rst,

    input  logic [15:0]     haddr,

    input  logic            hsel,
    output logic            hsel_mems,
    output logic            hsel_rgmp,

    output logic            hready,
    input  logic            hready_mems,
    input  logic            hready_rgmp,

    output logic [31:0]     hrdata,
    input  logic [31:0]     hrdata_mems,
    input  logic [31:0]     hrdata_rgmp
);

    logic all_ready;
    logic cs;

    logic r_hsel_mems;
    logic d_hsel_mems;

    logic r_hsel_rgmp;
    logic d_hsel_rgmp;

    // Chip select logic
    always_comb begin : chip_select_proc
        if (haddr >= C_CONFIG_REG_ADDR && haddr < C_CONFIG_REG_ADDR_MAX) begin
            cs = 1'b0;
        end
        else begin
            cs = 1'b1;
        end
    end

    assign all_ready = hready_mems & hready_rgmp;

    // hsel to mems only if reg map is ready (no transaction there)
    assign d_hsel_mems = hsel & cs & hready_rgmp;
    assign hsel_mems   = d_hsel_mems;

    // hsel to reg map only if mems are ready (no transaction there)
    assign d_hsel_rgmp = hsel & (~cs) & hready_mems;
    assign hsel_rgmp   = d_hsel_rgmp;

    // hsel sampling
    always_ff @(posedge clk_sys or posedge rst) begin : hsel_sample_reg
        if (rst) begin
            r_hsel_mems <= 1'b0;
            r_hsel_rgmp <= 1'b0;
        end
        else if (all_ready) begin
            r_hsel_mems <= d_hsel_mems;
            r_hsel_rgmp <= d_hsel_rgmp;
        end
    end

    // hready selection
    assign hready = r_hsel_mems ? hready_mems :
                    r_hsel_rgmp ? hready_rgmp :
                    1'b1;
    // hrdata selection
    assign hrdata = r_hsel_mems ? hrdata_mems : hrdata_rgmp;

endmodule
