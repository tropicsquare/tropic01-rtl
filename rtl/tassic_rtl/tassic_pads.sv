/**************************************************************************************************
* tassic_pads - Padring
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_pads import tassic_pkg::*; (
    // IOs

    // Power pads
// synthesis translate_off
// synthesis translate_on

    // analog pads has not pad connection so removing from this interface
    //inout                             pad11_tpm,
    // not bonded to physical package
    //inout                             test_flash,

    // digital ios
    inout                               pad1,
    inout                               pad2,
    inout                               pad3,
    inout                               pad4,
    inout                               pad5,
    inout                               pad6,
    inout                               pad7,
    inout                               pad8,
    inout                               pad12,
    inout                               pad13,
    ////////////////////////////////////////////////////////////////////////////////////////////////
    // *** DEVIATION FROM ORIGINAL RTL DESIGN ***
    /* Original:
    inout                               pad14,
    inout                               pad15,
    inout                               pad16,
    inout                               pad17,
    inout                               pad14,
    */
    inout                               pad14_in,
    inout                               pad15_in,
    inout                               pad16_in,
    inout                               pad17_in,
    inout                               pad14_out,
    inout                               pad15_out,
    inout                               pad16_out,
    inout                               pad17_out,
    ////////////////////////////////////////////////////////////////////////////////////////////////
    inout                               pad18,
    inout                               pad19,
    inout                               pad20,
    inout                               pad21,
    inout                               pad22,
    inout                               pad23,
    inout                               pad24,

    // CSN in 3v3 domain
    output                              pad6_3v3,

    // Analog connections
    inout                               pm_ana_test,

    // Power connections
// synthesis translate_off
// synthesis translate_on

    // Digital connections - tassic core interface side

    // pad control and data signals

    // 8                             0
    // IDDQ PU PD SMT IE DR1 DR0 OE DO
    output logic                        pad1_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad1_cfg,
    output logic                        pad2_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad2_cfg,
    output logic                        pad3_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad3_cfg,
    output logic                        pad4_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad4_cfg,
    output logic                        pad5_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad5_cfg,
    output logic                        pad6_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad6_cfg,
    output logic                        pad7_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad7_cfg,
    output logic                        pad8_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad8_cfg,
    output logic                        pad12_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad12_cfg,
    output logic                        pad13_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad13_cfg,
    output logic                        pad14_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad14_cfg,
    output logic                        pad15_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad15_cfg,
    output logic                        pad16_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad16_cfg,
    output logic                        pad17_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad17_cfg,
    output logic                        pad18_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad18_cfg,
    output logic                        pad19_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad19_cfg,
    output logic                        pad20_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad20_cfg,
    output logic                        pad21_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad21_cfg,
    output logic                        pad22_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad22_cfg,
    output logic                        pad23_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad23_cfg,
    output logic                        pad24_di,
    input  logic [C_PAD_CFG_BITS-1:0]   pad24_cfg
);

    wire                                pore_int;


    // IO padring

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Digital Pads
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Scan Mode
    tassic_pads_di  i_pad1  ( .pad(pad1),  .di(pad1_di),  .cfg(pad1_cfg),  .pore(pore_int) );
    // FTest Mode
    tassic_pads_di  i_pad2  ( .pad(pad2),  .di(pad2_di),  .cfg(pad2_cfg),  .pore(pore_int) );
    // SPI
    tassic_pads_di  i_pad3  ( .pad(pad3),  .di(pad3_di),  .cfg(pad3_cfg),  .pore(pore_int) );
    tassic_pads_do  i_pad4  ( .pad(pad4),  .di(pad4_di),  .cfg(pad4_cfg),  .pore(pore_int) );
    tassic_pads_di  i_pad5  ( .pad(pad5),  .di(pad5_di),  .cfg(pad5_cfg),  .pore(pore_int) );
    tassic_pads_di  i_pad6  ( .pad(pad6),  .di(pad6_di),  .cfg(pad6_cfg),  .pore(pore_int) );
    // EXT XLK
    tassic_pads_di  i_pad7  ( .pad(pad7),  .di(pad7_di),  .cfg(pad7_cfg),  .pore(pore_int) );
    tassic_pads_di  i_pad8  ( .pad(pad8),  .di(pad8_di),  .cfg(pad8_cfg),  .pore(pore_int) );
    // TPDI
    tassic_pads_do  i_pad12 ( .pad(pad12), .di(pad12_di), .cfg(pad12_cfg), .pore(pore_int)  );
    tassic_pads_di  i_pad13 ( .pad(pad13), .di(pad13_di), .cfg(pad13_cfg), .pore(pore_int)  );

    ////////////////////////////////////////////////////////////////////////////////////////////////
    // *** DEVIATION FROM ORIGINAL RTL DESIGN ***
    /* Original:
    tassic_pads_dio i_pad14 ( .pad(pad14), .di(pad14_di), .cfg(pad14_cfg), .pore(pore_int)  );
    tassic_pads_dio i_pad15 ( .pad(pad15), .di(pad15_di), .cfg(pad15_cfg), .pore(pore_int)  );
    tassic_pads_dio i_pad16 ( .pad(pad16), .di(pad16_di), .cfg(pad16_cfg), .pore(pore_int)  );
    tassic_pads_dio i_pad17 ( .pad(pad17), .di(pad17_di), .cfg(pad17_cfg), .pore(pore_int)  );
    */
    // TPDI_DIO input
    tassic_pads_di  i_pad14 ( .pad(pad14_in), .di(pad14_di), .cfg(pad14_cfg), .pore(pore_int)  );
    tassic_pads_di  i_pad15 ( .pad(pad15_in), .di(pad15_di), .cfg(pad15_cfg), .pore(pore_int)  );
    tassic_pads_di  i_pad16 ( .pad(pad16_in), .di(pad16_di), .cfg(pad16_cfg), .pore(pore_int)  );
    tassic_pads_di  i_pad17 ( .pad(pad17_in), .di(pad17_di), .cfg(pad17_cfg), .pore(pore_int)  );
    // TPDI_DIO output
    tassic_pads_do  o_pad14 ( .pad(pad14_out), .di(pad14_di), .cfg(pad14_cfg), .pore(pore_int)  );
    tassic_pads_do  o_pad15 ( .pad(pad15_out), .di(pad15_di), .cfg(pad15_cfg), .pore(pore_int)  );
    tassic_pads_do  o_pad16 ( .pad(pad16_out), .di(pad16_di), .cfg(pad16_cfg), .pore(pore_int)  );
    tassic_pads_do  o_pad17 ( .pad(pad17_out), .di(pad17_di), .cfg(pad17_cfg), .pore(pore_int)  );
    ////////////////////////////////////////////////////////////////////////////////////////////////

    // TPDI CSN
    tassic_pads_di  i_pad18 ( .pad(pad18), .di(pad18_di), .cfg(pad18_cfg), .pore(pore_int)  );
    // GPO
    tassic_pads_do  i_pad19 ( .pad(pad19), .di(pad19_di), .cfg(pad19_cfg), .pore(pore_int)  );
    tassic_pads_do  i_pad20 ( .pad(pad20), .di(pad20_di), .cfg(pad20_cfg), .pore(pore_int)  );
    tassic_pads_do  i_pad21 ( .pad(pad21), .di(pad21_di), .cfg(pad21_cfg), .pore(pore_int)  );
    tassic_pads_do  i_pad22 ( .pad(pad22), .di(pad22_di), .cfg(pad22_cfg), .pore(pore_int)  );
    tassic_pads_do  i_pad23 ( .pad(pad23), .di(pad23_di), .cfg(pad23_cfg), .pore(pore_int)  );
    // Test Mode
    tassic_pads_di  i_pad24 ( .pad(pad24), .di(pad24_di), .cfg(pad24_cfg), .pore(pore_int)  );


    // Analog test pad for bedrock PM
    tassic_pads_ana i_pad11_tpm(.sig_250ohm(), .sig_50ohm(),.sig_0ohm(pm_ana_test) );


    // IPOC power on control pad
    tassic_pads_pore i_pore (pore_int);

    // No 3v3 domain on FPGA connect directly!
    assign pad6_3v3 = pad6;


endmodule
