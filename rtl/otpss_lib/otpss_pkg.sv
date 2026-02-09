package otpss_pkg;

    localparam logic [15:0] OTPSS_ID_CODE = 16'h0150;

    typedef struct {
        logic [7:0] pwi     ;
        logic [7:0] pw      ;
        logic [7:0] ppr     ;
        logic [7:0] pps     ;
        logic [7:0] pph     ;
        logic [7:0] pch     ;
        logic [7:0] cs      ;
        logic [7:0] csp     ;
        logic [7:0] ah      ;
        logic [7:0] cd      ;
        logic [7:0] kh      ;
        logic [7:0] cyc     ;
        logic [7:0] sas     ;
        logic [7:0] ash     ;
        logic [7:0] pens    ;
    } t_omm_timing;

    typedef struct {
        logic [ 7:0]    timing_10ns ;
        logic [15:0]    timing_1us  ;
    } t_timing_course;

    typedef logic[10:0][3:0] t_scram;

    typedef struct {
        logic        SIG1   ;
        logic        SIG2   ;
        logic        SIG3   ;
        logic        SIG4   ;
        logic        SIG5   ;
        logic        SIG6   ;
        logic        SIG7   ;
        logic [ 5:0] SIG8   ;
        logic [ 3:0] SIG9   ;
    } t_omm_sigs;

    typedef struct {
        logic        SIG1   ;
        logic        SIG2   ;
        logic        SIG3   ;
        logic        SIG4   ;
        logic        SIG5   ;
        logic        SIG6   ;
        logic        SIG7   ;
        logic        SIG8   ;
        logic        SIG9   ;
        logic        SIG10  ;
    } t_omm_sigs_set;

    typedef struct {
        logic        SIG1   ;
        logic        SIG2   ;
        logic        SIG3   ;
        logic        SIG4   ;
        logic        SIG5   ;
        logic        SIG6   ;
    } t_omm_sigs_clr;

    localparam int unsigned     C_PAIO_MAX          = 37        ;
    localparam logic [3:0]      C_OMM_PTM_WRITE     = 4'b0010   ;
    localparam int              C_OMM_AW            = 11        ; // OMM Address Width

    typedef enum logic [1:0] {
        AHB_R               ,
        AHB_W               ,
        DMI                 ,
        NONE
    } t_master_sel;

    localparam logic [3:0] C_DMI_WRITE                  = 5'h0;
    localparam logic [3:0] C_DMI_RD                     = 5'h1;
    localparam logic [3:0] C_DMI_PROG                   = 5'h2;

    localparam logic [2:0] OTPSS_DISABLED               = 3'h0;
    localparam logic [2:0] OTPSS_IDLE                   = 3'h1;
    localparam logic [2:0] OTPSS_READ_READY             = 3'h2;
    localparam logic [2:0] OTPSS_READ_IN_PROGRESS       = 3'h3;
    localparam logic [2:0] OTPSS_PROGRAM_IN_PROGRESS    = 3'h4;
    localparam logic [2:0] OTPSS_DEEP_STANDBY           = 3'h5;

    localparam logic [13:0] C_RM_ADDR_LOW               = 14'h2000;
    localparam logic [13:0] C_RM_ADDR_HIGH              = 14'h204F;
    localparam int          C_RM_ADDR_WIDTH             = 7;

    localparam logic [13:0] C_MCTRL_ADDR_LOW            = 14'h0000;
    localparam logic [13:0] C_MCTRL_ADDR_HIGH           = 14'h1FFF;
    localparam int          C_MCTRL_ADDR_WIDTH          = 13;

    localparam int          C_TCEL                      = 20; // Tcel timing (200 ns)

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Default parameter value
    ///////////////////////////////////////////////////////////////////////////////////////////
    localparam int            C_NUM_DMIS = 2;

    localparam logic [2047:0] C_DMI_RIGHTS[C_NUM_DMIS] = '{
        // Rights for KDB -> OTP port
        // Access everything between 0x1900 and 0x1FBC
        // This-way there is reserve for another key types that could be read via KDB DMI
        {
            // Address:     0x1FC0      -      0x1FFF       - Authorized
            16'hFFFF,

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
    localparam logic [2047:0] C_AHB_RIGHTS             = {
            // Address:     0x1C80      -      0x1FFF       - Not Authorized
            // Address:     0x1C00      -      0x1C7C       - Authorized
            256'h000000000000000000000000000000000000000000000000FFFFFFFFFFFFFFFF,

            // Address:     0x1800      -      0x1BFF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x1400      -      0x17FF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x1000      -      0x13FF       - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x0C00      -      0xFFF        - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x0800      -      0xBFF        - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x0400      -      0x7FF        - Authorized
            256'hFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x004      -       0x3FC        - Authorized
            255'h7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF,

            // Address:     0x000      -       0x003        - Not Authorized
            1'b0
    };
    localparam logic [  31:0] C_LOCK_KEY = 32'hABCD_ABCD;


endpackage