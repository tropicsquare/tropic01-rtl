/**************************************************************************************************
* TSMBIST - Output Signal Register
*
*   Contains:
*   -   Register for mbist_wdata
*   -   Register for mbist_cs
*   -   Register for mbist_write
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_osig_reg import mbist_pkg::*; #(
        parameter   int                             G_WDATA_WIDTH,
        parameter   int                             G_NUM_CHANNELS

    )(
        // Clock and Reset
        input       logic                           clk_sys,
        input       logic                           rst,
        // Enable
        input                                       i_en,
        // Write Data
        input       logic [G_WDATA_WIDTH-1 : 0]     i_mbist_wdata,
        output      logic [G_WDATA_WIDTH-1 : 0]     o_mbist_wdata,
        // Chip Select
        input       logic [G_NUM_CHANNELS-1 : 0]    i_mbist_cs,
        output      logic [G_NUM_CHANNELS-1 : 0]    o_mbist_cs,
        // Write Enable
        input       logic                           i_mbist_write,
        output      logic                           o_mbist_write
    );

    logic [G_WDATA_WIDTH-1 : 0]         r_mbist_wdata;
    logic [G_NUM_CHANNELS-1 : 0]        r_mbist_cs;
    logic                               r_mbist_write;

    always_ff @(posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_mbist_wdata <= '0;
        end else if ( i_en ) begin
            r_mbist_wdata <= i_mbist_wdata;
        end
    end

    always_ff @(posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_mbist_cs <= '0;
        end else if ( i_en ) begin
            r_mbist_cs <= i_mbist_cs;
        end
    end

    always_ff @(posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_mbist_write <= '0;
        end else if ( i_en ) begin
            r_mbist_write <= i_mbist_write;
        end
    end

    assign o_mbist_wdata    = r_mbist_wdata;
    assign o_mbist_cs       = r_mbist_cs;
    assign o_mbist_write    = r_mbist_write;

endmodule