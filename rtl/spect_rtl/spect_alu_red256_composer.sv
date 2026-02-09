/**************************************************************************************************
* SPECT - DTPH - ALU - DATA SELECTION - composer of (t, s1-4, d1-4) for P-256 fast reduction
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Composes 256 bit value "o_val" out of eight 16 bit words from 512 bit value "i_val".
*
* Composed values:
*   t1 = ( val( 7), val( 6), val( 5), val( 4), val( 3), val( 2), val( 1), val( 0) )
*   s1 = ( val(15), val(14), val(13), val(12), val(11),       0,       0,       0 )
*   s2 = (       0, val(15), val(14), val(13), val(12),       0,       0,       0 ) << 1
*   s3 = ( val(15), val(14),       0,       0,       0, val(10), val( 9), val( 8) )
*   s4 = ( val( 8), val(13), val(15), val(14), val(13), val(11), val(10), val( 9) )
*   d1 = ( val(10), val( 8),       0,       0,       0, val(13), val(12), val(11) )
*   d2 = ( val(11), val( 9),       0,       0, val(15), val(14), val(13), val(12) )
*   d3 = ( val(10),       0, val(10), val( 9), val( 8), val(15), val(14), val(13) )
*   d4 = ( val(13),       0, val(11), val(10), val( 9),       0, val(15), val(14) )
*
* low  = val(255:0)
* high = val(511:256)
*
* Protocol for operation:
* Unit is purely combinational, output value is available in the same cycle.
*
**************************************************************************************************/

module spect_alu_red256_composer
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic [511:0]               i_val,
    input   alu_red256_compose_sel_t    i_select,
    output  logic [255:0]               o_val
);

    logic [15:0][31:0]  input_mold;
    logic [255:0]       to_o_val;

    // Divide the 512 bit input value to 16x32.
    always_comb begin : input_molder
        for (int I = 0; I < 16; I++) begin
            input_mold[I] = i_val[(I*32) +: 32];
        end
    end

    always_comb begin : composer_proc
        // Initialize output_mold to all zeros to avoid latches for unassigned cases
        to_o_val = 256'h0;
        case (i_select)
            sel_t1, sel_low : begin
                to_o_val = {
                    input_mold[7],
                    input_mold[6],
                    input_mold[5],
                    input_mold[4],
                    input_mold[3],
                    input_mold[2],
                    input_mold[1],
                    input_mold[0]
                };
            end

            sel_s1 : begin
                to_o_val = {
                    input_mold[15],
                    input_mold[14],
                    input_mold[13],
                    input_mold[12],
                    input_mold[11],
                    32'h0,
                    32'h0,
                    32'h0
                };
            end

            sel_s2 : begin
                to_o_val = {
                    32'h0,
                    input_mold[15],
                    input_mold[14],
                    input_mold[13],
                    input_mold[12],
                    32'h0,
                    32'h0,
                    32'h0
                };
            end

            sel_s3 : begin
                to_o_val = {
                    input_mold[15],
                    input_mold[14],
                    32'h0,
                    32'h0,
                    32'h0,
                    input_mold[10],
                    input_mold[9],
                    input_mold[8]
                };
            end

            sel_s4 : begin
                to_o_val = {
                    input_mold[8],
                    input_mold[13],
                    input_mold[15],
                    input_mold[14],
                    input_mold[13],
                    input_mold[11],
                    input_mold[10],
                    input_mold[9]
                };
            end

            sel_d1 : begin
                to_o_val = {
                    input_mold[10],
                    input_mold[8],
                    32'h0,
                    32'h0,
                    32'h0,
                    input_mold[13],
                    input_mold[12],
                    input_mold[11]
                };
            end

            sel_d2 : begin
                to_o_val = {
                    input_mold[11],
                    input_mold[9],
                    32'h0,
                    32'h0,
                    input_mold[15],
                    input_mold[14],
                    input_mold[13],
                    input_mold[12]
                };
            end

            sel_d3 : begin
                to_o_val = {
                    input_mold[12],
                    32'h0,
                    input_mold[10],
                    input_mold[9],
                    input_mold[8],
                    input_mold[15],
                    input_mold[14],
                    input_mold[13]
                };
            end

            sel_d4 : begin
                to_o_val = {
                    input_mold[13],
                    32'h0,
                    input_mold[11],
                    input_mold[10],
                    input_mold[9],
                    32'h0,
                    input_mold[15],
                    input_mold[14]
                };
            end

            default : begin // sel_high, or any other unhandled case, default to sel_high's behavior
                to_o_val = {
                    input_mold[15],
                    input_mold[14],
                    input_mold[13],
                    input_mold[12],
                    input_mold[11],
                    input_mold[10],
                    input_mold[9],
                    input_mold[8]
                };
            end
        endcase
    end

    // Pass the composed value to output.
    // If value S2 is composed, shift it left.
    assign o_val = (i_select == sel_s2) ? (to_o_val << 1) : to_o_val;

endmodule