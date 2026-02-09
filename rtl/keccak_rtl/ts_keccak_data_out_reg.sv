/**************************************************************************************************
* Tropic Square Keccak - Data out register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_data_out_reg #(
        // Width of input/output data [bits]
        parameter int P_DATA_WIDTH          = 32
    )(
        ///////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////
        input  logic                        data_out_reg_ce,

        ///////////////////////////////////////////////////////////////////////////////////////
        // Datapath
        ///////////////////////////////////////////////////////////////////////////////////////
        // Inputs from state A, B and C
        input  logic [P_DATA_WIDTH-1:0]     state_a_linear_tail,
        input  logic [P_DATA_WIDTH-1:0]     state_b_linear_tail,
        input  logic [P_DATA_WIDTH-1:0]     state_c_linear_tail,

        // Data result (merged)
        output logic [P_DATA_WIDTH-1:0]     data_out_a,
        output logic [P_DATA_WIDTH-1:0]     data_out_b,
        output logic [P_DATA_WIDTH-1:0]     data_out_c,

        output logic [P_DATA_WIDTH-1:0]     data_out
    );

    logic [P_DATA_WIDTH-1:0] data_out_d;

    assign data_out_d = state_a_linear_tail ^ state_b_linear_tail ^ state_c_linear_tail;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register input data (same as control signals)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            data_out <= '0;
            data_out_a <= '0;
            data_out_b <= '0;
            data_out_c <= '0;
        end else begin
            if (data_out_reg_ce) begin
                data_out <= data_out_d;
                data_out_a <= state_a_linear_tail;
                data_out_b <= state_b_linear_tail;
                data_out_c <= state_c_linear_tail;
            end
        end
    end

endmodule