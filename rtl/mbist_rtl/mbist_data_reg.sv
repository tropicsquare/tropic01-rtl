/**************************************************************************************************
* TSMBIST - Data Register
*
*   -   Basic register for Read Data. If the data-width is not multiple of 32 bits, the output is
*       wident to the nearest multiple of 32 with 0.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

`include "mbist_macros.svh"

module mbist_data_reg #(
        parameter int                                           G_WIDTH
    )(
        input       logic                                       clk_sys,
        input       logic                                       rst,

        input       logic                                       i_en,
        input       logic                                       i_shr8,
        input       logic [G_WIDTH-1 : 0]                       i_data,
        output      logic [`high_multiple32(G_WIDTH)-1 : 0]     o_data
    );

    logic [G_WIDTH-1 : 0]   d_data;
    logic [G_WIDTH-1 : 0]   r_data;

    assign d_data = i_shr8 ? (r_data >> 8) : i_data;

    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_data <= '0;
        end else begin
            if ( i_en ) begin
                r_data <= d_data;
            end
        end
    end

    always_comb begin
        o_data = '0;
        o_data[G_WIDTH-1 : 0] = r_data;
    end

endmodule