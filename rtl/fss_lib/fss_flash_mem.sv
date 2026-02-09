/**************************************************************************************************
* Flash Memory wrapper
*
*  This module is not publicly available, as its functionality is tightly coupled to
*  licensed third-party intellectual property.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_flash_mem import fss_pkg::*; (

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                clk_sys             ,
    input  logic                rst                 ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // FLASH functional interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic  [16:0]        flash_a             ,
    input  logic  [38:0]        flash_din           ,
    output logic  [38:0]        flash_dout          ,
    input  t_flash_ctrl_sigs    flash               ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Others
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                scan_mode           ,
    input  logic                flash_test_mode
  );

  assign flash_dout = '0;

endmodule