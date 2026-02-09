/**************************************************************************************************
** Register with reset value given by metal option.
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module reg_rst_metal #(
        parameter logic G_RST_VALUE = 1'b1
    )(
        input  logic     rst,
        input  logic     clk,

        input  logic     d,
        input  logic     ce,
        output logic     q
    );

    logic async_rst;
    logic async_set;

    logic mopt_val;

    assign async_set = mopt_val & rst;
    assign async_rst = (!mopt_val) & rst;

    mopt #(
        .G_VALUE    (G_RST_VALUE)
    ) mopt_inst (
        .mopt_val   (mopt_val)
    );

    always_ff @(posedge clk or posedge async_rst or posedge async_set)
    begin
        if (async_rst) begin
            q <= 1'b0;
        end else if (async_set) begin
            q <= 1'b1;
        end else begin
            if (ce) begin
                q <= d;
            end
        end
    end

endmodule
