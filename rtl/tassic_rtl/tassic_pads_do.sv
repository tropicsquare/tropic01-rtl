/**************************************************************************************************
* tassic_pads_do - Digital Output synthesizable model of pad
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_pads_do import tassic_pkg::*; (
    // IOs
    output                                  pad,

    // pad control and data signals
    // 8                             0
    // IDDQ PU PD SMT IE DR1 DR0 OE DO
    output logic                            di,
    input  logic [C_PAD_CFG_BITS-1:0]       cfg,
    inout                                   pore
);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Digital IO Pad model
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign di = (cfg[C_PAD_OE]) ? cfg[C_PAD_DO] :
                                  pad;
    assign pad = (cfg[C_PAD_OE]) ? cfg[C_PAD_DO] : 1'b0;

endmodule
