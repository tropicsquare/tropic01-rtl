/**************************************************************************************************
** 2 flip-flop signal synchronizer
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tr_maj_sel (
        input  logic [2 : 0] data_in,
        output logic         data_out
    );

    logic [1 : 0] sync_reg;

    /**********************************************************************************************
    ** Majority out of 3 encoding
    **********************************************************************************************/
    always_comb
    begin
        case (data_in)
            3'b000: data_out = 1'b0;
            3'b001: data_out = 1'b0;
            3'b010: data_out = 1'b0;
            3'b011: data_out = 1'b1;
            3'b100: data_out = 1'b0;
            3'b101: data_out = 1'b1;
            3'b110: data_out = 1'b1;
            3'b111: data_out = 1'b1;

// Default is un-reachable, present only for simulation to model case where data are X (x pessimistic propagation!)
// Standard does not require all options to be covered, so we remove it for synthesis to avoid warnings!
// Note that VHDL version of this cell must cover all options!

// synthesis translate_off
`ifndef TS_CMN_BLOCKS_SYNTHESIS
            default: data_out = 1'bX;
`endif
// synthesis translate_on

        endcase
    end

endmodule