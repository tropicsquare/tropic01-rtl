/**************************************************************************************************
* tassic_pads_pore - Power on Control pad model.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_pads_pore import tassic_pkg::*; (
    inout                            pore
);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Power on Control for PADs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign pore = 1'b1;

endmodule
