/**************************************************************************************************
* TASSIC top  - Configuration package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package tassic_pkg;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PADS
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // pad_cfg indices
    // 8                             0
    // IDDQ PU PD SMT IE DR1 DR0 OE DO
    localparam int                  C_PAD_IDDQ              = 8;
    localparam int                  C_PAD_PU                = 7;
    localparam int                  C_PAD_PD                = 6;
    localparam int                  C_PAD_SMT               = 5;
    localparam int                  C_PAD_IE                = 4;
    localparam int                  C_PAD_DR1               = 3;
    localparam int                  C_PAD_DR0               = 2;
    localparam int                  C_PAD_OE                = 1;
    localparam int                  C_PAD_DO                = 0;

    localparam int                  C_PAD_CFG_BITS          = 9;

    // Drive strength configuration
    localparam logic [1:0]          C_TASSIC_PAD_DS_4_P_5   = 2'b00;
    localparam logic [1:0]          C_TASSIC_PAD_DS_9_P_0   = 2'b01;
    localparam logic [1:0]          C_TASSIC_PAD_DS_13_P_5  = 2'b10;
    localparam logic [1:0]          C_TASSIC_PAD_DS_18_P_0  = 2'b11;

    // Enable / Disable of Smitt Trigger in Scan mode for all pads
    localparam logic                C_TASSIC_PAD_SMT_SCAN   = 1'b1;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Lock value for test buses
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [31:0]         C_LOCK_KEY              = `TS_G_LOCK_KEY_DEFINE;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bedrock parameters
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int                  C_PCLK_CLK_SYNC         = 1;
    localparam int                  C_SCAN_ENA              = 1;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flash Subsystem parameters
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int                  C_FSS_NUM_DMIS          = 2;

    localparam logic [1023:0]       C_FSS_DMI_RIGHTS[2]     = {

        // Rights for KDB -> FSS DMI interface
        // KDB access only for ECC Keys
        {
            // Slot:            896         -       1023
            // Address:         0x70000     -       0x7FFFF     - Not Authorized
            // Slot:            800         -       895
            // Address:         0x64000     -       0x6FFFF     - Authorized
            // Slot:            768         -       799
            // Address:         0x60000     -       0x63FFF     - Not Authorized
            256'h00000000000000000000000000000000FFFFFFFFFFFFFFFFFFFFFFFF00000000,

            // Slot:            512         -       767
            // Address:         0x40000     -       0x5FFFF     - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Slot:            256         -       511
            // Address:         0x20000     -       0x3FFFF     - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Slot:            0           -       255
            // Address:         0x00000     -       0x1FFFF     - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000
        },

        // Rights for MACANDD -> FSS DMI Interface
        // MACANDD Accesses only its dedicated slots
        {
            // Slot:            896         -       1023
            // Address:         0x70000     -       0x7FFFF     - Authorized
            // Slot:            768         -       896
            // Address:         0x60000     -       0x6FFFF     - Not Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF00000000000000000000000000000000,

            // Slot:            512         -       767
            // Address:         0x40000     -       0x5FFFF     - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Slot:            256         -       511
            // Address:         0x20000     -       0x3FFFF     - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Slot:            0           -       255
            // Address:         0x00000     -       0x1FFFF     - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000
        }
    };

    localparam logic [1023:0]       C_FSS_DMI_ENCRYPT[2]    = {
        // Rights for KDB -> FSS DMI interface
        // KDB access only for ECC Keys
        // Encrypted
        {
            // Slot:            896         -       1023
            // Address:         0x70000     -       0x7FFFF     - Not Encrypted (don't care)
            // Slot:            800         -       895
            // Address:         0x64000     -       0x6FFFF     - Encrypted
            // Slot:            768         -       799
            // Address:         0x60000     -       0x63FFF     - Not Encrypted (don't care)
            256'h00000000000000000000000000000000FFFFFFFFFFFFFFFFFFFFFFFF00000000,
            // Slot:            512         -       767
            // Address:         0x40000     -       0x5FFFF     - Not Encrypted (don't care)
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Slot:            256         -       511
            // Address:         0x20000     -       0x3FFFF     - Not Encrypted (don't care)
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Slot:            0           -       255
            // Address:         0x00000     -       0x1FFFF     - Not Encrypted (don't care)
            256'h0000000000000000000000000000000000000000000000000000000000000000
        },

        // Rights for MACANDD -> FSS DMI Interface
        // MACANDD Accesses only its dedicated slots
        // NOT Encrypted
        {
            // Slot:            768         -       1023
            // Address:         0x60000     -       0x7FFFF     - Not Encrypted (don't care)
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Slot:            512         -       767
            // Address:         0x40000     -       0x5FFFF     - Not Encrypted (don't care)
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Slot:            256         -       511
            // Address:         0x20000     -       0x3FFFF     - Not Encrypted (don't care)
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Slot:            0           -       255
            // Address:         0x00000     -       0x1FFFF     - Not Encrypted (don't care)
            256'h0000000000000000000000000000000000000000000000000000000000000000
        }
    };

    localparam logic [1023:0]       C_FSS_AHB_RIGHTS        = {

        // Rights for AHB -> interface
        // Access to everything BUT MACANDD data and ECC Keys

        // Slot:            768         -       1023
        // Address:         0x60000     -       0x7FFFF     - Not Authorized
        256'h000000000000000000000000000000000000000000000000FFFFFFFFFFFFFFFF,

        // Slot:            704         -       767
        // Address:         0x67000     -       0x5FFFF     - Not Authorized
        // Slot:            512         -       703
        // Address:         0x40000     -       0x66FFF     - Authorized
        256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

        // Slot:            256         -       511
        // Address:         0x20000     -       0x3FFFF     - Authorized
        256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

        // Slot:            0           -       255
        // Address:         0x00000     -       0x1FFFF     - Authorized
        256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
    };

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // OTP subsystem parameters
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam int                  C_OTP_NUM_DMIS = 2;

    localparam logic [2047:0]       C_OTP_DMI_RIGHTS[2] = {

        // Rights for KDB -> OTP port
        // Access everything between 0x1900 and 0x1FBC
        // This-way there is reserve for another key types that could be read via KDB DMI
        {
            // Address:     0x1FC0      -      0x1FFF       - Not Authorized
            16'h0000,

            // Address:     0x1D00      -      0x1FBF       - Authorized
            176'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x1900      -      0x1CFF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x1800      -      0x18FF       - Not Authorized
            64'h0000000000000000,

            // Address:     0x1400      -      0x17FF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:     0x1000      -      0x13FF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,


            // Address:     0x0C00      -       0xFFF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:     0x0800      -       0xBFF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:     0x0400      -       0x7FF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:     0x0000      -       0x3FF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000
        },

        // Rights for Security Center -> OTP port
        // Access only first and last word -> Needed for life-cycle readout.
        {
            // Address:     0x1FFC      -      0x1FFF       - Authorized
            1'b1,

            // Address:     0x1C00      -      0x1FFB       - Not Authorized
            255'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:     0x1800      -      0x1BFF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:     0x1400      -      0x17FF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:     0x1000      -      0x13FF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,


            // Address:     0x0C00      -       0xFFF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:     0x0800      -       0xBFF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:     0x0400      -       0x7FF       - Not Authorized
            256'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:        0x4      -       0x3FC       - Not Authorized
            255'h0000000000000000000000000000000000000000000000000000000000000000,

            // Address:        0x0      -         0x3       - Authorized
            1'b1
        }
    };

    // Rights for AHB OTP port
    // Access everything apart from:
    //  - first word
    //  - last word
    //  - 0x1C00 - 0x1FFFF
    localparam logic [2047:0]       C_OTP_AHB_RIGHTS = {
            // Address:     0x1D00      -      0x1FFF       - Not Authorized
            // Address:     0x1C00      -      0x1CFC       - Authorized
            256'h000000000000000000000000000000000000000000000000FFFFFFFFFFFFFFFF,

            // Address:     0x1800      -      0x1BFF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x1400      -      0x17FF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x1000      -      0x13FF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x0C00      -       0xFFF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x0800      -       0xBFF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x0400      -       0x7FF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x004      -        0x3FC         - Authorized
            255'h7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x000      -        0x003         - Not Authorized
            1'b0
    };


endpackage
