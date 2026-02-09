/**************************************************************************************************
* SPECT - CONTROLLER - Program Counter
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  Control signals:
*      pe - preload enable - active in '1' - loads the value on "i_newpc" to "r_pc" register.
*      ie - increment enable - active in '1' - "r_pc" = "r_pc" + 0x4
*
*  Value of the program counter is always available on "o_pc" port.
*
*  Dimensions:
*      width ... 16
*
*  Notes:
*      If both "pe" and "ie" control signals are active, "ie" has priority.
*      However this should not happen and it is bad use of this unit.
*      In such case assertion will raise error.
*
**************************************************************************************************/

module spect_pc
    import spect_ctrl_pkg::*;
    import spect_pkg::*;
#(
    parameter int G_PC_WIDTH = C_ADDR_WIDTH
)(
    input  logic                    clk_sys,
    input  logic                    rst,
    input  logic [G_PC_WIDTH-1:0]   i_newpc,
    output logic [G_PC_WIDTH-1:0]   o_pc,
    input  spect_fsm_pc_ctrl_ret_t  i_pc_ctrl
);

    logic [G_PC_WIDTH-1:0] r_pc;

    // Program Counter register
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            r_pc <= '0;
        end else begin
            if (i_pc_ctrl.ie) begin
                r_pc <= r_pc + 4;
            end
            else if (i_pc_ctrl.pe) begin
                r_pc <= i_newpc;
            end
        end
    end

    assign o_pc = r_pc;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off

    // Attempt to simultaneously preload and increment PC
    assert property (@(posedge clk_sys)
        !(i_pc_ctrl.ie && i_pc_ctrl.pe)
    ) else $error("pc - Attempt to simultaneously preload and increment PC!");

    // synthesis translate_on

endmodule
