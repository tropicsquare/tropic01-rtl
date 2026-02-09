/**************************************************************************************************
* SPECT- DTPH - ALU - CALCULATION - Modular unit for general modulus
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  Inputs:
*      * Gets input values (a, b, m) on "i_mod_in" port. "i_mod_in" is assumed stable during
*        calculation
*      * Gets operation to perform on "i_mod_op" port.
*      * "i_mod_acm" determines if the unit operates in accumulator mode
*          ( A = i_mod_acm = '1' ? r_c : i_mod_in.a )
*          ( B = i_mod_in.b )
*          ( M = i_mod_in.m )
*
*  Outputs:
*      * The result is available on "o_mod_res" port and it is content of "r_c" register when
*        operation is done.
*      * The unit sets control signal for alu_in_reg to do left shift of a|b on "mod_in_reg_ab_sft"
*
*  Operations:
*      * alu_mod_op_add          - C = A + B (mod M)
*      * alu_mod_op_sub          - C = A - B (mod M)
*      * alu_mod_op_reduce       - A|B (mod M)
*      * alu_mod_op_reduce_once  - C = A >= M ? A - M : A
*      * alu_mod_op_nm_add       - C = A + B, r_adder_i_carry = (A+B)(256)
*      * alu_mod_op_nm_add_c     - C = A + B + r_adder_i_carry
*
*  Algorithms:
*      * addition mod M:
*          1. C = A + B
*          2. C = C >= M ? C - M : C
*          3. return C
*      * subtraction mod M:
*          1. C = A - B
*          2. C = A < B ? C + M : C
*          3. return C
*      * reduction mod M
*          1. C = 0; AB = A * 2^256 + B (assume a and b in "spect_alu_in_reg" as one 512 bit value)
*          2. for i in 0 to 511 loop
*          3.  tmp = (C << 1); tmp(0) = AB(511)
*              C = tmp >= M ? tmp - M : tmp
*              AB = (AB << 1) (left-shift of a and b values in "spect_alu_in_reg")
*          4. return C
*
*  Protocol for operation:
*      1. External system prepares values to "spect_alu_in_reg" or directly to input ports.
*      2. External system sets "i_mod_op" and "i_mod_acm" depending of what operation
*         will be performed and sets "i_mod_start" = '1'. "i_mod_op" and "i_mod_acm" are assumed
*         to be stable during the calculation.
*      3. The unit perform the operation.
*      4. When operation is done, unit sets "o_mod_done" = '1' and moves to "st_alu_mod_idle" state.
*         In the same cycle "o_mod_res" contains the result.
*
*      Notes:
*          The unit moves to "st_alu_mod_idle" state right after the calculation is done and
*          DO NOT wait on "i_mod_start" = 0. Whenever "i_mod_start" is active and unit is in
*          "st_alu_mod_idle" state, it starts new operation. This helps external system to not
*          have to wait one cycle between operations and is very helpful when using the unit
*          in accumulator mode.
*
*          The unit assumes that it can fully control "spect_alu_in_reg" and it is not touched
*          by external system or other unit during calculation. It is responsibility of external
*          system to ensure this condition is fulfilled.
*
**************************************************************************************************/

module spect_alu_mod
    import spect_pkg::*;
    import spect_alu_pkg::*;
(
    input   logic                 clk_sys,
    input   logic                 rst,

    input   alu_mod_in_ret_t      i_mod_in,

    input   alu_mod_op_t          i_mod_op,
    input   logic                 i_mod_acm,

    output  logic [255:0]         o_mod_res,

    output  logic                 o_mod_in_reg_ctrl_ab_sft,

    input   logic                 i_mod_start,
    output  logic                 o_mod_done,

    input   logic                 scan_mode
);

    // REGISTER C SIGNALS
    logic [256:0] r_c;
    logic         s_c_we;
    logic         s_c_rst;
    logic         r_c_rst;

    // ADDER I/O DATA SIGNALS
    logic [256:0] adder_i_a;
    logic [255:0] adder_i_b;
    logic         adder_i_carry;
    logic [256:0] adder_o_mod_res;

    logic         r_adder_i_carry;
    logic         r_adder_i_carry_en;

    // CONTROL AND SELECT SIGNALS
    logic         s_adder_i_a_sel;
    logic         s_adder_i_b_sel;
    logic         s_adder_minus;
    logic         s_adder_carry;
    logic         s_reduce;
    logic         s_shift;

    // OTHER DATA SIGNALS
    logic [256:0] to_c;
    logic [256:0] from_c;

    // CONTROLLER STATE SIGNALS
    typedef enum logic [3:0] {
        st_alu_mod_idle,
        st_alu_mod_add,
        st_alu_mod_add_reduce,
        st_alu_mod_sub,
        st_alu_mod_sub_reduce,
        st_alu_mod_add_nm_c,
        st_alu_mod_clear_c,
        st_alu_mod_wait_on_cleared_c,
        st_alu_mod_reduce,
        st_alu_mod_reduce_once,
        st_alu_mod_done
    } state_t;

    state_t curr_state;
    state_t next_state;

    // MAIN COUNTER SIGNALS
    logic [9:0]   r_main_cnt;
    logic         s_main_cnt_en;
    logic         r_main_cnt_rst;
    logic         s_main_cnt_rst;

    localparam int unsigned C_REDUC_ITER = 511;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // DATAPATH
    ///////////////////////////////////////////////////////////////////////////////////////////

    // selection of adder input A
    always_comb begin : to_adder_a_sel_proc
        if (s_adder_i_a_sel) begin
            adder_i_a = {1'b0, i_mod_in.a};
        end
        else begin
            adder_i_a = from_c;
        end
    end

    // selection of adder input B
    always_comb begin : to_adder_b_select
        if (s_adder_i_b_sel) begin
            if (s_adder_minus) begin
                adder_i_b = ~i_mod_in.b; // A - B
            end
            else begin
                adder_i_b = i_mod_in.b;  // A + B
            end
        end
        else begin
            if (s_adder_minus) begin
                adder_i_b = ~i_mod_in.m; // A - MOD
            end
            else begin
                adder_i_b = i_mod_in.m;  // A + MOD
            end
        end
    end

    // selection of register C input - adder result or A operand
    always_comb begin : to_c_sel_proc
        if (s_reduce) begin
            if (adder_i_a[256] | adder_o_mod_res[256]) begin
                // we want to reduce and A operand was not in GF(m)
                to_c = {1'b0, adder_o_mod_res[255:0]};
            end
            else begin
                // we want to reduce, but the A operand is already in GF(m)
                to_c = {1'b0, adder_i_a[255:0]};
            end
        end
        else begin
            // we don't want to reduce, so to_c is the result of adder
            to_c = adder_o_mod_res;
        end
    end

    // register for carry bit/flag
    always_ff @(posedge clk_sys or posedge rst) begin : adder_carry_reg_proc
        if (rst) begin
            r_adder_i_carry <= 1'b0;
        end
        else begin
            if (r_adder_i_carry_en) begin
                r_adder_i_carry <= adder_o_mod_res[256];
            end
        end
    end

    // selection of carry bit for adder
    always_comb begin : adder_carry_sel_proc
        if (s_adder_minus) begin
            adder_i_carry = 1'b1;
        end
        else begin
            adder_i_carry = r_adder_i_carry & s_adder_carry;
        end
    end

    // 256 bit adder with carry-in
    assign adder_o_mod_res = {1'b0, adder_i_a[255:0]} + {1'b0, adder_i_b[255:0]} + {256'b0, adder_i_carry};

    // Conditional left-shift of reg C value to signal for adder
    // if shifting, the MSB(i_a) is "shifted in"
    assign from_c = s_shift ? {r_c[255:0], i_mod_in.a[255]} : r_c;

    // Register C
    always_ff @(posedge clk_sys or posedge r_c_rst) begin : c_reg_proc
        if (r_c_rst) begin
            r_c <= '0;
        end
        else if (s_c_we) begin
            r_c <= to_c;
        end
    end

    rst_reg c_rst_reg_inst (
        .clk    (clk_sys),
        .rst    (rst),
        .tst_en (scan_mode),
        .d      (s_c_rst),
        .q      (r_c_rst)
    );

    // pass value of register C to output
    assign o_mod_res = r_c[255:0];

    ///////////////////////////////////////////////////////////////////////////////////////////
    // CONTROLLER
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Main Counter
    always_ff @(posedge clk_sys or posedge r_main_cnt_rst) begin : main_cnt_proc
        if (r_main_cnt_rst) begin
            r_main_cnt <= '0;
        end
        else if (s_main_cnt_en) begin
            r_main_cnt <= r_main_cnt + 1;
        end
    end

    rst_reg main_cnt_rst_reg_inst (
        .clk    (clk_sys),
        .rst    (rst),
        .tst_en (scan_mode),
        .d      (s_main_cnt_rst),
        .q      (r_main_cnt_rst)
    );

    // State Register
    always_ff @(posedge clk_sys or posedge rst) begin : state_reg_proc
        if (rst) begin
            curr_state <= st_alu_mod_idle;
        end else begin
            curr_state <= next_state;
        end
    end

    // Next State Logic
    always_comb begin : fsm_transition_proc
        next_state = curr_state;

        case (curr_state)
            // IDLE
            st_alu_mod_idle : begin
                if (i_mod_start) begin
                    case (i_mod_op)
                        alu_modular_op_add,
                        alu_modular_op_nm_add       : next_state = st_alu_mod_add;
                        alu_modular_op_sub          : next_state = st_alu_mod_sub;
                        alu_modular_op_reduce       : next_state = st_alu_mod_clear_c;
                        alu_modular_op_nm_add_c     : next_state = st_alu_mod_add_nm_c;
                        alu_modular_op_reduce_once  : next_state = st_alu_mod_reduce_once;
                    endcase
                end
            end

            st_alu_mod_clear_c : begin
                next_state = st_alu_mod_wait_on_cleared_c;
            end

            st_alu_mod_wait_on_cleared_c : begin
                next_state = st_alu_mod_reduce;
            end

            // ADDITION MODULO M/NON-MODULAR
            st_alu_mod_add : begin
                if (i_mod_op == alu_modular_op_nm_add) begin
                    next_state = st_alu_mod_done;
                end
                else begin
                    next_state = st_alu_mod_add_reduce;
                end
            end

            st_alu_mod_add_reduce : begin
                next_state = st_alu_mod_done;
            end

            // SUBTRACTION MODULO M
            st_alu_mod_sub : begin
                next_state = st_alu_mod_sub_reduce;
            end

            st_alu_mod_sub_reduce : begin
                next_state = st_alu_mod_done;
            end

            // REDUCTION MODULO M
            st_alu_mod_reduce : begin
                if (r_main_cnt == C_REDUC_ITER) begin
                    next_state = st_alu_mod_done;
                end
            end

            // NON-MODULAR ADDITION WITH CARRY
            st_alu_mod_add_nm_c : begin
                next_state = st_alu_mod_done;
            end

            // ONE-TIME REDUCTION
            st_alu_mod_reduce_once : begin
                next_state = st_alu_mod_done;
            end

            default : begin
                next_state = st_alu_mod_idle;
            end
        endcase
    end

    // Output Logic
    always_comb begin : fsm_output_proc
        s_main_cnt_en               = 1'b0;
        s_main_cnt_rst              = 1'b0;

        s_c_we                      = 1'b0;
        s_c_rst                     = 1'b0;

        s_adder_i_a_sel             = 1'b0;
        s_adder_i_b_sel             = 1'b0;
        s_adder_minus               = 1'b0;
        s_adder_carry               = 1'b0;
        s_reduce                    = 1'b0;
        s_shift                     = 1'b0;

        o_mod_in_reg_ctrl_ab_sft    = 1'b0;
        o_mod_done                  = 1'b0;

        r_adder_i_carry_en          = 1'b0;

        case (curr_state)
            // IDLE
            st_alu_mod_idle : begin
                // No specific outputs set here, defaults from above apply
            end

            // resets register r_c
            st_alu_mod_clear_c : begin
                s_c_rst                     = 1'b1;
            end

            // "dummy" state to wait one cycle until register r_c is ready to use after reset
            st_alu_mod_wait_on_cleared_c : begin
                // No specific outputs set here, defaults from above apply
            end

            // ADDITION MODULO M
            st_alu_mod_add : begin
                s_c_we                      = 1'b1;
                s_adder_i_a_sel             = ~i_mod_acm;
                s_adder_i_b_sel             = 1'b1;
                r_adder_i_carry_en          = 1'b1;
            end

            st_alu_mod_add_reduce : begin
                s_c_we                      = 1'b1;
                s_adder_minus               = 1'b1;
                s_reduce                    = 1'b1;
            end

            // SUBTRACTION MODULO M
            st_alu_mod_sub : begin
                s_c_we                      = 1'b1;
                s_adder_i_a_sel             = ~i_mod_acm;
                s_adder_i_b_sel             = 1'b1;
                s_adder_minus               = 1'b1;
                r_adder_i_carry_en          = 1'b1;
            end

            st_alu_mod_sub_reduce : begin
                s_c_we                      = ~r_c[256];
                s_reduce                    = 1'b1;
            end

            // REDUCTION MODULO M
            st_alu_mod_reduce : begin
                s_c_we                      = 1'b1;
                s_main_cnt_en               = 1'b1;
                o_mod_in_reg_ctrl_ab_sft    = 1'b1;
                s_adder_minus               = 1'b1;
                s_reduce                    = 1'b1;
                s_shift                     = 1'b1;
            end

            // NON-MODULAR ADDITION WITH CARRY
            st_alu_mod_add_nm_c : begin
                s_c_we                      = 1'b1;
                s_adder_carry               = 1'b1;
                s_adder_i_a_sel             = 1'b1;
                s_adder_i_b_sel             = 1'b1;
                r_adder_i_carry_en          = 1'b1;
            end

            // ONE-TIME REDUCTION
            st_alu_mod_reduce_once : begin
                s_c_we                      = 1'b1;
                s_adder_i_a_sel             = ~i_mod_acm;
                s_adder_minus               = 1'b1;
                s_reduce                    = 1'b1;
            end

            default : begin
                o_mod_done                  = 1'b1;
                s_main_cnt_rst              = 1'b1;
            end
        endcase
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off

    assert property (@(posedge clk_sys) (curr_state != st_alu_mod_idle) |-> $stable(i_mod_op))
        else $error("alu_mod - i_mod_op not stable while operating!");

    assert property (@(posedge clk_sys) (curr_state != st_alu_mod_idle) |-> $stable(i_mod_acm))
        else $error("alu_mod - i_mod_acm not stable while operating!");

    // synthesis translate_on

endmodule