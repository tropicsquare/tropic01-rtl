/**************************************************************************************************
* OTP Subsystem Main Controller -- FSM
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module otpss_mctrl_fsm import otpss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys                     ,
        input  logic                    rst                         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OMM Controller Interface (master)
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    o_omm_ctrl_write            ,
        output logic                    o_omm_ctrl_req              ,
        input  logic                    i_omm_ctrl_gnt              ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Operation mode of OTP (from omm controller)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [2:0]              i_opmode                    ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Status
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    o_sts_progd_hwset           ,
        output logic                    o_sts_cmdd_hwset            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Command
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_cmd_dstdby                ,
        input  logic                    i_cmd_wakeup                ,
        input  logic                    i_cmd_rrdydis               ,
        input  logic                    i_cmd_progreq               ,

        output logic                    o_cmd_dstdby_hwclr          ,
        output logic                    o_cmd_wakeup_hwclr          ,
        output logic                    o_cmd_rrdydis_hwclr         ,
        output logic                    o_cmd_progreq_hwclr         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_dmi_req                   ,
        output logic                    o_dmi_gnt                   ,
        input  logic                    i_dmi_last_eq               ,
        input  logic [ 3:0]             i_dmi_opcode                ,
        output logic                    o_dmi_error                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB Read Request
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_ahb_req                   ,
        output logic                    o_ahb_gnt                   ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Authorization
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_dmi_auth                  ,
        input  logic                    i_ahb_auth_r                ,
        input  logic                    i_ahb_auth_w                ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath Contrroll
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    o_ahb_rdata_rst             ,
        output logic                    o_ahb_rdata_ce              ,
        output logic                    o_dmi_wdata_ce              ,
        output logic                    o_dmi_last_ce               ,
        output logic                    o_dmi_rdata_ce              ,
        output logic                    o_dmi_rdata_clr             ,
        output logic                    o_dmi_output_ce             ,
        output t_master_sel             o_master_sel                ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    bit_flip_err
    );

    // Encoding generated with:
    // ot_sparse_encoding.py -d 4 -m 28 -n 10 -s 1979 --language=sv
    // Hamming distance : 4 - 8
    // Hamming weight   : 2 - 8
    typedef enum logic [9:0] {
        S_DISABLED                  =10'b0100111000,
        S_POWER_UP                  =10'b0000000101,
        S_WAIT_ON_IDLE              =10'b1100000110,
        S_IDLE                      =10'b1110110001,
        S_READ_READY                =10'b0001110010,
        S_WAIT_ON_DSTDBY            =10'b1010111100,
        S_DEEP_STANDBY              =10'b0010101010,
        // DMI read request
        S_DMI_READ_OMM_REQ          =10'b1101011001,
        S_DMI_READ_OMM_GNT          =10'b1011001011,
        S_DMI_READ_GNT              =10'b1000111011,
        // AHB read request
        S_AHB_READ_OMM_REQ          =10'b0111000010,
        S_AHB_READ_OMM_GNT          =10'b0011111111,
        S_AHB_READ_GNT              =10'b0101100100,
        S_AHB_READ_NON_RRDY         =10'b1001100111,
        S_AHB_READ_NON_IDLE         =10'b1010000000,
        // DMI write request
        S_DMI_WRITE_REQ_IDLE        =10'b0100001011,
        S_DMI_WRITE_GNT_IDLE        =10'b0011010001,
        S_DMI_WRITE_REQ_RRDY        =10'b0101010111,
        S_DMI_WRITE_GNT_RRDY        =10'b0001001000,
        // DMI prog request
        S_DMI_PROG_OMM_REQ          =10'b1110011111,
        S_DMI_PROG_OMM_GNT          =10'b1111101110,
        S_DMI_PROG_GNT              =10'b1111000101,
        // AHB write/prog request
        S_AHB_PROG_OMM_REQ          =10'b1001010100,
        S_AHB_PROG_OMM_GNT          =10'b0110110110,
        S_AHB_PROG_PROGD_SET_IDLE   =10'b0111011100,
        S_AHB_PROG_PROGD_SET_RRDY   =10'b1100101101,
        // DMI Error
        S_DMI_GNT_ERROR_IDLE        =10'b0000011110,
        S_DMI_GNT_ERROR_RRDY        =10'b0111101001
    } t_fsm_mctrl;

    t_fsm_mctrl             curr_state          ;
    t_fsm_mctrl             next_state          ;
    logic                   state_ce            ;

    always_ff @( posedge clk_sys or posedge rst ) begin : state_reg_proc
        if (rst) begin
            curr_state <= S_DISABLED;
        end
        else if (state_ce) begin
            curr_state <= next_state;
        end
    end

    always_comb begin : fsm_mctrl_next_state_proc
        next_state = curr_state;

        case (curr_state)
            // Implicite after Reset
            S_DISABLED : begin
                next_state = S_POWER_UP;
            end
            S_POWER_UP : begin
                next_state = S_IDLE;
            end
            // Waits until OMM Controller is in IDLE
            S_WAIT_ON_IDLE : begin
                next_state = S_IDLE;
            end
    /**********************************************************************************************
    *   IDLE
    *   Decode write/read/program requests from AHB and DMI
    *
    *   DMI Write   -- Ends back in IDLE mode.
    *   DMI Read    -- If auth is OK, ends in READ READY mode. Else stays in IDLE mode.
    *   DMI Program -- Ends back in IDLE mode.
    *
    *   AHB Read    -- If auth is OK, ends in READ READY mode. Else stays in IDLE mode.
    *   AHB Prog    -- Ends back in IDLE mode.
    **********************************************************************************************/
            S_IDLE : begin
                // First serve DMI
                if (i_dmi_req) begin
                    // If DMI request comes concurrently with Deep Standby request,
                    // first respond with DMI error and go back to IDLE,
                    // then move to Deep Standby
                    if(i_cmd_dstdby) begin
                        next_state = S_DMI_GNT_ERROR_IDLE;
                    end
                    // Write does not need to check DMI auth
                    else if (i_dmi_opcode == C_DMI_WRITE) begin
                        next_state = S_DMI_WRITE_REQ_IDLE;
                    end
                    // Read needs to check DMII auth
                    else if (i_dmi_opcode == C_DMI_RD && i_dmi_auth == 1'b1) begin
                        next_state = S_DMI_READ_OMM_REQ;
                    end
                    // Program needs to check DMI auth
                    else if (i_dmi_opcode == C_DMI_PROG  && i_dmi_auth == 1'b1 && i_dmi_last_eq) begin
                        next_state = S_DMI_PROG_OMM_REQ;
                    end
                    // If opcode is not in {WRITE, READ, PROGRAM} or not DMI auth when required
                    // respond with DMI error and go back to IDLE
                    else begin
                        next_state = S_DMI_GNT_ERROR_IDLE;
                    end
                end
                // Second serve AHB read request
                else if (i_ahb_req) begin
                    // If AHB read request comes concurrently with Deep Standby request,
                    // first respond with zeros and go back to IDLE,
                    // then move to Deep Standby
                    if(i_cmd_dstdby) begin
                        next_state = S_AHB_READ_NON_IDLE;
                    end
                    // Check AHB read auth
                    else if (i_ahb_auth_r == 1'b1) begin
                        next_state = S_AHB_READ_OMM_REQ;
                    end
                    // If not auth, respond with zeros, and go back to IDLE
                    else begin
                        next_state = S_AHB_READ_NON_IDLE;
                    end
                end
                // Third serve COMMAND[PROGREQ]
                else if (i_cmd_progreq) begin
                    // If CMD program request comes concurrently with Deep Standby request,
                    // first set STATUS[PROGD] and go back to IDLE,
                    // then move to Deep Standby
                    if(i_cmd_dstdby) begin
                        next_state = S_AHB_PROG_PROGD_SET_IDLE;
                    end
                    // Check auth of PROG_ADDR
                    else if (i_ahb_auth_w == 1'b1) begin
                        next_state = S_AHB_PROG_OMM_REQ;
                    end
                    // If not auth, set STATUS[PROGD] directly
                    else begin
                        next_state = S_AHB_PROG_PROGD_SET_IDLE;
                    end
                end
                else if(i_cmd_dstdby) begin
                    next_state = S_WAIT_ON_DSTDBY;
                end
            end
    /**********************************************************************************************
    *   READ READY
    *   Decode write/read/program requests from AHB and DMI
    *
    *   DMI Write   -- Ends back in READ READY mode.
    *   DMI Read    -- Ends in READ READY mode.
    *   DMI Program -- If auth is OK, ends back in READ READY mode. Ends in IDLE mode.
    *
    *   AHB Read    -- Ends in READ READY mode.
    *   AHB Prog    -- If auth is OK, ends in IDLE mode. Else end back in READ READY mode.
    **********************************************************************************************/
            S_READ_READY : begin
                // First serve DMI
                if (i_dmi_req) begin
                    if (i_dmi_opcode == C_DMI_WRITE) begin
                        next_state = S_DMI_WRITE_REQ_RRDY;
                    end
                    // Read needs to check DMI auth
                    else if (i_dmi_opcode == C_DMI_RD && i_dmi_auth == 1'b1) begin
                        next_state = S_DMI_READ_OMM_REQ;
                    end
                    // Program needs to check DMI auth
                    else if (i_dmi_opcode == C_DMI_PROG  && i_dmi_auth == 1'b1 && i_dmi_last_eq) begin
                        next_state = S_DMI_PROG_OMM_REQ;
                    end
                    // If opcode is not in {WRITE, READ, PROGRAM} or not DMI auth when required
                    // respond with DMI error and go back to READ READY
                    else begin
                        next_state = S_DMI_GNT_ERROR_RRDY;
                    end
                end
                // Second serve AHB read request
                else if (i_ahb_req) begin
                    // Check AHB read auth
                    if (i_ahb_auth_r == 1'b1) begin
                        next_state = S_AHB_READ_OMM_REQ;
                    end
                    // If not auth, respond with zeros, and go back to READ READY
                    else begin
                        next_state = S_AHB_READ_NON_RRDY;
                    end
                end
                // Third serve COMMAND[PROGREQ]
                else if (i_cmd_progreq) begin
                    // Check auth of PROG_ADDR
                    if (i_ahb_auth_w == 1'b1) begin
                        next_state = S_AHB_PROG_OMM_REQ;
                    end
                    // If not auth, set STATUS[PROGD] directly. Go back to READ READY
                    else begin
                        next_state = S_AHB_PROG_PROGD_SET_RRDY;
                    end
                end
                else if (i_cmd_rrdydis) begin
                    next_state = S_WAIT_ON_IDLE;
                end
            end
    /*********************************************************************************************/
            // Waits until OMM Controller is in Deep Standby mode
            S_WAIT_ON_DSTDBY : begin
                next_state = S_DEEP_STANDBY;
            end
            // Deep Standby
            S_DEEP_STANDBY : begin
                next_state = S_WAIT_ON_IDLE;
            end
    /**********************************************************************************************
    *   DMI Read sequence
    **********************************************************************************************/
            // DMI read OMM request
            S_DMI_READ_OMM_REQ : begin
                next_state = S_DMI_READ_OMM_GNT;
            end
            // DMI read OMM grant
            S_DMI_READ_OMM_GNT : begin
                next_state = S_DMI_READ_GNT;
            end
            S_DMI_READ_GNT : begin
                next_state = S_READ_READY;
            end
    /**********************************************************************************************
    *   AHB Read sequence
    **********************************************************************************************/
            // AHB read request
            S_AHB_READ_OMM_REQ : begin
                next_state = S_AHB_READ_OMM_GNT;
            end
            S_AHB_READ_OMM_GNT : begin
                next_state = S_AHB_READ_GNT;
            end
            // AHB read grant
            S_AHB_READ_GNT : begin
                next_state = S_READ_READY;
            end
            // AHB read invalid -> grant and back to Idle
            S_AHB_READ_NON_IDLE : begin
                next_state = S_IDLE;
            end
            // AHB read invalid -> grant and back to Read Ready
            S_AHB_READ_NON_RRDY : begin
                next_state = S_READ_READY;
            end
    /**********************************************************************************************
    *   DMI Write sequence
    **********************************************************************************************/
            // DMI write request -- back to Idle
            S_DMI_WRITE_REQ_IDLE: begin
                next_state = S_DMI_WRITE_GNT_IDLE;
            end
            // DMI write grant -- back to Idle
            S_DMI_WRITE_GNT_IDLE: begin
                next_state = S_IDLE;
            end
            // DMI write reaquest -- back to Read Ready
            S_DMI_WRITE_REQ_RRDY: begin
                next_state = S_DMI_WRITE_GNT_RRDY;
            end
            // DMI write grant -- back to Read Ready
            S_DMI_WRITE_GNT_RRDY: begin
                next_state = S_READ_READY;
            end
    /**********************************************************************************************
    *   DMI Program sequence
    **********************************************************************************************/
            // DMI prog request
            S_DMI_PROG_OMM_REQ : begin
                next_state = S_DMI_PROG_OMM_GNT;
            end
            // DMI prog grant from OMM
            S_DMI_PROG_OMM_GNT : begin
                next_state = S_DMI_PROG_GNT;
            end
            // DMI prog grant for DMI master
            S_DMI_PROG_GNT : begin
                next_state = S_IDLE;
            end
    /**********************************************************************************************
    *   AHB Program sequence
    **********************************************************************************************/
            // AHB prog request
            S_AHB_PROG_OMM_REQ : begin
                next_state = S_AHB_PROG_OMM_GNT;
            end
            // AHB prog grant from OMM
            S_AHB_PROG_OMM_GNT : begin
                next_state = S_AHB_PROG_PROGD_SET_IDLE;
            end
            // Set STATUS[PROGD], back to Idle
            S_AHB_PROG_PROGD_SET_IDLE : begin
                next_state = S_IDLE;
            end
            // Set STATUS[PROGD], back to Read Ready (in case of invalid request)
            S_AHB_PROG_PROGD_SET_RRDY : begin
                next_state = S_READ_READY;
            end
    /**********************************************************************************************
    *   DMI Error response
    **********************************************************************************************/
            // DMI Error, back to Idle
            S_DMI_GNT_ERROR_IDLE : begin
                next_state = S_IDLE;
            end
            // DMI Error, back to Read Ready
            S_DMI_GNT_ERROR_RRDY : begin
                next_state = S_READ_READY;
            end
    /*********************************************************************************************/
            default: begin
                next_state = S_IDLE;
            end

        endcase
    end

    always_comb begin : fsm_output_proc
        state_ce                    = 1'b1;

        o_master_sel                = NONE;

        o_omm_ctrl_write            = 1'b0;
        o_omm_ctrl_req              = 1'b0;

        o_dmi_gnt                   = 1'b0;
        o_dmi_error                 = 1'b0;

        o_ahb_gnt                   = 1'b0;

        o_sts_progd_hwset           = 1'b0;
        o_sts_cmdd_hwset            = 1'b0;

        o_cmd_dstdby_hwclr          = 1'b0;
        o_cmd_wakeup_hwclr          = 1'b0;
        o_cmd_rrdydis_hwclr         = 1'b0;
        o_cmd_progreq_hwclr         = 1'b0;

        o_dmi_output_ce             = 1'b1;
        o_dmi_wdata_ce              = 1'b0;
        o_dmi_rdata_ce              = 1'b0;
        o_dmi_rdata_clr             = 1'b0;
        o_dmi_last_ce               = 1'b0;

        o_ahb_rdata_rst             = 1'b0;
        o_ahb_rdata_ce              = 1'b0;

        bit_flip_err                = 1'b0;

        case (curr_state)
            S_DISABLED : begin
                //
            end
            S_POWER_UP : begin
                o_dmi_output_ce         = 1'b0;

                if (i_opmode != OTPSS_IDLE) begin
                    state_ce            = 1'b0;
                end
            end
            S_WAIT_ON_IDLE : begin
                o_dmi_output_ce         = 1'b0;
                o_cmd_rrdydis_hwclr     = 1'b1;
                o_cmd_wakeup_hwclr      = 1'b1;

                if (i_opmode != OTPSS_IDLE) begin
                    state_ce            = 1'b0;
                end
                else begin
                    o_sts_cmdd_hwset    = 1'b1;
                end
            end
            S_IDLE : begin
                //
            end
            S_READ_READY : begin
                //
            end
            S_WAIT_ON_DSTDBY : begin
                o_dmi_output_ce         = 1'b0;
                o_cmd_dstdby_hwclr      = 1'b1;

                if (i_opmode != OTPSS_DEEP_STANDBY) begin
                    state_ce            = 1'b0;
                end
                else begin
                    o_sts_cmdd_hwset    = 1'b1;
                end
            end
            S_DEEP_STANDBY : begin
                o_dmi_output_ce         = 1'b0;
                
                if (!i_cmd_wakeup) begin
                    state_ce            = 1'b0;
                end
            end
    /**********************************************************************************************
    *   DMI Read sequence
    **********************************************************************************************/
            S_DMI_READ_OMM_REQ : begin
                o_master_sel            = DMI;
                o_omm_ctrl_req          = 1'b1;

                if (!i_omm_ctrl_gnt) begin
                    state_ce            = 1'b0;
                end
                else begin
                    o_dmi_rdata_ce      = 1'b1;
                end
            end
            S_DMI_READ_OMM_GNT : begin
                o_master_sel            = DMI;

                if (i_omm_ctrl_gnt) begin
                    state_ce            = 1'b0;
                end
            end
            S_DMI_READ_GNT : begin
                o_master_sel            = DMI;
                o_dmi_gnt               = 1'b1;

                if (i_dmi_req) begin
                    state_ce            = 1'b0;
                end
            end
    /**********************************************************************************************
    *   AHB Read sequence
    **********************************************************************************************/
            S_AHB_READ_OMM_REQ : begin
                o_master_sel            = AHB_R;
                o_omm_ctrl_req          = 1'b1;

                if (!i_omm_ctrl_gnt) begin
                    state_ce            = 1'b0;
                end
                else begin
                    o_ahb_rdata_ce      = 1'b1;
                end
            end
            S_AHB_READ_OMM_GNT : begin
                o_master_sel            = AHB_R;

                if (i_omm_ctrl_gnt) begin
                    state_ce            = 1'b0;
                end
            end
            S_AHB_READ_GNT : begin
                o_master_sel            = AHB_R;
                o_ahb_gnt               = 1'b1;

                if (i_ahb_req) begin
                    state_ce            = 1'b0;
                end
            end
            S_AHB_READ_NON_IDLE : begin
                o_master_sel            = NONE;
                o_ahb_gnt               = 1'b1;
                o_ahb_rdata_rst         = 1'b1;

                if (i_ahb_req) begin
                    state_ce            = 1'b0;
                end
            end
            S_AHB_READ_NON_RRDY : begin
                o_master_sel            = NONE;
                o_ahb_gnt               = 1'b1;
                o_ahb_rdata_rst         = 1'b1;

                if (i_ahb_req) begin
                    state_ce            = 1'b0;
                end
            end
    /**********************************************************************************************
    *   DMI Write sequence
    **********************************************************************************************/
            S_DMI_WRITE_REQ_IDLE : begin
                o_dmi_wdata_ce          = 1'b1;
                o_dmi_last_ce           = 1'b1;
            end
            S_DMI_WRITE_GNT_IDLE : begin
                o_dmi_gnt               = 1'b1;

                if (i_dmi_req) begin
                    state_ce            = 1'b0;
                end
            end
            S_DMI_WRITE_REQ_RRDY : begin
                o_dmi_wdata_ce          = 1'b1;
                o_dmi_last_ce           = 1'b1;
            end
            S_DMI_WRITE_GNT_RRDY : begin
                o_dmi_gnt               = 1'b1;

                if (i_dmi_req) begin
                    state_ce            = 1'b0;
                end
            end
    /**********************************************************************************************
    *   DMI Program sequence
    **********************************************************************************************/
            S_DMI_PROG_OMM_REQ : begin
                o_master_sel            = DMI;
                o_omm_ctrl_write        = 1'b1;
                o_omm_ctrl_req          = 1'b1;

                if (!i_omm_ctrl_gnt) begin
                    state_ce            = 1'b0;
                end
            end
            S_DMI_PROG_OMM_GNT : begin
                o_master_sel            = DMI;

                if (i_omm_ctrl_gnt) begin
                    state_ce            = 1'b0;
                end
            end
            S_DMI_PROG_GNT : begin
                o_master_sel            = DMI;
                o_dmi_gnt               = 1'b1;

                if (i_dmi_req) begin
                    state_ce            = 1'b0;
                end
            end
    /**********************************************************************************************
    *   AHB Program sequence
    **********************************************************************************************/
            // AHB prog request
            S_AHB_PROG_OMM_REQ : begin
                o_master_sel            = AHB_W;
                o_omm_ctrl_write        = 1'b1;
                o_omm_ctrl_req          = 1'b1;

                if (!i_omm_ctrl_gnt) begin
                    state_ce            = 1'b0;
                end
            end
            S_AHB_PROG_OMM_GNT : begin
                o_master_sel            = AHB_W;

                if (i_omm_ctrl_gnt) begin
                    state_ce            = 1'b0;
                end
            end
            S_AHB_PROG_PROGD_SET_IDLE : begin
                o_sts_progd_hwset       = 1'b1;
                o_cmd_progreq_hwclr     = 1'b1;
            end
            S_AHB_PROG_PROGD_SET_RRDY : begin
                o_sts_progd_hwset       = 1'b1;
                o_cmd_progreq_hwclr     = 1'b1;
            end
    /**********************************************************************************************
    *   DMI Error response
    **********************************************************************************************/
            // DMI Error
            S_DMI_GNT_ERROR_IDLE : begin
                o_dmi_gnt               = 1'b1;
                o_dmi_error             = 1'b1;
                o_dmi_rdata_clr         = 1'b1;
                o_dmi_rdata_ce          = 1'b1;

                if (i_dmi_req) begin
                    state_ce            = 1'b0;
                end
            end
            S_DMI_GNT_ERROR_RRDY : begin
                o_dmi_gnt               = 1'b1;
                o_dmi_error             = 1'b1;
                o_dmi_rdata_clr         = 1'b1;
                o_dmi_rdata_ce          = 1'b1;

                if (i_dmi_req) begin
                    state_ce            = 1'b0;
                end
            end

            default : begin
                bit_flip_err            = 1'b1;
            end 
            
        endcase
    end
    
endmodule