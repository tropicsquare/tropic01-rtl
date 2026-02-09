/**************************************************************************************************
** Generic number of flip-flops reset synchronizer
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module rst_sync_var #(
        parameter int   G_NUM_STAGES        = 3,
        parameter logic G_RESET_POLARITY    = 1'b1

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

    logic [G_NUM_STAGES - 1 : 0] sync_reg;

    /**********************************************************************************************
    ** Synchronizer
    **********************************************************************************************/
    always_ff @(posedge clk or posedge rst_in)
    begin
        if (rst_in == 1'b1) begin
            sync_reg <= '{G_NUM_STAGES{G_RESET_POLARITY}};
        end else begin
            sync_reg[G_NUM_STAGES - 1] <= !G_RESET_POLARITY;
            sync_reg[G_NUM_STAGES - 2 : 0] <= sync_reg[G_NUM_STAGES - 1 : 1];
        end
    end

    assign rst_out = sync_reg[0];

endmodule