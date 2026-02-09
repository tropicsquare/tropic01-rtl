/**************************************************************************************************
* Serial subsystem - Package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package ss_pkg;

    const logic [15:0]  C_SS_ID_CODE    = 16'h0200;

    // Default trimming values as recommended by PD.
    const logic         C_SS_RAM_DVSE   = 1'b0;
    const logic [2:0]   C_SS_RAM_DVS    = 3'b100;

    // Last register address
    const logic [15:0]  C_SS_LAST_REG   = 16'h0034;

endpackage