/**************************************************************************************************
** Capture register + resynchronizer
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cap_n_sync (
        input  logic event_in,
        input  logic rst_event,
        input  logic clk,
        output logic event_out
    );

    logic cap_event_q;

    /**********************************************************************************************
    ** Capture register
    **********************************************************************************************/
    always_ff @(posedge event_in or posedge rst_event)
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