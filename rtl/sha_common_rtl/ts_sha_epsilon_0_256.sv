/**************************************************************************************************
* Epsilon 0 function for SHA256
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_sha_epsilon_0_256 import ts_sha_pkg::*; (
        input  logic [31:0]     x,

        output logic [31:0]     o
);
    logic [31:0] op_1;
    logic [31:0] op_2;
    logic [31:0] op_3;

    assign op_1 = rotr_32(x, 2);
    assign op_2 = rotr_32(x, 13);
    assign op_3 = rotr_32(x, 22);

    assign o = op_1 ^ op_2 ^ op_3;

endmodule