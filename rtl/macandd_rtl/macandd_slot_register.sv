/**************************************************************************************************
* MAC and destroy - Slot register
*
* Decription:
*       Holds current content of MAC-and-Destroy Slot index (used as sector in Flash).
*       Implements Tripple Majority protection to increase attack tolerance.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module macandd_slot_register import macandd_pkg::*; (

        // Reset and clock
        input  logic                            clk_sys_stealed,
        input  logic                            rst,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        //////////////////////////////////////////////////////////////////////////////////////////

        // Data input
        input  logic [7:0]                      macandd_data_in,    

        // Slot register 
        output logic [7:0]                      slot_register,      

        //////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status signals
        //////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            slot_register_ce,
        output logic                            err_slot_register
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Tripple majority register with error detection
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tr_maj_edet_reg_ce_vect #(
        .G_RESET_VALUE      (8'h00),
        .G_WIDTH            (8)
    ) tr_maj_edet_reg_ce_vect_inst (
        .clk                (clk_sys_stealed),
        .rst                (rst),
        .clk_en             (slot_register_ce),

        .data_in            (macandd_data_in),
        .data_out           (slot_register),

        .err_out            (err_slot_register)
    );

endmodule