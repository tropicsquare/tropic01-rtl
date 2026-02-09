/**************************************************************************************************
** Ripple counter - With parallel output
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ripple_cnt_out #(
        parameter int G_WIDTH       = 8
    )(
        input  logic                clk,
        input  logic                rst,

        output logic [G_WIDTH-1:0]  y
    );

    logic [G_WIDTH - 1 : 0] cnt_d;
    logic [G_WIDTH - 1 : 0] cnt_q;
    logic [G_WIDTH - 1 : 0] clk_vect;

    assign clk_vect[0] = clk;

    genvar i;
    generate
        for (i = 0; i < G_WIDTH; i++) begin

            always_ff @(posedge clk_vect[i] or posedge rst)
            begin
                if (rst) begin
                    cnt_q[i] <= 1'b0;
                end else begin
                    cnt_q[i] <= cnt_d[i];
                end
            end

            assign cnt_d[i] = ~cnt_q[i];

            if (i > 0) begin
                assign clk_vect[i] = cnt_q[i - 1];
            end
        end
    endgenerate

    assign y = cnt_q;

endmodule