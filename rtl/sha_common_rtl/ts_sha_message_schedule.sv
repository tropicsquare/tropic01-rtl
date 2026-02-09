/**************************************************************************************************
* Message schedule memory
*
* Datapath register only, not reset to save area!
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_sha_message_schedule #(
        parameter P_WIDTH  = 32
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                clk,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                w_ce,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [P_WIDTH-1:0]  w_i_q_muxed,

        output logic [P_WIDTH-1:0]  w_q_1,
        output logic [P_WIDTH-1:0]  w_q_6,
        output logic [P_WIDTH-1:0]  w_q_14,
        output logic [P_WIDTH-1:0]  w_q_15
    );

    logic [P_WIDTH-1:0]  w_d[16];
    logic [P_WIDTH-1:0]  w_q[16];

    assign w_d[0] = w_i_q_muxed;
    assign w_d[1:15] = w_q[0:14];

    assign w_q_1  = w_q[1];
    assign w_q_6  = w_q[6];
    assign w_q_14 = w_q[14];
    assign w_q_15 = w_q[15];

    always_ff @(posedge clk)
    begin
        if (w_ce) begin
            w_q <= w_d;
        end
    end

endmodule