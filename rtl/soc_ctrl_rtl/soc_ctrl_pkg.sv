/**************************************************************************************************
* SoC controller Package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package soc_ctrl_pkg;

    // BLOCK_ID[ID_CODE]
    localparam logic [15:0] C_SCTRL_ID_CODE                = 16'h0300;

    // CLK_EN and CLK_SRC indices
    localparam int          C_SCTRL_BUS_CLK_BIT            = 0;
    localparam int          C_SCTRL_CPU_CLK_BIT            = 1;
    localparam int          C_SCTRL_MEM_CLK_BIT            = 2;
    localparam int          C_SCTRL_PER_CLK_BIT            = 3;
    localparam int          C_SCTRL_MBIST_CLK_BIT          = 4;
    localparam int          C_SCTRL_TPDI_CLK_BIT           = 5;
    localparam int          C_SCTRL_SS_CLK_BIT             = 6;
    localparam int          C_SCTRL_MAD_CLK_BIT            = 7;
    localparam int          C_SCTRL_SPECT_CLK_BIT          = 8;
    localparam int          C_SCTRL_FSS_CLK_BIT            = 9;
    localparam int          C_SCTRL_SECCNTR_CLK_BIT        = 10;
    localparam int          C_SCTRL_OTP_CLK_BIT            = 11;
    localparam int          C_SCTRL_KDB_CLK_BIT            = 12;
    localparam int          C_SCTRL_EDB_CLK_BIT            = 13;
    localparam int          C_SCTRL_SCB_CLK_BIT            = 14;
    localparam int          C_SCTRL_CPB_CLK_BIT            = 15;
    localparam int          C_SCTRL_SHIELD_CLK_BIT         = 16;
    localparam int          C_SCTRL_PUF_CLK_BIT            = 17;
    localparam int          C_SCTRL_TRNG1_CLK_BIT          = 18;
    localparam int          C_SCTRL_TRNG2_CLK_BIT          = 19;
    localparam int          C_SCTRL_SCS_CLK_BIT            = 20;
    localparam int          C_SCTRL_EM_CLK_BIT             = 21;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // CLK_EN and CLK_SRC registers
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Number of active bits in CLK_EN register
    localparam int          C_SCTRL_CLK_EN_BITS            = 22;

    // Default value of "CLK_EN" register
    // must be held separately since register is external in generated register map
    localparam logic [C_SCTRL_CLK_EN_BITS-1:0]  C_SCTRL_CLK_EN_RST_VAL = '{
                                                1'b0,           // C_SCTRL_EM_CLK_BIT
                                                1'b0,           // C_SCTRL_SCS_CLK_BIT
                                                1'b0,           // C_SCTRL_TRNG2_CLK_BIT
                                                1'b0,           // C_SCTRL_TRNG1_CLK_BIT
                                                1'b0,           // C_SCTRL_PUF_CLK_BIT
                                                1'b1,           // C_SCTRL_SHIELD_CLK_BIT
                                                1'b0,           // C_SCTRL_CPB_CLK_BIT
                                                1'b0,           // C_SCTRL_SCB_CLK_BIT
                                                1'b0,           // C_SCTRL_EDB_CLK_BIT
                                                1'b0,           // C_SCTRL_KDB_CLK_BIT
                                                1'b1,           // C_SCTRL_OTP_CLK_BIT
                                                1'b1,           // C_SCTRL_SECCNTR_CLK_BIT
                                                1'b0,           // C_SCTRL_FSS_CLK_BIT
                                                1'b0,           // C_SCTRL_SPECT_CLK_BIT
                                                1'b0,           // C_SCTRL_MAD_CLK_BIT
                                                1'b0,           // C_SCTRL_SS_CLK_BIT
                                                1'b1,           // C_SCTRL_TPDI_CLK_BIT
                                                1'b0,           // C_SCTRL_MBIST_CLK_BIT
                                                1'b1,           // C_SCTRL_PER_CLK_BIT
                                                1'b1,           // C_SCTRL_MEM_CLK_BIT
                                                1'b1,           // C_SCTRL_CPU_CLK_BIT
                                                1'b1            // C_SCTRL_BUS_CLK_BIT
    };

    // Bits in CLK_SRC register that shall be implemented.
    localparam logic [C_SCTRL_CLK_EN_BITS-1:0]  C_SCTRL_CLK_SRC_MASK = '{
                                                1'b0,           // C_SCTRL_EM_CLK_BIT
                                                1'b0,           // C_SCTRL_SCS_CLK_BIT
                                                1'b0,           // C_SCTRL_TRNG2_CLK_BIT
                                                1'b0,           // C_SCTRL_TRNG1_CLK_BIT
                                                1'b0,           // C_SCTRL_PUF_CLK_BIT
                                                1'b0,           // C_SCTRL_SHIELD_CLK_BIT
                                                1'b1,           // C_SCTRL_CPB_CLK_BIT
                                                1'b1,           // C_SCTRL_SCB_CLK_BIT
                                                1'b1,           // C_SCTRL_EDB_CLK_BIT
                                                1'b1,           // C_SCTRL_KDB_CLK_BIT
                                                1'b0,           // C_SCTRL_OTP_CLK_BIT
                                                1'b0,           // C_SCTRL_SECCNTR_CLK_BIT
                                                1'b1,           // C_SCTRL_FSS_CLK_BIT
                                                1'b1,           // C_SCTRL_SPECT_CLK_BIT
                                                1'b1,           // C_SCTRL_MAD_CLK_BIT
                                                1'b0,           // C_SCTRL_SS_CLK_BIT
                                                1'b0,           // C_SCTRL_TPDI_CLK_BIT
                                                1'b0,           // C_SCTRL_MBIST_CLK_BIT
                                                1'b0,           // C_SCTRL_PER_CLK_BIT
                                                1'b0,           // C_SCTRL_MEM_CLK_BIT
                                                1'b0,           // C_SCTRL_CPU_CLK_BIT
                                                1'b0            // C_SCTRL_BUS_CLK_BIT
    };


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // UTRESET register
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Number of active bits in UTRESET register
    localparam int C_SCTRL_UTRESET_BITS         = 18;

    localparam int C_SCTRL_CPUSSRST_BIT         = 0;
    localparam int C_SCTRL_MBISTRST_BIT         = 1;
    localparam int C_SCTRL_TPDIRST_BIT          = 2;
    localparam int C_SCTRL_SSRST_BIT            = 3;
    localparam int C_SCTRL_MADRST_BIT           = 4;
    localparam int C_SCTRL_SPECTRST_BIT         = 5;
    localparam int C_SCTRL_FSSRST_BIT           = 6;
    localparam int C_SCTRL_SECCNTRRST_BIT       = 7;
    localparam int C_SCTRL_OTPRST_BIT           = 8;
    localparam int C_SCTRL_KDBRST_BIT           = 9;
    localparam int C_SCTRL_EDBRST_BIT           = 10;
    localparam int C_SCTRL_SCBRST_BIT           = 11;
    localparam int C_SCTRL_CPBRST_BIT           = 12;
    localparam int C_SCTRL_SHLDRST_BIT          = 13;
    localparam int C_SCTRL_PUFRST_BIT           = 14;
    localparam int C_SCTRL_TRGN1RST_BIT         = 15;
    localparam int C_SCTRL_TRGN2RST_BIT         = 16;
    localparam int C_SCTRL_SCS2RST_BIT          = 17;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock channels
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Number of different clock channels
    localparam int C_SCTRL_CLOCK_CHANNEL_CNT    = 29;

    localparam int C_CK_CHNL_BUS                = 0;
    localparam int C_CK_CHNL_CPU                = 1;
    localparam int C_CK_CHNL_MEM                = 2;
    localparam int C_CK_CHNL_PER                = 3;
    localparam int C_CK_CHNL_TPDI               = 4;
    localparam int C_CK_CHNL_SS                 = 5;
    localparam int C_CK_CHNL_MAD_STEALED        = 6;
    localparam int C_CK_CHNL_MAD                = 7;

    localparam int C_CK_CHNL_SPECT_STEALED      = 8;
    localparam int C_CK_CHNL_SPECT              = 9;

    localparam int C_CK_CHNL_CPB_STEALED        = 10;
    localparam int C_CK_CHNL_CPB                = 11;

    localparam int C_CK_CHNL_SCB_STEALED        = 12;
    localparam int C_CK_CHNL_SCB                = 13;

    localparam int C_CK_CHNL_SCNT               = 14;

    localparam int C_CK_CHNL_MBIST              = 15;

    localparam int C_CK_CHNL_FSS_STEALED        = 16;
    localparam int C_CK_CHNL_FSS                = 17;

    localparam int C_CK_CHNL_OTP                = 18;

    localparam int C_CK_CHNL_KDB_STEALED        = 19;
    localparam int C_CK_CHNL_KDB                = 20;

    localparam int C_CK_CHNL_EDB_STEALED        = 21;
    localparam int C_CK_CHNL_EDB                = 22;

    localparam int C_CK_CHNL_SHIELD             = 23;
    localparam int C_CK_CHNL_PUF                = 24;
    localparam int C_CK_CHNL_TRNG_1             = 25;
    localparam int C_CK_CHNL_TRNG_2             = 26;
    localparam int C_CK_CHNL_SCS                = 27;

    localparam int C_CK_CHNL_EM                 = 28;

    // Clock Channels that shall have clock stealing implemented
    localparam logic [C_SCTRL_CLOCK_CHANNEL_CNT-1:0]  C_SCTRL_CLOCK_CHANNEL_MASK = '{
                                                1'b0,    // C_CK_CHNL_EM
                                                1'b0,    // C_CK_CHNL_SCS
                                                1'b0,    // C_CK_CHNL_TRNG_2
                                                1'b0,    // C_CK_CHNL_TRNG_1
                                                1'b0,    // C_CK_CHNL_PUF
                                                1'b0,    // C_CK_CHNL_SHIELD
                                                1'b0,    // C_CK_CHNL_EDB
                                                1'b1,    // C_CK_CHNL_EDB_STEALED
                                                1'b0,    // C_CK_CHNL_KDB
                                                1'b1,    // C_CK_CHNL_KDB_STEALED
                                                1'b0,    // C_CK_CHNL_OTP
                                                1'b0,    // C_CK_CHNL_FSS
                                                1'b1,    // C_CK_CHNL_FSS_STEALED
                                                1'b0,    // C_CK_CHNL_MBIST
                                                1'b0,    // C_CK_CHNL_SCNT
                                                1'b0,    // C_CK_CHNL_SCB
                                                1'b1,    // C_CK_CHNL_SCB_STEALED
                                                1'b0,    // C_CK_CHNL_CPB
                                                1'b1,    // C_CK_CHNL_CPB_STEALED
                                                1'b0,    // C_CK_CHNL_SPECT
                                                1'b1,    // C_CK_CHNL_SPECT_STEALED
                                                1'b0,    // C_CK_CHNL_MAD
                                                1'b1,    // C_CK_CHNL_MAD_STEALED
                                                1'b0,    // C_CK_CHNL_SS
                                                1'b0,    // C_CK_CHNL_TPDI
                                                1'b0,    // C_CK_CHNL_PER
                                                1'b0,    // C_CK_CHNL_MEM
                                                1'b0,    // C_CK_CHNL_CPU
                                                1'b0     // C_CK_CHNL_BUS
    };


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // PWR_ENA register
    ///////////////////////////////////////////////////////////////////////////////////////////////

    localparam int C_PWR_ENA_BITS               = 4;

    localparam int C_PWR_ENA_VDD_2V5_BIT        = 0;
    localparam int C_PWR_ENA_VDD_1V7_0_BIT      = 1;
    localparam int C_PWR_ENA_VDD_1V7_1_BIT      = 2;
    localparam int C_PWR_ENA_VREF_1V0_BIT       = 3;

    localparam logic [C_PWR_ENA_BITS-1:0]  C_PWR_ENA_RST_VAL = '{
                                                1'b0,   // C_PWR_ENA_VREF_1V0_BIT
                                                1'b0,   // C_PWR_ENA_VDD_1V7_1_BIT
                                                1'b0,   // C_PWR_ENA_VDD_1V7_0_BIT
                                                1'b1    // C_PWR_ENA_VDD_2V5_BIT
    };

    localparam int C_PWR_WAKE_UP_BIT            = 29;
    localparam int C_PWR_WAKE_UP_CLR_BIT        = 30;
    localparam int C_PWR_PM_ON_CLR_BIT          = 31;

endpackage