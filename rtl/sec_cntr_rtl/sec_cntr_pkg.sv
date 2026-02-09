/**************************************************************************************************
* Security Center Package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package sec_cntr_pkg;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Life-cycle logic
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [31:0]  C_LC_PR_STEP_0                 = 32'hDEADBEEF;
    localparam logic [31:0]  C_LC_PR_STEP_1                 = 32'hCAFE4FEE;
    localparam logic [31:0]  C_LC_PR_STEP_2                 = 32'h00BA0BAB;

    localparam logic [3:0]  C_PUF_LOCK                      = 4'b1001;

    localparam logic [3:0]  C_DMI_OPCODE_WRITE              = 4'h0;
    localparam logic [3:0]  C_DMI_OPCODE_READ               = 4'h1;
    localparam logic [3:0]  C_DMI_OPCODE_PROGRAM            = 4'h2;

    localparam logic [7:0]  LC_STATE_VIRGIN                 = 8'hAA;
    localparam logic [7:0]  LC_STATE_PROVISIONED            = 8'h55;

    localparam logic [7:0]  EFUSE_T_RPW                     = 10  - 1;
    localparam logic [7:0]  EFUSE_T_RC_MINUS_RPW            = 10  - 1;
    localparam logic [13:0] EFUSE_T_ESP                     = 100 - 1;
    localparam logic [13:0] EFUSE_T_PPW                     = 500 - 1;
    localparam logic [13:0] EFUSE_T_PI                      = 100 - 1;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Alarm logic
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Number of alarm channels
    localparam int          C_NUM_ALARM_CHANNELS            = 35;

    // Alarm channels
    localparam int          C_ALM_CHN_PTRNG0_ALARM_RED      =  0;
    localparam int          C_ALM_CHN_PTRNG0_ALARM          =  1;
    localparam int          C_ALM_CHN_PTRNG1_ALARM_RED      =  2;
    localparam int          C_ALM_CHN_PTRNG1_ALARM          =  3;
    localparam int          C_ALM_CHN_SC_ALARM              =  4;
    localparam int          C_ALM_CHN_SHIELD_ALARM_RED      =  5;
    localparam int          C_ALM_CHN_SHIELD_ALARM          =  6;
    localparam int          C_ALM_CHN_MON_VCC_LOW           =  7;
    localparam int          C_ALM_CHN_MON_VCC_LOW_N         =  8;
    localparam int          C_ALM_CHN_MON_VCC_HIGH          =  9;
    localparam int          C_ALM_CHN_MON_VCC_HIGH_N        = 10;
    localparam int          C_ALM_CHN_GD_VCC_NEG            = 11;
    localparam int          C_ALM_CHN_GD_VCC_NEG_N          = 12;
    localparam int          C_ALM_CHN_GD_VCC_POS            = 13;
    localparam int          C_ALM_CHN_GD_VCC_POS_N          = 14;
    localparam int          C_ALM_CHN_TS_HIGH               = 15;
    localparam int          C_ALM_CHN_TS_HIGH_N             = 16;
    localparam int          C_ALM_CHN_TS_LOW                = 17;
    localparam int          C_ALM_CHN_TS_LOW_N              = 18;
    localparam int          C_ALM_CHN_LD                    = 19;
    localparam int          C_ALM_CHN_EMPD                  = 20;
    localparam int          C_ALM_CHN_CPU_MINOR             = 21;
    localparam int          C_ALM_CHN_CPU_MAJOR_INT         = 22;
    localparam int          C_ALM_CHN_CPU_MAJOR_BUS         = 23;
    localparam int          C_ALM_CHN_CPU_DOUBLE_FAULT      = 24;
    localparam int          C_ALM_CHN_MACANDD_BIT_FLIP      = 25;
    localparam int          C_ALM_CHN_SCB_BIT_FLIP          = 26;
    localparam int          C_ALM_CHN_CPB_BIT_FLIP          = 27;
    localparam int          C_ALM_CHN_SPECT_BIT_FLIP        = 28;
    localparam int          C_ALM_CHN_FSS_BIT_FLIP          = 29;
    localparam int          C_ALM_CHN_EDB_BIT_FLIP          = 30;
    localparam int          C_ALM_CHN_KDB_BIT_FLIP          = 31;
    localparam int          C_ALM_CHN_OTP_BIT_FLIP          = 32;
    localparam int          C_ALM_CHN_SOCCTRL_BIT_FLIP      = 33;
    localparam int          C_ALM_CHN_LC_CTRL               = 34;


    // Polarity of channels -> Invert if alarm is active low
    localparam logic [C_NUM_ALARM_CHANNELS-1:0]  C_ALM_CHNS_POLARITY = '{
                                                            1'b0,  // C_ALM_CHN_LC_CTRL
                                                            1'b0,  // C_ALM_CHN_SOCCTRL_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_OTP_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_KDB_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_EDB_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_FSS_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_SPECT_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_CPB_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_SCB_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_MACANDD_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_CPU_DOUBLE_FAULT
                                                            1'b0,  // C_ALM_CHN_CPU_MAJOR_BUS
                                                            1'b0,  // C_ALM_CHN_CPU_MAJOR_INT
                                                            1'b0,  // C_ALM_CHN_CPU_MINOR
                                                            1'b0,  // C_ALM_CHN_EMPD
                                                            1'b0,  // C_ALM_CHN_LD
                                                            1'b1,  // C_ALM_CHN_TS_LOW_N
                                                            1'b0,  // C_ALM_CHN_TS_LOW
                                                            1'b1,  // C_ALM_CHN_TS_HIGH_N
                                                            1'b0,  // C_ALM_CHN_TS_HIGH
                                                            1'b1,  // C_ALM_CHN_GD_VCC_POS_N
                                                            1'b0,  // C_ALM_CHN_GD_VCC_POS
                                                            1'b1,  // C_ALM_CHN_GD_VCC_NEG_N
                                                            1'b0,  // C_ALM_CHN_GD_VCC_NEG
                                                            1'b1,  // C_ALM_CHN_MON_VCC_HIGH_N
                                                            1'b0,  // C_ALM_CHN_MON_VCC_HIGH
                                                            1'b1,  // C_ALM_CHN_MON_VCC_LOW_N
                                                            1'b0,  // C_ALM_CHN_MON_VCC_LOW
                                                            1'b0,  // C_ALM_CHN_SHIELD_ALARM
                                                            1'b0,  // C_ALM_CHN_SHIELD_ALARM_RED
                                                            1'b0,  // C_ALM_CHN_SC_ALARM
                                                            1'b0,  // C_ALM_CHN_PTRNG1_ALARM
                                                            1'b0,  // C_ALM_CHN_PTRNG1_ALARM_RED
                                                            1'b0,  // C_ALM_CHN_PTRNG0_ALARM
                                                            1'b0   // C_ALM_CHN_PTRNG0_ALARM_RED
    };

    // Synchronicity of channels -> Set to 1 if alarm is asynchronous
    localparam logic [C_NUM_ALARM_CHANNELS-1:0]  C_ALM_CHNS_ASYNCHRONOUS = '{
                                                            1'b0,  // C_ALM_CHN_LC_CTRL
                                                            1'b0,  // C_ALM_CHN_SOCCTRL_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_OTP_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_KDB_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_EDB_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_FSS_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_SPECT_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_CPB_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_SCB_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_MACANDD_BIT_FLIP
                                                            1'b0,  // C_ALM_CHN_CPU_DOUBLE_FAULT
                                                            1'b0,  // C_ALM_CHN_CPU_MAJOR_BUS
                                                            1'b0,  // C_ALM_CHN_CPU_MAJOR_INT
                                                            1'b0,  // C_ALM_CHN_CPU_MINOR
                                                            1'b1,  // C_ALM_CHN_EMPD
                                                            1'b1,  // C_ALM_CHN_LD
                                                            1'b1,  // C_ALM_CHN_TS_LOW_N
                                                            1'b1,  // C_ALM_CHN_TS_LOW
                                                            1'b1,  // C_ALM_CHN_TS_HIGH_N
                                                            1'b1,  // C_ALM_CHN_TS_HIGH
                                                            1'b1,  // C_ALM_CHN_GD_VCC_POS_N
                                                            1'b1,  // C_ALM_CHN_GD_VCC_POS
                                                            1'b1,  // C_ALM_CHN_GD_VCC_NEG_N
                                                            1'b1,  // C_ALM_CHN_GD_VCC_NEG
                                                            1'b1,  // C_ALM_CHN_MON_VCC_HIGH_N
                                                            1'b1,  // C_ALM_CHN_MON_VCC_HIGH
                                                            1'b1,  // C_ALM_CHN_MON_VCC_LOW_N
                                                            1'b1,  // C_ALM_CHN_MON_VCC_LOW
                                                            1'b1,  // C_ALM_CHN_SHIELD_ALARM
                                                            1'b0,  // C_ALM_CHN_SHIELD_ALARM_RED
                                                            1'b1,  // C_ALM_CHN_SC_ALARM
                                                            1'b0,  // C_ALM_CHN_PTRNG1_ALARM
                                                            1'b0,  // C_ALM_CHN_PTRNG1_ALARM_RED
                                                            1'b0,  // C_ALM_CHN_PTRNG0_ALARM
                                                            1'b0   // C_ALM_CHN_PTRNG0_ALARM_RED
    };

endpackage