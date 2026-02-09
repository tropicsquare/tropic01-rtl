/**************************************************************************************************
* SHA "Parity" function (ch) - Non-masked
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_sha_ch #(
        parameter P_WIDTH  = 64
    )(
        input  logic [P_WIDTH - 1 : 0]       x,
        input  logic [P_WIDTH - 1 : 0]       y,
        input  logic [P_WIDTH - 1 : 0]       z,

        output logic [P_WIDTH - 1 : 0]       o
    );

    logic [P_WIDTH-1:0] op_1;
    logic [P_WIDTH-1:0] op_2;

    assign op_1 = (x & y);
    assign op_2 = ((~x) & z);

    assign o = op_1 ^ op_2;

endmodule