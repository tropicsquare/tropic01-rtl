/**************************************************************************************************
* SPECT - DTPH - ALU - CALCULATION - 256-bit logic functions
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module spect_alu_bit_set
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic                 clk_sys,
    input   logic                 rst,

    input   logic [255:0]         i_alu_bit_set_a,
    input   logic [7:0]           i_alu_bit_set_b,

    input   alu_op_t              i_alu_bit_set_op,

    output  logic [255:0]         o_alu_bit_set_res
);

    logic [15:0] d_bit_set_l;
    logic [15:0] r_bit_set_l;

    logic [15:0] d_bit_set_h;
    logic [15:0] r_bit_set_h;

    logic [255:0] bit_set_h_wd;
    logic [255:0] bit_set_mask;

    always_comb begin : bit_set_stage1_proc
        d_bit_set_l = '0;
        d_bit_set_l[i_alu_bit_set_b[3:0]] = 1'b1;

        d_bit_set_h = '0;
        d_bit_set_h[i_alu_bit_set_b[7:4]] = 1'b1;
    end

    always_ff @(posedge clk_sys or posedge rst) begin : bits_set_reg_proc
        if (rst) begin
            r_bit_set_l <= '0;
            r_bit_set_h <= '0;
        end else begin
            r_bit_set_l <= d_bit_set_l;
            r_bit_set_h <= d_bit_set_h;
        end
    end

    always_comb begin : bit_set_h_wd_proc
        for (int I = 0; I < 16; I++) begin
            bit_set_h_wd[(I*16) +: 16] = {16{r_bit_set_h[I]}};
        end
    end

    always_comb begin : bit_set_mask_proc
        for (int I = 0; I < 16; I++) begin
            bit_set_mask[(I*16) +: 16] = r_bit_set_l & bit_set_h_wd[(I*16) +: 16];
        end
    end

    // Concurrent assignment for the final output based on the operation
    assign o_alu_bit_set_res = (i_alu_bit_set_op == alu_basic_op_set_bit) ?
                               (i_alu_bit_set_a | bit_set_mask) :     // Set bit
                               (i_alu_bit_set_a & (~bit_set_mask));   // Clear bit

endmodule