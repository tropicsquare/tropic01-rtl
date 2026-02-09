/**************************************************************************************************
** Clock divider
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module clk_divider #(
        parameter int G_PRESCALER = 4
    )(
        input  logic rst,
        input  logic clk_in,

        output logic clk_out
    );

    logic [$clog2(G_PRESCALER) - 1 : 0] cnt_d;
    logic [$clog2(G_PRESCALER) - 1 : 0] cnt_q;

    logic clk_en;

    /**********************************************************************************************
    ** Counter
    **********************************************************************************************/
    always_comb
    begin
        cnt_d = (cnt_q + 1) % G_PRESCALER;
    end

    always_ff @(posedge clk_in or posedge rst)
    begin
        if (rst == 1'b1) begin
            cnt_q <= 0;
        end else begin
            cnt_q <= cnt_d;
        end
    end

    /**********************************************************************************************
    ** Clock enable when counter is 0
    **********************************************************************************************/
    always_comb
    begin
        if (cnt_q == 0) begin
            clk_en = 1'b1;
        end else begin
            clk_en = 1'b0;
        end
    end

    /**********************************************************************************************
    ** Clock gate
    **********************************************************************************************/
    clk_gate_latch_and clk_gate_latch_and_inst (
        .clk_in(clk_in),
        .clk_en(clk_en),

        .clk_out(clk_out)
    );

endmodule