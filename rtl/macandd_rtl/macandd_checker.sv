/**************************************************************************************************
* MAC and destroy - Consistency checker
*
* Decription:
*       Checks following:
*           1. macandd_flash_read_data is equal to 0xFFFFFFFF (Erase Error).
*           2. macandd_flash_read_data[7:0] equals to current value of slot register
*              (Read Error)
*           3. macandd_flash_read_data equals to prev_random_number (Read Error)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module macandd_checker import macandd_pkg::*; (

        //////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        //////////////////////////////////////////////////////////////////////////////////////////

        // Data input from Flash Interface
        input  logic [31:0]                     macandd_flash_read_data,

        // Slot register
        input  logic [7:0]                      slot_register,

        // Previous Random number
        input  logic [31:0]                     prev_random_number,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Status signals
        //////////////////////////////////////////////////////////////////////////////////////////
        output logic                            mismatch_slot_register,
        output logic                            mismatch_prev_random_number
    );

    // Note:
    //  It is up to controller to evaluate these signals in proper time when inputs contain
    //  valid value!

    assign mismatch_slot_register = (macandd_flash_read_data[7:0] == slot_register) ? 1'b0 : 1'b1;
    assign mismatch_prev_random_number = (macandd_flash_read_data == prev_random_number) ? 1'b0 : 1'b1;

endmodule