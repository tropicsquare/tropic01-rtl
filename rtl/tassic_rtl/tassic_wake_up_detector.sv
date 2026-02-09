/**************************************************************************************************
* Tassic Wake-up detector - Synthesizable model
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_wake_up_detector (
        input  logic            scan_mode,
        input  logic            por_n_vdd_1v2,
        inout                   pad6,           // CSN

        input  logic            pm_on_clr,
        input  logic            wake_up_clr,
        output logic            wake_up

// synthesis translate_off
// synthesis translate_on
    );

    // TODO: Create some more elaborate behav model ?
    assign wake_up = 1'b0;

endmodule