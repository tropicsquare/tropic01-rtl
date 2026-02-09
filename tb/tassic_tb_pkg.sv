/**************************************************************************************************
* TROPIC01 - Demonstrator Testbench package
*
* For the license see LICENSE.txt file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package tassic_tb_pkg;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // TPDI
    ///////////////////////////////////////////////////////////////////////////////////////////
    typedef struct packed {
        logic       rdy;
        logic       clk;
        logic [3:0] d_i;
        logic [3:0] d_o;
        logic       csn;
    } tpdi_pins_t;

    localparam              P_TPDI_CLK_PERIOD       = 400ns;
    localparam              P_TPDI_CNS_OFFSET       = 150ns;
    localparam logic [7:0]  P_TPDI_CMD_WRITE        = 8'b0000_0010;
    localparam logic [7:0]  P_TPDI_CMD_READ         = 8'b0000_0011;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SPI
    ///////////////////////////////////////////////////////////////////////////////////////////
    typedef struct packed {
        logic sdi;
        logic sdo;
        logic sck;
        logic csn;
    } spi_pins_t;

    localparam              P_SPI_CLK_PERIOD        = 400ns;
    localparam              P_SPI_CSN_OFFSET        = 150ns;
    localparam              P_SPI_SDI_SETUP         = 20ns;
    localparam              P_SPI_SDI_HOLD          = 20ns;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Memory Map - Base address of each HW block for BLOCK_ID test
    // See documentation for complete memory map
    ///////////////////////////////////////////////////////////////////////////////////////////
    localparam              P_CPUSS_BASE_ADDR       = 32'h0000_0000;
    localparam              P_SOCCTRL_BASE_ADDR     = 32'h0200_0000;
    localparam              P_SECCNTR_BASE_ADDR     = 32'h0201_0000;
    localparam              P_MBIST_BASE_ADDR       = 32'h0202_0000;
    localparam              P_SS_BASE_ADDR          = 32'h0300_0000;
    localparam              P_SCB_BASE_ADDR         = 32'h0400_0000;
    localparam              P_CPB_BASE_ADDR         = 32'h0401_0000;
    localparam              P_MACANDD_BASE_ADDR     = 32'h0402_0000;
    localparam              P_SPECT_BASE_ADDR       = 32'h0403_0000;
    localparam              P_FSS_BASE_ADDR         = 32'h0500_0000;
    localparam              P_OTP_BASE_ADDR         = 32'h0600_0000;
    localparam              P_EDB_BASE_ADDR         = 32'h0700_0000;
    localparam              P_KDB_BASE_ADDR         = 32'h0701_0000;

endpackage