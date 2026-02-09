/**************************************************************************************************
** Generic lenght flip-flop signal synchronizer
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sig_sync_var #(
        parameter int   G_NUM_STAGES    = 3,
        parameter logic G_RESET_VALUE   = 1'b0
    )(
        input  logic clk,
        input  logic rst,

        input  logic data_in,
        output logic data_out
    );

    logic [G_NUM_STAGES - 1 : 0] sync_reg;

    /**********************************************************************************************
    ** Synchronizer
    **********************************************************************************************/
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst == 1'b1) begin
            sync_reg <= 2'b00;
        end else begin
            sync_reg[G_NUM_STAGES - 1] <= data_in;
            sync_reg[G_NUM_STAGES - 2 : 0] <= sync_reg[G_NUM_STAGES - 1 : 1];
        end
    end

    assign data_out = sync_reg[0];

endmodule