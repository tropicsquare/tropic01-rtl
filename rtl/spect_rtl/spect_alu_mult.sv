/**************************************************************************************************
* SPECT - DTPH - ALU - CALCULATION - Multiplication
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  Inputs:
*      * "i_mult_a" is 256 bit operand A
*      * "i_mult_b" is current 16 bit word of operand B
*      * gets operation to perform on "i_mult_op" port
*
*  Outputs:
*      * The result is available on "o_mult_res" port and it is content of "r_c" register when operation is done.
*      * The unit controlls the "spect_alu_in_reg" during calculation via "o_mult_in_reg_ctrl", so it can modify the
*        input values during calculation.
*        (e. g. 16 bit right-shift of B when multiplying or store some intermediate value)
*
*  Operations:
*      * alu_multiplier_op_256x256 - C = A * B (result is 512 bit)
*      * alu_multiplier_op_25519   - C = A * B (mod p25519)
*
*  Algorithms:
*      * non-modular 256x256 bit multiplication:
*          Overall idea:
*          1. A is decomposed to 16 16 bit words as A(31:0) = A_0, A(63:32) = A_1 etc.
*             The same with B.
*          2. C = 0, P = 0
*          3. For I in 0 to 15 :
*              3.1. P(127:0)   = (A_6  * B_I) & (A_4  * B_I) & (A_2  * B_I) & (A_0 * B_I)
*              3.2. P(255:128) = (A_14 * B_I) & (A_12 * B_I) & (A_10 * B_I) & (A_8 * B_I)
*              3.3. C(511:256) += P
*              3.4. C >> 16
*              3.5. P(127:0)   = (A_7  * B_I) & (A_5  * B_I) & (A_3  * B_I) & (A_1 * B_I)
*              3.6. P(255:128) = (A_15 * B_I) & (A_13 * B_I) & (A_11 * B_I) & (A_9 * B_I)
*              3.7. C(511:256) += P
*          4. return C
*
*      * multiplication in GF(p25519) (p25519 = 2^255 - 19):
*          1. C = A * B (same algorithm as for non-modular multiplication)
*          2. H = C >> 255, L = C (mod 2^255)
*          3. H = H * 19
*          4. H = (H (mod 2^255)) + (H >> 255) * 19
*          5. C = H + L
*          6. return C
*
*  Protocol for operation:
*      1. External system prepares values to "spect_alu_in_reg".
*      2. External system sets "i_mult_op" depending of what operation will be performed and
*         sets "i_mult_start" = '1'. "i_mult_op" are assumed to be stable during the calculation.
*      3. The unit performs the operation.
*      4. When operation is done, unit sest "o_mult_done" = '1' and moves to "st_alu_mult_idle" state.
*         In the same cycle "o_mult_res" contains the result.
*
*      Notes:
*          The unit assumes that it can fully control "spect_alu_in_reg" and it is not touched
*          by external system or other unit during calculation. It is responsibility of external
*          system to ensure this condition is fulfilled.
*
*          After step 5 in multiplication in GF(p25519) algorithm, result C can still be
*          in <p, 2p - 1>! External system have to be aware of this and perform one more trial
*          subtraction of p25519 by another unit (in SPECT, spect_alu_mod is used). By this approach
*          no additional resources are needed and can be shared within the system.
*
**************************************************************************************************/

module spect_alu_mult
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic                 clk_sys,
    input   logic                 rst,

    input   logic [255:0]         i_mult_a,
    input   logic [15:0]          i_mult_b,

    input   alu_mult_op_t         i_mult_op,

    output  logic [511:0]         o_mult_res,

    output  logic                 o_mult_in_reg_ctrl_b_sft,
    output  logic                 o_mult_in_reg_ctrl_a_we,

    input   logic                 i_mult_start,
    output  logic                 o_mult_done,

    input   logic                 scan_mode
);

    // fragmentation of A to 16 16 bit words
    logic [15:0][15:0]      a_mold;

    // MULTIPLIERS I/O DATA SIGNALS
    logic [3:0][15:0]       to_mult_a;
    logic [15:0]            to_mult_b;
    logic [3:0][31:0]       from_mult;

    // REGISTER P SIGNALS
    logic [255:0]           r_p;
    logic                   r_p_rst;
    logic                   s_p_rst;

    typedef enum [1:0] {
        p_ce_not,
        p_ce_low,
        p_ce_high,
        p_ce_word
    } s_p_ce_t;

    s_p_ce_t s_p_ce;

    // REGISTER C SIGNALS
    logic [527:0]           r_c; // 512 + 16 = 528 bits
    logic                   r_c_rst;
    logic                   s_c_rst;

    typedef enum logic [2:0] {
        c_ce_not,
        c_ce_256_0,
        c_ce_512_256,
        c_ce_527_272,
        c_ce_shift_r16
    } s_c_ce_t;

    s_c_ce_t s_c_ce;

    // ADDER I/O DATA SIGNALS
    logic [255:0]           to_adder_a;
    logic [255:0]           to_adder_b;
    logic [256:0]           from_adder;

    // SELECT SIGNALS
    typedef enum logic {
        sel_b,
        sel_19
    } to_mult_b_sel_t;

    to_mult_b_sel_t s_to_mult_b_sel;

    typedef enum logic [2:0] {
        sel_a00,
        sel_a01,
        sel_a10,
        sel_a11,
        sel_word
    } to_mult_a_sel_t;

    to_mult_a_sel_t s_to_mult_a_sel;

    typedef enum logic {
        sel_p,
        sel_c_low
    } to_adder_a_sel_t;

    to_adder_a_sel_t s_to_adder_a_sel;

    typedef enum logic [1:0] {
        sel_0,
        sel_c_511_256,
        sel_c_511_272,
        sel_c_510_256
    } to_adder_b_sel_t;

    to_adder_b_sel_t s_to_adder_b_sel;

    // CONTROLLER STATE SIGNALS
    typedef enum logic [4:0] {
        st_alu_mult_idle,
        st_alu_mult_clear_c,
        st_alu_mult_mult_00_add_1,
        st_alu_mult_mult_01,
        st_alu_mult_mult_10_add_0,
        st_alu_mult_mult_11,
        st_alu_mult_mult_final_add,
        st_alu_mult_mult_25519_set_a,
        st_alu_mult_mult_25519_ph19_00,
        st_alu_mult_mult_25519_ph19_01,
        st_alu_mult_mult_25519_ph19_10_add_0,
        st_alu_mult_mult_25519_ph19_11,
        st_alu_mult_mult_25519_ph19_final_add,
        st_alu_mult_mult_25519_ph19h19,
        st_alu_mult_mult_25519_ph19h_add,
        st_alu_mult_mult_25519_ph19h19_add_pl,
        st_alu_mult_done
    } state_t;

    state_t curr_state;
    state_t next_state;

    // MAIN COUNTER SIGNALS
    logic [3:0] r_mult_cnt;
    logic       r_mult_cnt_rst;
    logic       s_mult_cnt_rst;
    logic       s_mult_cnt_en;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // DATAPATH
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Molder of A input to 16 16 bit words
    always_comb begin : a_molder_proc
        for (int I = 0; I < 16; I++) begin
            a_mold[I] = i_mult_a[(I*16) +: 16];
        end
    end

    // selection of multipliers input A
    always_comb begin : to_mult_a_sel_proc
        case (s_to_mult_a_sel)
            sel_a00 : begin
                to_mult_a = {a_mold[6],  a_mold[4],  a_mold[2],  a_mold[0]      };
            end
            sel_a01 : begin
                to_mult_a = {a_mold[14], a_mold[12], a_mold[10], a_mold[8]      };
            end
            sel_a10 : begin
                to_mult_a = {a_mold[7],  a_mold[5],  a_mold[3],  a_mold[1]      };
            end
            sel_a11 : begin
                to_mult_a = {a_mold[15], a_mold[13], a_mold[11], a_mold[9]      };
            end
            sel_word : begin
                to_mult_a = {16'h0,      16'h0,      16'h0,      r_c[526:511]   };
            end
            default : begin
                to_mult_a = {a_mold[6],  a_mold[4],  a_mold[2],  a_mold[0]      };
            end
        endcase
    end

    // selection of multipliers input B
    always_comb begin : to_mult_b_sel_proc
        if (s_to_mult_b_sel == sel_b) begin
            to_mult_b = i_mult_b;
        end else begin
            to_mult_b = 16'd19;
        end
    end

    // Array of 4 16x16 multipliers
    genvar I;
    for (I = 0; I < 4; I++) begin : mult_arr_gen
        assign from_mult[I] = to_mult_a[I] * to_mult_b;
    end

    // 256 bit register P for intermediate result of multipliers
    always_ff @(posedge clk_sys or posedge r_p_rst) begin : p_reg_proc
        if (r_p_rst) begin
            r_p <= '0;
        end else begin
            case (s_p_ce)
                p_ce_low : begin
                    r_p[127:0] <= {from_mult[3], from_mult[2], from_mult[1], from_mult[0]};
                end
                p_ce_high : begin
                    r_p[255:128] <= {from_mult[3], from_mult[2], from_mult[1], from_mult[0]};
                end
                p_ce_word : begin
                    r_p[255:32] <= '0;
                    r_p[31:0] <= from_mult[0];
                end
            endcase
        end
    end

    rst_reg p_rst_reg_inst (
        .clk    (clk_sys),
        .rst    (rst),
        .tst_en (scan_mode),
        .d      (s_p_rst),
        .q      (r_p_rst)
    );

    // selection of adder input A
    always_comb begin : to_adder_a_sel_proc
        if (s_to_adder_a_sel == sel_p) begin
            to_adder_a = r_p;
        end else begin
            to_adder_a = {1'b0, r_c[254:0]};
        end
    end

    // selection of adder input B
    always_comb begin : to_adder_b_sel_proc
        case (s_to_adder_b_sel)
            sel_0 : begin
                to_adder_b = '0;
            end
            sel_c_511_256 : begin
                to_adder_b = r_c[511:256];
            end
            sel_c_511_272 : begin
                to_adder_b = {16'b0, r_c[511:272]};
            end
            sel_c_510_256 : begin
                to_adder_b = {1'b0, r_c[510:256]};
            end
        endcase
    end

    // 256 bit adder
    assign from_adder = {1'b0, to_adder_a} + {1'b0, to_adder_b};

    // 528 bit register C
    always_ff @(posedge clk_sys or posedge r_c_rst) begin : c_reg_proc
        if (r_c_rst) begin
            r_c <= '0;
        end else begin
            case (s_c_ce)
                c_ce_256_0 : begin
                    r_c[256:0] <= from_adder;
                end
                c_ce_512_256 : begin
                    r_c[512:256] <= from_adder;
                end
                c_ce_527_272 : begin
                    r_c[527:272] <= from_adder[255:0];
                end
                c_ce_shift_r16 : begin
                    r_c <= {16'b0, r_c[527:16]};
                end
            endcase
        end
    end

    rst_reg c_rst_reg_inst (
        .clk    (clk_sys),
        .rst    (rst),
        .tst_en (scan_mode),
        .d      (s_c_rst),
        .q      (r_c_rst)
    );

    // output assign
    assign o_mult_res = r_c[511:0];

    ///////////////////////////////////////////////////////////////////////////////////////////
    // CONTROLLER
    ///////////////////////////////////////////////////////////////////////////////////////////

    // mult counter
    always_ff @(posedge clk_sys or posedge r_mult_cnt_rst) begin : mult_counter_proc
        if (r_mult_cnt_rst) begin
            r_mult_cnt <= '0;
        end
        else if (s_mult_cnt_en) begin
            r_mult_cnt <= r_mult_cnt + 1;
        end
    end

    rst_reg mult_cnt_rst_reg_inst (
        .clk    (clk_sys),
        .rst    (rst),
        .tst_en (scan_mode),
        .d      (s_mult_cnt_rst),
        .q      (r_mult_cnt_rst)
    );

    // State Register
    always_ff @(posedge clk_sys or posedge rst) begin : state_reg_proc
        if (rst) begin
            curr_state <= st_alu_mult_idle;
        end else begin
            curr_state <= next_state;
        end
    end

    // Next State Logic
    always_comb begin : fsm_transition_proc
        next_state = curr_state; // Default to staying in the current state

        case (curr_state)
            // IDLE
            st_alu_mult_idle : begin
                if (i_mult_start) begin
                    next_state = st_alu_mult_clear_c;
                end
            end

            st_alu_mult_clear_c : begin
                next_state = st_alu_mult_mult_00_add_1;
            end

            // BASIC 256x256 MULTIPLICATION
            st_alu_mult_mult_00_add_1 : begin
                next_state = st_alu_mult_mult_01;
            end

            st_alu_mult_mult_01 : begin
                next_state = st_alu_mult_mult_10_add_0;
            end

            st_alu_mult_mult_10_add_0 : begin
                next_state = st_alu_mult_mult_11;
            end

            st_alu_mult_mult_11 : begin
                if (r_mult_cnt == 4'b0) begin
                    next_state = st_alu_mult_mult_final_add;
                end
                else begin
                    next_state = st_alu_mult_mult_00_add_1;
                end
            end

            st_alu_mult_mult_final_add : begin
                if (i_mult_op == alu_multiplier_op_25519) begin
                    next_state = st_alu_mult_mult_25519_set_a;
                end else
                begin
                    next_state = st_alu_mult_done;
                end
            end

            // MODULAR REDUCTION BY 2^255 - 19
            st_alu_mult_mult_25519_set_a : begin
                next_state = st_alu_mult_mult_25519_ph19_00;
            end

            st_alu_mult_mult_25519_ph19_00 : begin
                next_state = st_alu_mult_mult_25519_ph19_01;
            end

            st_alu_mult_mult_25519_ph19_01 : begin
                next_state = st_alu_mult_mult_25519_ph19_10_add_0;
            end

            st_alu_mult_mult_25519_ph19_10_add_0 : begin
                next_state = st_alu_mult_mult_25519_ph19_11;
            end

            st_alu_mult_mult_25519_ph19_11 : begin
                next_state = st_alu_mult_mult_25519_ph19_final_add;
            end

            st_alu_mult_mult_25519_ph19_final_add : begin
                next_state = st_alu_mult_mult_25519_ph19h19;
            end

            st_alu_mult_mult_25519_ph19h19 : begin
                next_state = st_alu_mult_mult_25519_ph19h_add;
            end

            st_alu_mult_mult_25519_ph19h_add : begin
                next_state = st_alu_mult_mult_25519_ph19h19_add_pl;
            end

            st_alu_mult_mult_25519_ph19h19_add_pl : begin
                next_state = st_alu_mult_done;
            end

            default : begin
                next_state = st_alu_mult_idle;
            end
        endcase
    end

    // Output Logic
    always_comb begin : fsm_output_proc
        s_p_ce                      = p_ce_not;
        s_p_rst                     = 1'b0;
        s_c_ce                      = c_ce_not;
        s_c_rst                     = 1'b0;
        s_mult_cnt_en               = 1'b0;
        s_mult_cnt_rst              = 1'b0;

        s_to_mult_a_sel             = sel_a00;
        s_to_mult_b_sel             = sel_b;
        s_to_adder_a_sel            = sel_p;
        s_to_adder_b_sel            = sel_0;

        o_mult_done                 = 1'b0;

        o_mult_in_reg_ctrl_b_sft    = 1'b0;
        o_mult_in_reg_ctrl_a_we     = 1'b0;

        case (curr_state)
            // IDLE
            st_alu_mult_idle : begin
                // We enable registers in idle to be able to generate noise.
                // When no noise needs to be generated, external shall gate clk for this module
                if (i_mult_op == alu_multiplier_op_noise) begin
                    s_p_ce                  = p_ce_low;
                    s_c_ce                  = c_ce_512_256;
                    s_to_adder_a_sel        = sel_p;
                    s_to_adder_b_sel        = sel_c_511_256;
                end
            end

            st_alu_mult_clear_c : begin
                s_c_rst                     = 1'b1;
            end

            // BASIC 256x256 MULTIPLICATION
            st_alu_mult_mult_00_add_1 : begin
                // r_p[127:0] = {a[6] * b, a[4] * b, a[2] * b, a[0] * b}
                s_to_mult_a_sel             = sel_a00;
                s_to_mult_b_sel             = sel_b;
                s_p_ce                      = p_ce_low;
                // r_ce[512:256] = r_p + r_c[511:256]
                s_to_adder_a_sel            = sel_p;
                s_to_adder_b_sel            = sel_c_511_256;
                s_c_ce                      = c_ce_512_256;
            end

            st_alu_mult_mult_01 : begin
                // r_p[256:128] = {a[14] * b, a[12] * b, a[10] * b, a[8] * b}
                s_to_mult_a_sel             = sel_a01;
                s_to_mult_b_sel             = sel_b;
                s_p_ce                      = p_ce_high;

                s_mult_cnt_en               = 1'b1;
            end

            st_alu_mult_mult_10_add_0 : begin
                // r_p[127:0] = {a[7] * b, a[5] * b, a[3] * b, a[1] * b}
                s_to_mult_a_sel             = sel_a10;
                s_to_mult_b_sel             = sel_b;
                s_p_ce                      = p_ce_low;
                // r_ce[512:256] = r_p + r_c[511:256]
                s_to_adder_a_sel            = sel_p;
                s_to_adder_b_sel            = sel_c_511_256;
                s_c_ce                      = c_ce_512_256;
            end

            st_alu_mult_mult_11 : begin
                // r_p[256:128] = {a[15] * b, a[13] * b, a[11] * b, a[9] * b}
                s_to_mult_a_sel             = sel_a11;
                s_to_mult_b_sel             = sel_b;
                s_p_ce                      = p_ce_high;
                // shift r_c and b 16 bits right
                s_c_ce                      = c_ce_shift_r16;
                o_mult_in_reg_ctrl_b_sft    = 1'b1;
            end

            st_alu_mult_mult_final_add : begin
                // r_ce[512:256] += r_p
                s_to_adder_a_sel            = sel_p;
                s_to_adder_b_sel            = sel_c_511_256;
                s_c_ce                      = c_ce_512_256;
            end

            // MODULAR REDUCTION BY 2^255 - 19
            st_alu_mult_mult_25519_set_a : begin
                // store r_c[509:255] to a
                o_mult_in_reg_ctrl_a_we     = 1'b1;
            end

            // r_c[527:256] = a * 19
            st_alu_mult_mult_25519_ph19_00 : begin
                s_to_mult_a_sel             = sel_a00;
                s_to_mult_b_sel             = sel_19;
                s_p_ce                      = p_ce_low;
            end

            st_alu_mult_mult_25519_ph19_01 : begin
                s_to_mult_a_sel             = sel_a01;
                s_to_mult_b_sel             = sel_19;
                s_p_ce                      = p_ce_high;
            end

            st_alu_mult_mult_25519_ph19_10_add_0 : begin
                s_to_mult_a_sel             = sel_a10;
                s_to_mult_b_sel             = sel_19;
                s_p_ce                      = p_ce_low;

                s_to_adder_a_sel            = sel_p;
                s_to_adder_b_sel            = sel_0;
                s_c_ce                      = c_ce_512_256;
            end

            st_alu_mult_mult_25519_ph19_11 : begin
                s_to_mult_a_sel             = sel_a11;
                s_to_mult_b_sel             = sel_19;
                s_p_ce                      = p_ce_high;
            end

            st_alu_mult_mult_25519_ph19_final_add : begin
                s_to_adder_a_sel            = sel_p;
                s_to_adder_b_sel            = sel_c_511_272;
                s_c_ce                      = c_ce_527_272;
            end

            st_alu_mult_mult_25519_ph19h19 : begin
                // r_p = r_c[526:511] * 19
                s_to_mult_a_sel             = sel_word;
                s_to_mult_b_sel             = sel_19;
                s_p_ce                      = p_ce_word;
            end

            st_alu_mult_mult_25519_ph19h_add : begin
                // r_c[512:256] += r_p
                s_to_adder_a_sel            = sel_p;
                s_to_adder_b_sel            = sel_c_510_256;
                s_c_ce                      = c_ce_512_256;
            end

            st_alu_mult_mult_25519_ph19h19_add_pl : begin
                // r_c[256:0] = r_c[254:0] + r_c[511:256]
                s_to_adder_a_sel            = sel_c_low;
                s_to_adder_b_sel            = sel_c_511_256;
                s_c_ce                      = c_ce_256_0;
            end

            st_alu_mult_done : begin
                o_mult_done                 = 1'b1;
                s_mult_cnt_rst              = 1'b1;
                s_p_rst                     = 1'b1;
            end

            default : begin
                // No action for unhandled states, signals retain default values set at the beginning.
            end
        endcase
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off

    assert property (@(posedge clk_sys)
        (curr_state != st_alu_mult_idle) |-> $stable(i_mult_op)
    ) else $error("alu_mult - i_mult_op not stable while operating!");

    // synthesis translate_on

endmodule