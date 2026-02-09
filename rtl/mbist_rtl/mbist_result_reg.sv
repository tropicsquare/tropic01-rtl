/**************************************************************************************************
* TSMBIST - Result Register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_result_reg #(
        parameter                               G_WIDTH
    )(
        input       logic                       clk_sys,
        input       logic                       rst,

        input       logic                       i_en,
        input       logic                       i_prepare,
        input       logic [G_WIDTH-1 : 0]       i_mem_sel_enabled,
        input       logic [G_WIDTH-1 : 0]       i_err_vec,
        output      logic [31 : 0]              o_result
    );

    logic [G_WIDTH-1 : 0] d_result;
    logic [G_WIDTH-1 : 0] r_result;

    always_comb begin
        if (i_prepare) begin
            d_result = r_result & ~i_mem_sel_enabled;
        end else begin
            d_result = r_result | (i_mem_sel_enabled & ~i_err_vec);
        end
    end

    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_result <= '0;
        end else begin
            if ( i_en ) begin
                r_result <= d_result;
            end
        end
    end

    always_comb begin
        o_result = '0;
        o_result[G_WIDTH-1 : 0] = r_result;
    end

endmodule