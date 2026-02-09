/**************************************************************************************************
** 2 flip-flop signal synchronizer
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sig_sync #(
        parameter logic G_RESET_VALUE = 1'b0
    )(
        input  logic clk,
        input  logic rst,

        input  logic data_in,
        output logic data_out
    );

    // Not implemented as vector to simplify constraining!
    logic sync_reg_1;
    logic sync_reg_0;

    /**********************************************************************************************
    ** Synchronizer
    **********************************************************************************************/
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst == 1'b1) begin
            sync_reg_1 <= G_RESET_VALUE;
            sync_reg_0 <= G_RESET_VALUE;
        end else begin
            sync_reg_1 <= data_in;
            sync_reg_0 <= sync_reg_1;
        end
    end

    assign data_out = sync_reg_0;

endmodule