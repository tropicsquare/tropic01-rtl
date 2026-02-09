/**************************************************************************************************
* SPECT - DTPH - ALU - CALCULATION - 256 bit shift
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Inputs:
*   * Gets input value on "i_alu_shift_a" port.
*   * Gets operation to perform on "i_shift_op" port.
*
* Outputs:
*   * The result is available on "o_alu_shift_res" port.
*   * Carry bit is available on "o_alu_shift_carry" port.
*
* Operations:
*   * alu_basic_op_lsl  - res = val << 1, carry = val(255)
*   * alu_basic_op_lsr  - res = val >> 1, carry = val(0)
*   * alu_basic_op_rol  - res = val << 1, res(0) = val(255), carry = val(255)
*   * alu_basic_op_ror  - res = val >> 1, res(255) = val(0), carry = val(0)
*   * alu_basic_op_rol8 - res = val << 8, res(7:0) = val(255:248), carry = 0
*   * alu_basic_op_ror8 - res = val >> 8, res(255:248) = val(7:0), carry = 0
*   * alu_basic_op_swe  - res(I*8+7:I*8) = val((31-I)*8+7:(31-I)*8), carry = 0
*     (switch byte endianity, byte(0) = byte(31), byte(1) = byte(30) etc.)
*
* Protocol for operation:
* Unit is purely combinational, result is available in the same cycle.
*
**************************************************************************************************/

module spect_alu_shift
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic [255:0]         i_alu_shift_a,
    input   logic [7:0]           i_alu_shift_b_l,
    input   logic [7:0]           i_alu_shift_b_h,
    input   alu_op_t              i_alu_shift_op,
    output  logic [255:0]         o_alu_shift_res,
    output  logic                 o_alu_shift_carry
);

    // Implements all shifts
    always_comb begin : shift_proc
        // Default assignments to prevent latches, matching the VHDL 'others' case,
        // or a sensible default for combinational logic.
        // The VHDL 'others' is rorin logic, let's use that as default.
        o_alu_shift_carry = 1'b0;
        o_alu_shift_res = {i_alu_shift_b_l, i_alu_shift_a[255:8]};

        case (i_alu_shift_op)
            alu_basic_op_lsl : begin
                o_alu_shift_carry = i_alu_shift_a[255];
                o_alu_shift_res = {i_alu_shift_a[254:0], 1'b0};
            end

            alu_basic_op_lsr : begin
                o_alu_shift_carry = i_alu_shift_a[0];
                o_alu_shift_res = {1'b0, i_alu_shift_a[255:1]};
            end

            alu_basic_op_rol : begin
                o_alu_shift_carry = i_alu_shift_a[255];
                o_alu_shift_res = {i_alu_shift_a[254:0], i_alu_shift_a[255]};
            end

            alu_basic_op_ror : begin
                o_alu_shift_carry = i_alu_shift_a[0];
                o_alu_shift_res = {i_alu_shift_a[0], i_alu_shift_a[255:1]};
            end

            alu_basic_op_rol8 : begin
                o_alu_shift_carry = 1'b0;
                o_alu_shift_res = {i_alu_shift_a[247:0], i_alu_shift_a[255:248]};
            end

            alu_basic_op_ror8 : begin
                o_alu_shift_carry = 1'b0;
                o_alu_shift_res = {i_alu_shift_a[7:0], i_alu_shift_a[255:8]};
            end

            alu_basic_op_rolin : begin
                o_alu_shift_carry = 1'b0;
                o_alu_shift_res = {i_alu_shift_a[247:0], i_alu_shift_b_h};
            end

            alu_basic_op_rorin : begin
                o_alu_shift_carry = 1'b0;
                o_alu_shift_res = {i_alu_shift_b_l, i_alu_shift_a[255:8]};
            end

            alu_basic_op_swe : begin
                o_alu_shift_carry = 1'b0;
                for (int I = 0; I < 32; I++) begin
                    o_alu_shift_res[(I*8) +: 8] = i_alu_shift_a[((31-I)*8) +: 8];
                end
            end

            default : begin
                o_alu_shift_carry = 1'b0;
                o_alu_shift_res = {i_alu_shift_b_l, i_alu_shift_a[255:8]};
            end
        endcase
    end

endmodule