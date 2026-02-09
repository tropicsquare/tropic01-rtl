/**************************************************************************************************
* SPECT - DTPH - ALU - DATA SELECTION - selection of output
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* selects output value of ALU from:
*   modular_unit (spect_alu_mod)
*   shifts (spect_alu_shifts)
*   32 bit ALU (spect_alu_bit_32) with (255 downto 32) passed from spect_alu_in_reg.a
*   32 bit ALU (spect_alu_bit_32) with (255 downto 32) cleared
*   hash (spect_hash_unit)
*   do not pass any output (output = 0)
*
* Protocol for operation:
* Unit is purely combinational, output value is available in the same cycle.
*
**************************************************************************************************/

module spect_alu_res_select
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic [255:0]         i_from_basic,
    input   logic [255:0]         i_from_mod,
    input   logic [511:0]         i_from_hash,
    input   logic [255:0]         i_from_tmac,
    input   logic [255:0]         i_from_bit_set,
    input   logic [255:0]         i_from_shift,

    input   alu_op_t              i_select,

    output  logic [511:0]         o_alu_res
);

    alu_output_sel_t sel;

    always_comb begin : sel_decode_proc
        case (i_select)
            alu_basic_op_lsl,
            alu_basic_op_lsr,
            alu_basic_op_rol,
            alu_basic_op_ror,
            alu_basic_op_rol8,
            alu_basic_op_ror8,
            alu_basic_op_rolin,
            alu_basic_op_rorin,
            alu_basic_op_swe : begin
                sel = sel_from_shift;
            end

            alu_basic_op_add,
            alu_basic_op_sub,
            alu_basic_op_and256,
            alu_basic_op_and_immd,
            alu_basic_op_or256,
            alu_basic_op_or_immd,
            alu_basic_op_xor256,
            alu_basic_op_xor_immd,
            alu_basic_op_not256 : begin
                sel = sel_from_basic;
            end

            alu_basic_op_set_bit,
            alu_basic_op_clear_bit : begin
                sel = sel_from_bit_set;
            end

            alu_mod_op_add,
            alu_mod_op_sub,
            alu_reduce_m_op,
            alu_mul_m_op,
            alu_mul_256_op,
            alu_mul_25519_op,
            alu_scbld_op : begin
                sel = sel_from_mod;
            end

            alu_hash_init_op,
            alu_hash_op : begin
                sel = sel_from_hash;
            end

            alu_tmac_it_op,
            alu_tmac_is_op,
            alu_tmac_up_op,
            alu_tmac_rd_op : begin
                sel = sel_from_tmac;
            end

            default : begin
                sel = sel_from_basic;
            end
        endcase
    end

    always_comb begin : select_proc
        case (sel)
            sel_from_mod : begin
                o_alu_res = {256'h0, i_from_mod};
            end
            sel_from_tmac : begin
                o_alu_res = {256'h0, i_from_tmac};
            end
            sel_from_hash : begin
                o_alu_res = i_from_hash;
            end
            sel_from_bit_set : begin
                o_alu_res = {256'h0, i_from_bit_set};
            end
            sel_from_shift : begin
                o_alu_res = {256'h0, i_from_shift};
            end
            default : begin
                o_alu_res = {256'h0, i_from_basic};
            end
        endcase
    end

endmodule