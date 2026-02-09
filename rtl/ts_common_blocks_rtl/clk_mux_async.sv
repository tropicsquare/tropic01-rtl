/**************************************************************************************************
** Clock multiplexor for two asynchronous running clocks
**
** Glitch free mux
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module clk_mux_async #(
        // Has no effect in RTL implementation, only to keep interface the same as for FPGA
        parameter G_FPGA_TYPE = "LOGIC"
    )(
        input  logic clk_a,
        input  logic clk_b,
        input  logic sel,
        input  logic rst_a,
        input  logic rst_b,

        output logic clk_out
    );

    logic clk_a_sel_in;
    logic clk_b_sel_in;

    logic clk_a_sel_out;
    logic clk_b_sel_out;

    logic clk_a_out;
    logic clk_b_out;
    logic clk_b_out_n;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // First gating stage
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign clk_a_sel_in = (!sel & !clk_b_sel_out);
    assign clk_b_sel_in = (sel & !clk_a_sel_out);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Resynchronize selector
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Clock A
    sig_sync #(
        .G_RESET_VALUE  (1'b0)
    ) sig_sync_clk_a_inst (
        .clk            (clk_a),
        .rst            (rst_a),

        .data_in        (clk_a_sel_in),
        .data_out       (clk_a_sel_out)
    );

    // Clock B
    sig_sync #(
        .G_RESET_VALUE  (1'b0)
    ) sig_sync_clk_b_inst (
        .clk            (clk_b),
        .rst            (rst_b),

        .data_in        (clk_b_sel_in),
        .data_out       (clk_b_sel_out)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output gating
    ///////////////////////////////////////////////////////////////////////////////////////////////

    clk_gate_latch_and clk_gate_latch_and_a_inst (
        .clk_in         (clk_a),
        .clk_en         (clk_a_sel_out),

        .clk_out        (clk_a_out)
    );

    clk_gate_latch_and clk_gate_latch_and_b_inst (
        .clk_in         (clk_b),
        .clk_en         (clk_b_sel_out),

        .clk_out        (clk_b_out)
    );

    clk_inv clk_inv_inst (
        .a              (clk_b_out),

        .y              (clk_b_out_n)
    );

    clk_gate_or clk_gate_or_inst (
        .clk_in         (clk_a_out),
        .clk_en         (clk_b_out_n),

        .clk_out        (clk_out)
    );

endmodule