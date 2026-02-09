/**************************************************************************************************
* tassic_pads_ana - Dummy model of analog pad
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_pads_ana import tassic_pkg::*; (
    // IOs
    inout                   sig_0ohm,
    inout                   sig_50ohm,
    inout                   sig_250ohm

// synthesis translate_off
// synthesis translate_on
);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Analog signal Pad
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign sig_0ohm     = 1'b0;
    assign sig_50ohm    = 1'b0;
    assign sig_250ohm   = 1'b0;

endmodule
