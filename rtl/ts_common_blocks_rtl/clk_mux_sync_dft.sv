/**************************************************************************************************
** Clock multiplexor for two synchronous running clocks - With DFT support
**
** Glitch free mux
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module clk_mux_sync_dft #(
        // Has no effect in RTL implementation, only to keep interface the same as for FPGA
        parameter G_FPGA_TYPE = "LOGIC"
    )(
        input  logic clk_a,
        input  logic clk_b,
        input  logic sel,
        input  logic rst,
        input  logic tst_en,

        output logic clk_out
    );

    logic clk_a_sel_in;
    logic clk_b_sel_in;

    logic clk_a_sel_out;
    logic clk_b_sel_out;

    logic clk_a_out;
    logic clk_b_out;
    logic clk_b_out_n;

    logic clk_b_sel_out_scan;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // First gating stage
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign clk_a_sel_in = (!sel & !clk_b_sel_out);
    assign clk_b_sel_in = (sel & !clk_a_sel_out);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register selectors
    ///////////////////////////////////////////////////////////////////////////////////////////////

    always_ff @(posedge clk_a or posedge rst)
    begin
        if (rst) begin
            clk_a_sel_out <= 1'b0;
        end else begin
            clk_a_sel_out <= clk_a_sel_in;
        end
    end

    always_ff @(posedge clk_b or posedge rst)
    begin
        if (rst) begin
            clk_b_sel_out <= 1'b0;
        end else begin
            clk_b_sel_out <= clk_b_sel_in;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output gating
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // In scan mode force enable on clock and and disable clock B. Thus clk_out is controllable
    // when scan_mode=1.
    assign clk_b_sel_out_scan = (tst_en) ? 1'b0 : clk_b_sel_out;

    clk_gate_latch_and_dft clk_gate_latch_and_dft_a_inst (
        .clk_in         (clk_a),
        .clk_en         (clk_a_sel_out),
        .tst_en         (tst_en),

        .clk_out        (clk_a_out)
    );

    clk_gate_latch_and clk_gate_latch_and_b_inst (
        .clk_in         (clk_b),
        .clk_en         (clk_b_sel_out_scan),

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