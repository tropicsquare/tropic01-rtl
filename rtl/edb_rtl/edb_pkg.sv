/**************************************************************************************************
* EDB - Package
*
*   -   EDB package with defined constants and parameters
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package edb_pkg;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // EDB Block ID Code
    ///////////////////////////////////////////////////////////////////////////////////////////
    
    localparam      logic [15:0]    C_ID_CODE           = 16'h420;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // EDB Mode
    ///////////////////////////////////////////////////////////////////////////////////////////
    const           logic           C_MODE_NORMAL       = 1;
    const           logic [1:0]     C_MODE_DEBUG        = 2;
    const           logic [2:0]     C_MODE_RAW          = 4;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // KECCAK Parameters
    ///////////////////////////////////////////////////////////////////////////////////////////
    localparam                      C_P                 = 200;
    localparam                      C_LANE_WIDTH        = C_P / 25;
    localparam                      C_DATA_WIDTH        = 32;
    localparam                      C_RATE              = 4;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SCAN WRAPPER Input/Output width
    ///////////////////////////////////////////////////////////////////////////////////////////

    localparam                      P_KCK_INPUT_WIDTH   = 14 + C_DATA_WIDTH;
    localparam                      P_KCK_OUTPUT_WIDTH  = C_DATA_WIDTH;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // REGMAP registers
    ///////////////////////////////////////////////////////////////////////////////////////////
    typedef struct {
        logic           dbg_wait;
        logic [2:0]     mode;
        logic [7:0]     kck_rounds_num;
        logic [10:0]    max_trf;
        logic [3:0]     enpy_rounds;
        logic [3:0]     dmy_rounds;

    } t_config_reg;



endpackage
