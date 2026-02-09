/**************************************************************************************************
* Tropic Square Keccak - Data multiplexor
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_data_mux #(
        // Width of input/output data [bits]
        parameter int P_DATA_WIDTH          = 32
    )(
        ///////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////
        // Datapath
        ///////////////////////////////////////////////////////////////////////////////////////
        // Inputs from state A and state B
        input  logic [P_DATA_WIDTH-1:0]     r_tail_state_a,
        input  logic [P_DATA_WIDTH-1:0]     r_tail_state_b,

        // Input from out of the core
        input  logic [P_DATA_WIDTH-1:0]     data_in,

        // Data input for A and B states -> Feed only from input
        output logic [P_DATA_WIDTH-1:0]     data_in_a_b,

        // Data input for state C -> XOR A/B R state tail during compoute share C
        output logic [P_DATA_WIDTH-1:0]     data_in_c
    );

    logic [P_DATA_WIDTH-1:0]     data_in_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register input data (same as control signals)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            data_in_q <= '0;
        end else begin
            data_in_q <= data_in;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Selector for output data
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign data_in_a_b = data_in_q;

    // Input to state C given by XOR between bottom of states A and B -> During compute share C.
    assign data_in_c = r_tail_state_a ^ r_tail_state_b;

endmodule