/**************************************************************************************************
* MAC and destroy - Clock gating for KMAC core
*
* Decription:
*       Gates clock for KMAC instance. Clock are ungated if data are loaded to/from KMAC,
*       or KMAC is operating. Clock are un-gated for two more cycles to cover the latency
*       of KMAC operation (it might take up to 2 cycles to KMAC to set busy signal).
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module macandd_kmac_clock_gater import macandd_pkg::*; (

        // Reset and clock
        input  logic            rst,
        input  logic            clk_sys_stealed,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Clock gating enables
        //////////////////////////////////////////////////////////////////////////////////////////

        // From KMAC control / Status
        input  logic            kmac_cmd_din_valid,
        input  logic            kmac_cmd_compute_perm,
        input  logic            kmac_cmd_compute_share_c,
        input  logic            kmac_cmd_absorb_key,
        input  logic            kmac_cmd_get_output,
        input  logic            kmac_busy,

        // Debug enable (clock always on)
        input  logic            mode_clk_en,

        input  logic            scan_mode,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Output clock
        //////////////////////////////////////////////////////////////////////////////////////////
        output logic            clk_kmac
    );

    logic clk_en_d;
    logic clk_en_q;
    logic clk_en_q_q;
    logic clk_en_merged;

    assign clk_en_d =
        kmac_cmd_din_valid |        
        kmac_cmd_compute_perm |
        kmac_cmd_compute_share_c |
        kmac_cmd_absorb_key |
        kmac_cmd_get_output |
        kmac_busy;

    // KMAC has all inputs registered! Due to this, we must enable clock in the cycle when we
    // issue command to it and also one clock cycle later!
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            clk_en_q <= 1'b0;
            clk_en_q_q <= 1'b0;
        end else begin
            clk_en_q <= clk_en_d;
            clk_en_q_q <= clk_en_q;
        end
    end

    // Always un-gate the clock when mode_clk_en=1'b1
    assign clk_en_merged = clk_en_d | clk_en_q | clk_en_q_q | mode_clk_en;

    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_inst (
        .clk_in     (clk_sys_stealed),
        .clk_en     (clk_en_merged),
        .tst_en     (scan_mode),

        .clk_out    (clk_kmac)
    );

endmodule