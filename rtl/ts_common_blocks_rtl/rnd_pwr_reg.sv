/**************************************************************************************************
** Register with noise injection to dynamic power - simple
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module rnd_pwr_reg #(
        parameter logic G_RESET_VALUE = 1'b0
    )(
        input  logic clk,
        input  logic rst,

        input  logic clk_en,
        input  logic rnd_en,
        input  logic data_in,
        output logic data_out
    );

    logic mux_d;
    logic reg_q;

    logic clk_en_merged;
    logic clk_gated;

    /**********************************************************************************************
    ** Input mux
    **********************************************************************************************/
    always_comb
    begin
        case (clk_en) // synopsys infer_mux
            1'b1    : mux_d = data_in;
            default : mux_d = reg_q;
        endcase 
    end

    assign clk_en_merged = clk_en | rnd_en;

    /**********************************************************************************************
    ** Register
    **********************************************************************************************/
    always_ff @(posedge clk_gated or posedge rst)
    begin
        if (rst == 1'b1) begin
            reg_q <= G_RESET_VALUE;
        end else begin
            reg_q <= mux_d;
        end
    end

    /**********************************************************************************************
    ** Clock gate
    **********************************************************************************************/
    clk_gate_latch_and clk_gate_latch_and_inst (
        .clk_in(clk),
        .clk_en(clk_en_merged),
        
        .clk_out(clk_gated)
    );

    assign data_out = reg_q;

endmodule