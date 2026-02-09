/**************************************************************************************************
* TSMBIST - Error Register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_error_reg #(
        parameter                               G_WIDTH
    )(
        input       logic                       clk_sys,
        input       logic                       rst,

        input       logic                       i_en,
        input       logic                       i_prepare,
        input       logic [G_WIDTH-1 : 0]       i_mem_sel_enabled,
        input       logic [G_WIDTH-1 : 0]       i_err_vec,
        output      logic [31 : 0]              o_error
    );

    logic [G_WIDTH-1 : 0] d_error;
    logic [G_WIDTH-1 : 0] r_error;

    always_comb begin
        if (i_prepare) begin
            d_error = r_error & ~i_mem_sel_enabled;
        end else begin
            d_error = r_error | (i_mem_sel_enabled & i_err_vec);
        end
    end

    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_error <= '0;
        end else begin
            if ( i_en ) begin
                r_error <= d_error;
            end
        end
    end

    always_comb begin
        o_error = '0;
        o_error[G_WIDTH-1 : 0] = r_error;
    end

endmodule