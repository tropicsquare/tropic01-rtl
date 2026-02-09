/**************************************************************************************************
* SPECT - CONTROLLER - Return Address Register Stack
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Stack for 16 bit return addresses of firmware. Used in "spect_cpu_ctrl".
*
* Control signals:
*   push - push value on "i_val" on top of the stack.
*   pop  - pop the value on top of the stack, moves the "r_stack_ptr" on the nex value in stack.
*
* Outputs:
*   On "o_val" port is always available the value on top of the stack.
*   "o_full" indicates, is the stack is full. ('1' = full)
*
* Dimensions:
*   data width ... 16
*   depth ........ generic, by default 4
*
* Notes:
*   Stack pointer is implemented as depth+1 wide shift register with hot one. Each bit of
*   the stack pointer is used as write enable to each register of the stack.
*   So "r_stack_ptr(I)" is write enable for "r_stack_arr(I)", and it always points one
*   position above the stack top. When "i_rar_ctrl.push" = '1', value on "i_val" is written
*   to the register where "r_stack_ptr" points, and "r_stack_ptr" is shifted left.
*   E. g. "r_stack_ptr(2)" = '1' -> "r_stack_arr(2)" <= "i_val".
*   When "i_rar_ctrl.pop" = '1', "r_stack_ptr" is shifted right. The new top value is available
*   on "o_val" in next cycle.
*
**************************************************************************************************/

module spect_rar_stack
    import spect_pkg::*;
    import spect_ctrl_pkg::*;
#(
    parameter int G_RAR_DEPTH = 4,
    parameter int G_RAR_WIDTH = C_ADDR_WIDTH
) (
    input   logic                           clk_sys,
    input   logic                           rst,

    input   spect_fsm_rar_stack_ctrl_ret_t  i_rar_stack_ctrl,

    input   logic [G_RAR_WIDTH-1 : 0]       i_rar_stack_val,
    output  logic [G_RAR_WIDTH-1 : 0]       o_rar_stack_top
);

    logic [G_RAR_DEPTH-1 : 0][G_RAR_WIDTH-1 : 0] r_stack_arr;
    logic [G_RAR_DEPTH : 0]                      r_stack_ptr; // G_RAR_DEPTH + 1 bits wide
    logic [G_RAR_DEPTH : 0]                      d_stack_ptr;

    // register array for stack
    always_ff @(posedge clk_sys or posedge rst) begin : stack_arr_proc
        if (rst) begin
            r_stack_arr <= '0;
        end
        else if (i_rar_stack_ctrl.push) begin
            for (int I = 0; I <= G_RAR_DEPTH-1; I++) begin // Loop from 0 to G_RAR_DEPTH-1
                if (r_stack_ptr[I]) begin
                    r_stack_arr[I] <= i_rar_stack_val;
                end
            end
        end
    end

    // pass value on top of the stack to "o_rar_stack_top"
    always_comb begin : pop_proc
        o_rar_stack_top = '0;
        for (int I = 1; I <= G_RAR_DEPTH; I++) begin // Loop from 1 to G_RAR_DEPTH
            if (r_stack_ptr[I]) begin
                o_rar_stack_top = r_stack_arr[I-1];
            end
        end
    end

    // stack pointer shift register
    // reset value = 1 (meaning the '0'th position of the 1-hot pointer is active)
    // i_rar_stack_ctrl.push = '1' -> left shift
    // i_rar_stack_ctrl.pop = '1'  -> right shift

    always_comb begin
        if (i_rar_stack_ctrl.push & ~r_stack_ptr[G_RAR_DEPTH]) begin
            d_stack_ptr = {r_stack_ptr[G_RAR_DEPTH-1 : 0], 1'b0};
        end
        else if (i_rar_stack_ctrl.pop & ~r_stack_ptr[0]) begin
            d_stack_ptr = {1'b0, r_stack_ptr[G_RAR_DEPTH : 1]};
        end
        else begin
            d_stack_ptr = r_stack_ptr;
        end
    end

    always_ff @(posedge clk_sys or posedge rst) begin : stack_ptr_reg
        if (rst) begin
            r_stack_ptr <= 'b1;
        end
        else begin
            r_stack_ptr <= d_stack_ptr;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off

    // Stack overflow should never happen
    assert property (@(posedge clk_sys)
    !(r_stack_ptr[G_RAR_DEPTH] && i_rar_stack_ctrl.push)
    ) else $error("rar_stack - RAR Stack overflow!");

    // Stack underflow should never happen
    assert property (@(posedge clk_sys)
    !(r_stack_ptr[0] && i_rar_stack_ctrl.pop)
    ) else $error("rar_stack - RAR Stack underflow!");

    // Stack pointer must always be one-hot
    assert property (@(posedge clk_sys)
    $onehot(r_stack_ptr)
    ) else $error("rar_stack - RAR Stack ptr lost one hot!");

    // synthesis translate_on

endmodule
