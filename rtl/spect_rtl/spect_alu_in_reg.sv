/**************************************************************************************************
* SPECT DTPH - ALU - Input register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Input register of arithmetic unit (spect_alu). Contains four 256 bit registers:
*   * register A
*       + load input "i_in_reg_in.a"                (i_in_reg_ctrl.a_we)
*       + logical left shift with A(0) = B(255)     (i_in_reg_ctrl.ab_shift_l1)
*   * register B
*       + load input "i_in_reg_in.b"                (i_in_reg_ctrl.b_we)
*       + logical 1 bit left shift                  (i_in_reg_ctrl.ab_shift_l1)
*       + logical 16 bit right shift                (i_in_reg_ctrl.b_shift_r16)
*   * register M
*       + load input "i_in_reg_in.m"                (i_in_reg_ctrl.m_we)
*   * register H
*       + load input "i_in_reg_in.h"                (i_in_reg_ctrl.h_we)
*
* Left shifts of A and B registers are done always together and are driven
* by the same signal "i_in_reg_ctrl.ab_shift_l1", so A and B behaves as one 512 bit shift register.
*
**************************************************************************************************/

module spect_alu_in_reg
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                   clk_sys,
    input  logic                   rst,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Data and Control Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  alu_in_reg_values_ret_t i_in_reg_in,
    input  alu_in_reg_ctrl_ret_t   i_in_reg_ctrl,
    output alu_in_reg_values_ret_t o_in_reg_out,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Precharge Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  alu_in_reg_we_ret_t     i_in_reg_prchg_en,
    input  logic [31:0]            rubbish
);

    alu_in_reg_values_ret_t     r_val;

    logic [255:0]               a_val_d;
    logic                       s_a_reg_en;

    logic [255:0]               b_val_d;
    logic                       s_b_reg_en;

    logic [255:0]               m_val_d;
    logic [255:0]               h_val_d;

    logic [255:0]               rubbish_wide;

    // Logic to expand rubbish to 256 bits
    always_comb begin
        for (int I = 0; I < 8; I++) begin
            rubbish_wide[32*I +: 32] = (rubbish << I) | (rubbish >> (32 - I));
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register A next value and clock enable
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb begin
        s_a_reg_en = i_in_reg_ctrl.we.a | i_in_reg_ctrl.ab_shift_l1;

        if (i_in_reg_prchg_en.a) begin
            a_val_d = rubbish_wide;
        end else if (i_in_reg_ctrl.we.a) begin
            a_val_d = i_in_reg_in.a;
        end else begin
            // Logical left shift with A(0) = B(255)
            a_val_d = {r_val.a[254:0], r_val.b[255]};
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register B next value and clock enable
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb begin
        s_b_reg_en = i_in_reg_ctrl.we.b | i_in_reg_ctrl.ab_shift_l1 | i_in_reg_ctrl.b_shift_r16;

        if (i_in_reg_prchg_en.b) begin
            b_val_d = rubbish_wide;
        end else if (i_in_reg_ctrl.we.b) begin
            b_val_d = i_in_reg_in.b;
        end else if (i_in_reg_ctrl.ab_shift_l1) begin
            // Logical 1 bit left shift
            b_val_d = {r_val.b[254:0], 1'b0};
        end else begin
            // Logical 16 bit right shift
            b_val_d = {16'b0, r_val.b[255:16]};
        end
    end

    // Register M next value (combinational)
    assign m_val_d = i_in_reg_prchg_en.m ? rubbish_wide : i_in_reg_in.m;

    // Register H next value (combinational)
    assign h_val_d = i_in_reg_prchg_en.h ? rubbish_wide : i_in_reg_in.h;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register A
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            r_val.a <= '0;
        end else if (s_a_reg_en) begin
            r_val.a <= a_val_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register B
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            r_val.b <= '0;
        end else if (s_b_reg_en) begin
            r_val.b <= b_val_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register M
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            r_val.m <= '0;
        end else if (i_in_reg_ctrl.we.m) begin
            r_val.m <= m_val_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register H
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            r_val.h <= '0;
        end else if (i_in_reg_ctrl.we.h) begin
            r_val.h <= h_val_d;
        end
    end

    assign o_in_reg_out = r_val;

endmodule