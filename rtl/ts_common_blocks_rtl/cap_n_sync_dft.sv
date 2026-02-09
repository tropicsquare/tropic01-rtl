/**************************************************************************************************
** Capture register + resynchronizer - DFT friendly version
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cap_n_sync_dft (
        input  logic event_in,
        input  logic rst_event,
        input  logic clk,
        input  logic tst_en,

        output logic event_out
    );

    logic cap_event_q;
    logic clk_cap;

    /**********************************************************************************************
    ** DFT clock mux - Use destination domain clock in scan mode!
    **********************************************************************************************/
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
    ) clk_mux_inst (
        .a(event_in),
        .b(clk),
        .sel(tst_en),

        .y(clk_cap)
    );

    /**********************************************************************************************
    ** Capture register
    **********************************************************************************************/
    always_ff @(posedge clk_cap or posedge rst_event)
    begin
        if (rst_event == 1'b1) begin
            cap_event_q <= 1'b0;
        end else begin
            cap_event_q <= 1'b1;
        end
    end

    /**********************************************************************************************
    ** Resynchronizer
    **********************************************************************************************/
    sig_sync #(
        .G_RESET_VALUE(1'b0)
    ) sig_sync_inst (
        .clk(clk),
        .rst(rst_event),

        .data_in(cap_event_q),
        .data_out(event_out)
    );

endmodule
