/**************************************************************************************************
** 2 flip-flop reset synchronizer
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module rst_sync #(
        parameter logic G_RESET_POLARITY = 1'b1

// synthesis translate_off
`ifndef TS_CMN_BLOCKS_SYNTHESIS
        ,
        parameter G_MIN_PULSE_WIDTH = 1ns
`endif
// synthesis translate_on

    )(
        input  logic clk,
        input  logic rst_in,

        output logic rst_out
    );

    // Not implemented as vector to simplify constraining!
    logic sync_reg_0;
    logic sync_reg_1;

    /**********************************************************************************************
    ** Synchronizer
    **********************************************************************************************/
    always_ff @(posedge clk or posedge rst_in)
    begin
        if (rst_in == 1'b1) begin
            sync_reg_0 <= G_RESET_POLARITY;
            sync_reg_1 <= G_RESET_POLARITY;
        end else begin
            sync_reg_1 <= !G_RESET_POLARITY;
            sync_reg_0 <= sync_reg_1;
        end
    end

    assign rst_out = sync_reg_0;

endmodule