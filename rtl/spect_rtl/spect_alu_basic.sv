/**************************************************************************************************
* SPECT - DTPH - ALU - CALCULATION - 256-bit logic functions
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Inputs:
*   * Gets input values on "i_bit_32_a" and "i_bit_32_b" ports.
*   * Gets operation to perform on "i_bit_32_op" port.
*
* Outputs:
*   * The res_1ult is available on "o_alu_basic_res_1" port.
*
* Operations:
*   alu32_op_add    - res_1 = a + b
*   alu32_op_sub    - res_1 = a - b
*   alu32_op_and32  - res_1 = a & b
*   alu32_op_and12  - res_1(11:0) = a(11:0) & b(11:0), res_1(31:12) = a(31:12)
*   alu32_op_or32   - res_1(11:0) = a(11:0) | b(11:0), res_1(31:12) = a(31:12)
*   alu32_op_or12   - res_1(11:0) = a(11:0) | b(11:0), res_1(31:12) = a(31:12)
*   alu32_op_xor32  - res_1 = a ^ b
*   alu32_op_xor12  - res_1(11:0) = a(11:0) ^ b(11:0), res_1(31:12) = a(31:12)
*   alu32_op_not    - res_1 = not a
*
* Protocol for operation:
* Unit is purely combinational, res_1ult is available in the same cycle.
*
**************************************************************************************************/

module spect_alu_basic
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic [255:0]         i_alu_basic_a,
    input   logic [255:0]         i_alu_basic_b,

    input   alu_op_t              i_alu_basic_op,

    output  logic [255:0]         o_alu_basic_res,
    output  logic                 o_alu_basic_zero
);

    logic [255:0] res_1;
    logic [255:0] res_2;

    /**************************************************************************************************
    * Implements all basic operations -- 32 bit arithmetic, 256 bit logic
    **************************************************************************************************/
    always_comb begin : alu_basic_proc
        case (i_alu_basic_op)
            // 32 bit arithmetic
            alu_basic_op_add : begin
                res_1 = {224'b0, i_alu_basic_a[31:0] + i_alu_basic_b[31:0]};
            end

            alu_basic_op_sub : begin
                res_1 = {224'b0, i_alu_basic_a[31:0] - i_alu_basic_b[31:0]};
            end

            // 256 bit logic
            alu_basic_op_and256, alu_basic_op_and_immd : begin
                res_1 = i_alu_basic_a & i_alu_basic_b;
            end

            alu_basic_op_or256, alu_basic_op_or_immd : begin
                res_1 = i_alu_basic_a | i_alu_basic_b;
            end

            alu_basic_op_xor256, alu_basic_op_xor_immd : begin
                res_1 = i_alu_basic_a ^ i_alu_basic_b;
            end

            alu_basic_op_not256 : begin
                res_1 = ~i_alu_basic_a;
            end

            default : begin
                res_1 = ~i_alu_basic_a;
            end
        endcase
    end

    always_comb begin : alu_basic_res_1_proc
        case (i_alu_basic_op)
            alu_basic_op_and_immd,
            alu_basic_op_or_immd,
            alu_basic_op_xor_immd : begin
                res_2 = {i_alu_basic_a[255:12], res_1[11:0]};
            end

            default : begin
                res_2 = res_1;
            end
        endcase
    end

    assign o_alu_basic_zero = (res_2 == 256'b0) ? 1'b1 : 1'b0;
    assign o_alu_basic_res = res_2;

endmodule