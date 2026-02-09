/**************************************************************************************************
* Epsilon 0 function for SHA512
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_sha_epsilon_0_512 import ts_sha_pkg::*; (
        input  logic [63:0]     x,

        output logic [63:0]     o
);
    logic [63:0] op_1;
    logic [63:0] op_2;
    logic [63:0] op_3;

    assign op_1 = rotr_64(x, 28);
    assign op_2 = rotr_64(x, 34);
    assign op_3 = rotr_64(x, 39);

    assign o = op_1 ^ op_2 ^ op_3;

endmodule