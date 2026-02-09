/***************************************************************************************************
* TSMBIST - Header file with defines
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

// Macros for computing higher/lower multiples
`define high_multiple32(x) ((((x-1) >> 5) + 1) << 5)
`define low_multiple8(x) (((x-1) >> 3) << 3)
