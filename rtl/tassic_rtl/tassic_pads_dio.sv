/**************************************************************************************************
* tassic_pads_dio - Digital Input / Output synthesizable model of pad
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_pads_dio import tassic_pkg::*; (
    // IOs
    inout                                   pad,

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

    assign pad = (cfg[C_PAD_IDDQ]) ? 1'bZ :
                 (cfg[C_PAD_OE])   ? cfg[C_PAD_DO] :
                                     1'bZ;
    assign di = pad;

endmodule
