/**************************************************************************************************
* TSMBIST - Controller
*
*   -   Controlls the MBIST Core to perform all the tests (X, C, SS, CRC)
*
*   -   Sest/Clears registers in register map.
*
*   -   The controller is implemented as one FSM with registers for:
*           . Rettention delays.
*           . Max addres for the current run (maximum depth of selected channels)
*           . Current direction of the line pattern (UP/DOWN) and election of X and Y values
*             to be able to do use only one general line pattern e.g. (DIR RX, RY).
*
*   -   All outputs of the FSM are dependent only on the current state.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/


module mbist_controller import mbist_pkg::*; #(
        parameter   int                                     G_MEM_DEPTH_MAX
    )(
        input       logic                                   clk_sys,
        input       logic                                   rst,
        // Config Register Read
        input       logic                                   i_config_mbist_en,
        input       logic                                   i_config_mode,
        input       logic [2 : 0]                           i_config_test_type,
        // Status Register Set/Clear
        output      logic                                   o_status_done_hwset,
        output      logic                                   o_status_done_hwclr,
        output      logic                                   o_status_paused_hwset,
        output      logic                                   o_status_paused_hwclr,
        // Command Register Read/Clear
        input       logic                                   i_command_prepare,
        output      logic                                   o_command_prepare_hwclr,
        input       logic                                   i_command_start,
        output      logic                                   o_command_start_hwclr,
        input       logic                                   i_command_continue,
        output      logic                                   o_command_continue_hwclr,
        // Pattern Register Read
        input       logic [7 : 0]                           i_pattern_a,
        input       logic [7 : 0]                           i_pattern_b,
        // Rettention Register Read
        input       logic [31 : 0]                          i_rettention_1,
        input       logic [31 : 0]                          i_rettention_2,
        // Write Data
        output      logic [7 : 0]                           o_wdata_byte,
        output      logic                                   o_write,
        // Expected Data
        output      logic [7 : 0]                           o_expdata_byte,
        // Enables
        output      logic                                   o_cs_en,
        output      logic                                   o_ctrl_sel,
        output      logic                                   o_rdata_reg_en,
        output      logic                                   o_clk_en,
        output      logic                                   o_osig_reg_en,
        // Error Vectors and Results
        input       logic                                   i_err,
        output      logic                                   o_err_update,
        output      logic                                   o_err_clr,
        output      logic                                   o_result_reg_en,
        output      logic                                   o_error_reg_en,
        output      logic                                   o_regs_prepare,
        // Address Counter Control and Data
        output      logic [$clog2(G_MEM_DEPTH_MAX) : 0]     o_addrcnt_preset,
        output      logic                                   o_addrcnt_preset_en,
        output      logic                                   o_addrcnt_en,
        output      logic                                   o_addrcnt_dir,
        output      logic                                   o_addr_sel,
        input       logic [$clog2(G_MEM_DEPTH_MAX) : 0]     i_addrcnt,
        input       logic                                   i_addrcnt_atmin,
        input       logic                                   i_no_channel_enable,
        // CRC Handshake
        output      logic                                   o_crc_req,
        input       logic                                   i_crc_gnt,
        // Progress
        output      logic                                   o_running,
        output      logic                                   o_running_clr,
        // Memory Clear Trigger
        input       logic                                   i_mem_clr_req,
        output      logic                                   o_mem_clr_gnt,
        output      logic                                   o_mem_sel_enabled_src,
        // Rubbish
        input       logic [7 : 0]                           i_rubbish
    );

    typedef enum logic [5:0] {
        ST_TST_IDLE,
        ST_TST_PREPARE,
        ST_TST_START,
        ST_TST_CRC_REQ,
        ST_TST_CRC_GNT,
        ST_TST_MARCH_SETUP,
        ST_TST_WA_SET,
        ST_TST_WA,
        ST_STORE_MAX_ADDR,
        ST_TST_UP_XA_YB,
        ST_TST_UP_XB_YA,
        ST_TST_DW_XA_YB,
        ST_TST_DW_XB_YA,
        ST_TST_SS_RX1_SET,
        ST_TST_SS_RX1,
        ST_TST_SS_STOREX1,
        ST_TST_SS_CHECKX1,
        ST_TST_SS_FA1,
        ST_TST_SS_RX2_SET,
        ST_TST_SS_RX2,
        ST_TST_SS_STOREX2,
        ST_TST_SS_CHECKX2,
        ST_TST_SS_FA2,
        ST_TST_SS_WX_SET,
        ST_TST_SS_WX,
        ST_TST_SS_RX3_SET,
        ST_TST_SS_RX3,
        ST_TST_SS_STOREX3,
        ST_TST_SS_CHECKX3,
        ST_TST_SS_FA3,
        ST_TST_SS_WY_SET,
        ST_TST_SS_WY,
        ST_TST_XC_RX_SET,
        ST_TST_XC_RX,
        ST_TST_XC_STOREX,
        ST_TST_XC_CHECKX,
        ST_TST_XC_FA,
        ST_TST_XC_WY_SET,
        ST_TST_XC_WY,
        ST_TST_XCSS_UP,
        ST_TST_XCSS_RA_SET_ADDR,
        ST_TST_XCSS_RA_SET_READ,
        ST_TST_XCSS_RA,
        ST_TST_XCSS_STOREA,
        ST_TST_XCSS_CHECKA,
        ST_TST_XCSS_FA,
        ST_TST_RT1,
        ST_TST_RT2,
        ST_MEM_CLR_SETUP,
        ST_MEM_CLR_WR_SET,
        ST_MEM_CLR_WR,
        ST_MEM_CLR_GNT,
        ST_TST_DONE
    } state_t;

    state_t                                 curr_state;
    state_t                                 next_state;
    logic                                   state_ce;

    logic                                   d_addrcnt_dir;
    logic                                   r_addrcnt_dir;
    logic                                   s_addrcnt_dir_en;
    logic                                   s_addrcnt_done;

    logic                                   d_ab_sel;
    logic                                   r_ab_sel;
    logic                                   s_ab_sel_en;

    logic [7:0]                             x;
    logic [7:0]                             y;

    logic [1:0]                             s_wdata_sel;

    logic [31 : 0]                          d_retention_1;
    logic [31 : 0]                          r_retention_1;
    logic                                   s_retention_1_en;
    logic                                   s_retention_1_set;
    logic                                   s_retention_1_done;

    logic [31 : 0]                          d_retention_2;
    logic [31 : 0]                          r_retention_2;
    logic                                   s_retention_2_en;
    logic                                   s_retention_2_set;
    logic                                   s_retention_2_done;
    logic                                   d_retention_2_been_in;
    logic                                   r_retention_2_been_in;

    logic                                   s_maxaddr_en;
    logic [$clog2(G_MEM_DEPTH_MAX) : 0]     r_maxaddr;

    logic                                   s_result_reg_en;
    logic                                   s_error_reg_en;

    logic                                   d_mses;
    logic                                   r_mses;
    logic                                   s_mses_en;

    logic                                   r_hw_clr_running;
    logic                                   d_hw_clr_running;
    logic                                   s_hw_clr_running_en;

    assign o_result_reg_en = s_result_reg_en & (i_config_test_type != C_TST_CRC);
    assign o_error_reg_en = s_error_reg_en & (i_config_test_type != C_TST_CRC) & (r_mses == C_MSES_SW);

    /***********************************************************************************************
    *   HW Clear is Rinning
    ***********************************************************************************************/
    always_ff @( posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_hw_clr_running <= 1'b0;
        end else begin
            if ( s_hw_clr_running_en ) begin
                r_hw_clr_running <= d_hw_clr_running;
            end
        end
    end

    assign o_running_clr = r_hw_clr_running;

    /***********************************************************************************************
    *   Mem Sel Enabled Register
    ***********************************************************************************************/
    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_mses <= C_MSES_SW;
        end else begin
            if ( s_mses_en ) begin
                r_mses <= d_mses;
            end
        end
    end

    assign o_mem_sel_enabled_src = r_mses;

    /***********************************************************************************************
    *   Max Addres Register
    ***********************************************************************************************/
    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_maxaddr <= '0;
        end else begin
            if ( s_maxaddr_en ) begin
                r_maxaddr <= i_addrcnt-1;
            end
        end
    end

    /***********************************************************************************************
    *   Addres Counter Direction Register
    ***********************************************************************************************/
    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_addrcnt_dir <= 1'b0;
        end else begin
            if ( s_addrcnt_dir_en ) begin
                r_addrcnt_dir <= d_addrcnt_dir;
            end
        end
    end

    assign s_addrcnt_done = ( r_addrcnt_dir & (i_addrcnt == r_maxaddr)) |
                            ( ! r_addrcnt_dir & i_addrcnt_atmin );

    assign o_addrcnt_preset = (d_addrcnt_dir == C_DW) ? r_maxaddr : '0;
    assign o_addrcnt_dir = r_addrcnt_dir;

    /***********************************************************************************************
    *   RA/B WA/B Select
    ***********************************************************************************************/
    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_ab_sel <= 1'b0;
        end else begin
            if ( s_ab_sel_en ) begin
                r_ab_sel <= d_ab_sel;
            end
        end
    end

    assign x = (r_ab_sel == C_SEL_XA_YB) ? i_pattern_a : i_pattern_b;
    assign y = (r_ab_sel == C_SEL_XA_YB) ? i_pattern_b : i_pattern_a;
    assign o_expdata_byte = x;
    assign o_wdata_byte = s_wdata_sel == C_WX ? x
                        : s_wdata_sel == C_WY ? y : i_rubbish;

    /***********************************************************************************************
    *   Retention 1 Delay Register
    ***********************************************************************************************/
    assign d_retention_1 =    s_retention_1_set ? i_rettention_1 :
                           (r_retention_1 == 0) ? '0 : r_retention_1 - 1;

    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_retention_1 <= 'b0;
        end else begin
            if ( s_retention_1_en ) begin
                r_retention_1 <= d_retention_1;
            end
        end
    end

    assign s_retention_1_done = ( d_retention_1 == 0 );

    /***********************************************************************************************
    *   Retention 2 Delay Register
    ***********************************************************************************************/
    assign d_retention_2 =  (s_retention_2_set) ? i_rettention_2 :
                           ((r_retention_2 == 0) ? '0 : r_retention_2 - 1);

    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_retention_2 <= 'b0;
        end else begin
            if ( s_retention_2_en ) begin
                r_retention_2 <= d_retention_2;
            end
        end
    end

    assign s_retention_2_done = ( d_retention_2 == 0 );

    assign d_retention_2_been_in = ! s_retention_2_set;

    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_retention_2_been_in <= 'b0;
        end else begin
            if ( s_retention_2_en ) begin
                r_retention_2_been_in <= d_retention_2_been_in;
            end
        end
    end

    /***********************************************************************************************
    *   State Register
    ***********************************************************************************************/
    assign state_ce = (curr_state == ST_TST_IDLE)
                        ? (i_config_mbist_en | i_mem_clr_req)
                        : 1'b1;

    always_ff @( posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            curr_state <= ST_TST_IDLE;
        end else if ( state_ce ) begin
            curr_state <= next_state;
        end
    end

    /***********************************************************************************************
    *   FSM Trans Logic
    ***********************************************************************************************/
    always_comb begin
        next_state = curr_state;
        case ( curr_state )
            ST_TST_IDLE :
            begin
                if ( i_command_prepare ) begin
                    next_state = ST_TST_PREPARE;
                end else if ( i_mem_clr_req ) begin
                    next_state = ST_MEM_CLR_SETUP;
                end
            end

            ST_TST_PREPARE :
            begin
                if ( i_command_start ) begin
                    next_state = ST_TST_START;
                end
            end

            ST_TST_START :
            begin
                if ( ! i_no_channel_enable ) begin
                    if ( i_config_test_type == C_TST_CRC ) begin
                        next_state = ST_TST_CRC_REQ;
                    end else if (i_config_test_type == C_MEM_CLR) begin
                        next_state = ST_MEM_CLR_SETUP;
                    end else begin
                        next_state = ST_TST_MARCH_SETUP;
                    end
                end else begin
                    next_state = ST_TST_DONE;
                end
            end

            ST_TST_CRC_REQ :
            begin
                if ( i_crc_gnt ) begin
                    next_state = ST_TST_CRC_GNT;
                end
            end

            ST_TST_CRC_GNT :
            begin
                if ( ! i_crc_gnt ) begin
                    next_state = ST_TST_DONE;
                end
            end

            ST_TST_MARCH_SETUP :    next_state = ST_TST_WA_SET;

            ST_TST_WA_SET:
            begin
                if ( i_no_channel_enable ) begin
                    next_state = ST_STORE_MAX_ADDR;
                end else begin
                    next_state = ST_TST_WA;
                end
            end

            ST_TST_WA : next_state = ST_TST_WA_SET;

            ST_STORE_MAX_ADDR : next_state = ST_TST_UP_XA_YB;

            ST_TST_UP_XA_YB, ST_TST_UP_XB_YA, ST_TST_DW_XA_YB, ST_TST_DW_XB_YA :
            begin
                case ( i_config_test_type )
                    C_TST_X, C_TST_C    : next_state = ST_TST_XC_RX_SET;
                    C_TST_SS            : next_state = ST_TST_SS_RX1_SET;
                    default             : next_state = ST_TST_DONE;
                endcase
            end

            ST_TST_SS_RX1_SET : next_state = ST_TST_SS_RX1;

            ST_TST_SS_RX1 :     next_state = ST_TST_SS_STOREX1;

            ST_TST_SS_STOREX1:  next_state = ST_TST_SS_CHECKX1;

            ST_TST_SS_CHECKX1 :
            begin
                if ( i_err & (i_config_mode == C_FA_MODE) ) begin
                    next_state = ST_TST_SS_FA1;
                end else begin
                    next_state = ST_TST_SS_RX2_SET;
                end
            end

            ST_TST_SS_FA1 :
            begin
                if ( i_command_continue ) begin
                    next_state = ST_TST_SS_RX2_SET;
                end
            end

            ST_TST_SS_RX2_SET : next_state = ST_TST_SS_RX2;

            ST_TST_SS_RX2 :     next_state = ST_TST_SS_STOREX2;

            ST_TST_SS_STOREX2 : next_state = ST_TST_SS_CHECKX2;

            ST_TST_SS_CHECKX2 :
            begin
                if ( i_err & (i_config_mode == C_FA_MODE) ) begin
                    next_state = ST_TST_SS_FA2;
                end else begin
                    next_state = ST_TST_SS_WX_SET;
                end
            end

            ST_TST_SS_FA2 :
            begin
                if ( i_command_continue ) begin
                    next_state = ST_TST_SS_WX_SET;
                end
            end

            ST_TST_SS_WX_SET :  next_state = ST_TST_SS_WX;

            ST_TST_SS_WX :      next_state = ST_TST_SS_RX3_SET;

            ST_TST_SS_RX3_SET : next_state = ST_TST_SS_RX3;

            ST_TST_SS_RX3 :     next_state = ST_TST_SS_STOREX3;

            ST_TST_SS_STOREX3 : next_state = ST_TST_SS_CHECKX3;

            ST_TST_SS_CHECKX3 :
            begin
                if ( i_err & (i_config_mode == C_FA_MODE) ) begin
                    next_state = ST_TST_SS_FA3;
                end else begin
                    next_state = ST_TST_SS_WY_SET;
                end
            end

            ST_TST_SS_FA3 :
            begin
                if ( i_command_continue ) begin
                    next_state = ST_TST_SS_WY_SET;
                end
            end

            ST_TST_SS_WY_SET :  next_state = ST_TST_SS_WY;

            ST_TST_SS_WY :
            begin
                if ( s_addrcnt_done ) begin

                    // After 2. row
                    if ( (r_addrcnt_dir == C_UP) & (r_ab_sel == C_SEL_XA_YB) ) begin
                        next_state = ST_TST_RT1;
                    // After 4. row
                    end else if (r_addrcnt_dir == C_UP) begin
                        next_state = ST_TST_DW_XA_YB;
                    // After 5. row
                    end else if (r_ab_sel == C_SEL_XA_YB) begin
                        next_state = ST_TST_RT2;
                    // After 7. row
                    end else begin
                        next_state = ST_TST_XCSS_UP;
                    end
                end else begin
                    next_state = ST_TST_SS_RX1_SET;
                end
            end

            ST_TST_XC_RX_SET :  next_state = ST_TST_XC_RX;

            ST_TST_XC_RX :      next_state = ST_TST_XC_STOREX;

            ST_TST_XC_STOREX :  next_state = ST_TST_XC_CHECKX;

            ST_TST_XC_CHECKX :
            begin
                if ( i_err & (i_config_mode == C_FA_MODE) ) begin
                    next_state = ST_TST_XC_FA;
                end else begin
                    next_state = ST_TST_XC_WY_SET;
                end
            end

            ST_TST_XC_FA :
            begin
                if ( i_command_continue ) begin
                    next_state = ST_TST_XC_WY_SET;
                end
            end

            ST_TST_XC_WY_SET :  next_state = ST_TST_XC_WY;

            ST_TST_XC_WY :
            begin
                if ( s_addrcnt_done ) begin
                    // After 2. row
                    if ( (r_addrcnt_dir == C_UP) & (r_ab_sel == C_SEL_XA_YB) ) begin
                        next_state = ST_TST_RT1;
                    // After 4. row
                    end else if ( (r_addrcnt_dir == C_UP) & (r_ab_sel == C_SEL_XB_YA) ) begin
                        next_state = ST_TST_XCSS_UP;
                    // After 5. row
                    end else if ( (r_addrcnt_dir == C_DW) & (r_ab_sel == C_SEL_XA_YB) ) begin
                        next_state = ST_TST_RT2;
                    // After 7. row
                    end else begin
                        next_state = ST_TST_XCSS_UP;
                    end
                end else begin
                    next_state = ST_TST_XC_RX_SET;
                end
            end

            ST_TST_XCSS_UP :            next_state = ST_TST_XCSS_RA_SET_READ;

            ST_TST_XCSS_RA_SET_ADDR :   next_state = ST_TST_XCSS_RA_SET_READ;

            ST_TST_XCSS_RA_SET_READ :   next_state = ST_TST_XCSS_RA;

            ST_TST_XCSS_RA :            next_state = ST_TST_XCSS_STOREA;

            ST_TST_XCSS_STOREA :        next_state = ST_TST_XCSS_CHECKA;

            ST_TST_XCSS_CHECKA :
            begin
                if ( i_err & (i_config_mode == C_FA_MODE) ) begin
                    next_state = ST_TST_XCSS_FA;
                end else begin
                    if ( s_addrcnt_done ) begin
                        // RA on the end
                        if ( r_retention_2_been_in | (i_config_test_type == C_TST_X) ) begin
                            next_state = ST_TST_DONE;
                        // RA in the middle of C test
                        end else begin
                            next_state = ST_TST_DW_XA_YB;
                        end
                    end else begin
                        next_state = ST_TST_XCSS_RA_SET_ADDR;
                    end
                end
            end

            ST_TST_XCSS_FA :
            begin
                if ( i_command_continue ) begin
                    if ( s_addrcnt_done ) begin
                        // RA on the end
                        if ( r_retention_2_been_in | (i_config_test_type == C_TST_X) ) begin
                            next_state = ST_TST_DONE;
                        // RA in the middle of C test
                        end else begin
                            next_state = ST_TST_DW_XA_YB;
                        end
                    end else begin
                        next_state = ST_TST_XCSS_RA_SET_ADDR;
                    end
                end
            end

            ST_TST_RT1 :
            begin
                if ( s_retention_1_done ) begin
                    case ( i_config_test_type )
                        C_TST_X  : next_state = ST_TST_DW_XB_YA;
                        default  : next_state = ST_TST_UP_XB_YA;
                    endcase
                end
            end

            ST_TST_RT2 :
            begin
                if ( s_retention_2_done ) begin
                    next_state = ST_TST_DW_XB_YA;
                end
            end

            ST_MEM_CLR_SETUP :  next_state = ST_MEM_CLR_WR_SET;

            ST_MEM_CLR_WR_SET : begin
                if ( i_no_channel_enable ) begin
                    if ( i_mem_clr_req )
                        next_state = ST_MEM_CLR_GNT;
                    else
                        next_state = ST_TST_DONE;
                end else begin
                    next_state = ST_MEM_CLR_WR;
                end
            end

            ST_MEM_CLR_WR : next_state = ST_MEM_CLR_WR_SET;

            ST_MEM_CLR_GNT : begin
                if ( !i_mem_clr_req )
                    next_state = ST_TST_IDLE;
            end

            ST_TST_DONE :   next_state = ST_TST_IDLE;

        endcase
    end

    /***********************************************************************************************
    *   FSM Current State Output Logic
    ***********************************************************************************************/
    always_comb begin
        o_clk_en                    = 1'b1;
        o_osig_reg_en               = 1'b1;

        s_retention_1_en            = 1'b0;
        s_retention_1_set           = 1'b0;

        s_retention_2_en            = 1'b0;
        s_retention_2_set           = 1'b0;

        o_addr_sel                  = C_ADDRSEL_CNT;
        o_ctrl_sel                  = C_SEL_CTRL;

        s_ab_sel_en                 = 1'b0;
        d_ab_sel                    = 1'b0;

        d_mses                      = C_MSES_SW;
        s_mses_en                   = 1'b0;

        o_err_update                = 1'b0;
        o_err_clr                   = 1'b0;
        s_result_reg_en             = 1'b0;
        s_error_reg_en              = 1'b0;
        o_regs_prepare              = 1'b0;

        s_addrcnt_dir_en            = 1'b0;
        d_addrcnt_dir               = 1'b0;
        o_addrcnt_preset_en         = 1'b0;
        o_addrcnt_en                = 1'b0;
        s_maxaddr_en                = 1'b0;

        o_rdata_reg_en              = 1'b0;

        o_status_done_hwset         = 1'b0;
        o_status_done_hwclr         = 1'b0;
        o_status_paused_hwset       = 1'b0;
        o_status_paused_hwclr       = 1'b1;
        o_command_prepare_hwclr     = 1'b0;
        o_command_start_hwclr       = 1'b0;
        o_command_continue_hwclr    = 1'b1;

        o_crc_req                   = 1'b0;

        o_running                   = 1'b1;

        d_hw_clr_running            = 1'b0;
        s_hw_clr_running_en         = 1'b0;

        s_wdata_sel                 = C_WX;
        o_write                     = 1'b0;
        o_cs_en                     = 1'b0;

        o_mem_clr_gnt                 = 1'b0;

        case ( curr_state )
            ST_TST_IDLE :
            begin
                o_clk_en                    = 1'b0;
                o_osig_reg_en               = 1'b0;
                o_running                   = 1'b0;
                o_status_paused_hwclr       = 1'b0;
                o_command_continue_hwclr    = 1'b0;

                if ( i_mem_clr_req ) begin
                    d_hw_clr_running        = 1'b1;
                    s_hw_clr_running_en     = 1'b1;
                end
            end

            ST_TST_PREPARE :
            begin
                o_clk_en                = 1'b0;
                o_status_done_hwclr     = 1'b1;
                o_command_prepare_hwclr = 1'b1;
                o_err_update            = 1'b1;
                o_err_clr               = 1'b1;
                s_result_reg_en         = 1'b1;
                s_error_reg_en          = 1'b1;
                o_regs_prepare          = 1'b1;

                d_mses                  = C_MSES_SW;
                s_mses_en               = 1'b1;

                s_addrcnt_dir_en        = 1'b1;
                d_addrcnt_dir           = C_UP;
                o_addrcnt_preset_en     = 1'b1;
                o_addrcnt_en            = 1'b1;
            end

            ST_TST_START :
            begin
                o_command_start_hwclr   = 1'b1;
            end

            ST_TST_CRC_REQ :
            begin
                o_crc_req           = 1'b1;
                o_addr_sel          = C_ADDRSEL_CRC;
                o_ctrl_sel          = C_SEL_CRC;
            end

            ST_TST_MARCH_SETUP :
            begin
                s_retention_1_en    = 1'b1;
                s_retention_1_set   = 1'b1;

                s_retention_2_en    = 1'b1;
                s_retention_2_set   = 1'b1;

                s_ab_sel_en         = 1'b1;
                d_ab_sel            = C_SEL_XA_YB;

                s_addrcnt_dir_en    = 1'b1;
                d_addrcnt_dir       = C_UP;
                o_addrcnt_preset_en = 1'b1;
                o_addrcnt_en        = 1'b1;
            end

            ST_TST_WA_SET, ST_TST_SS_WX_SET :
            begin
                s_wdata_sel = C_WX;
                o_write = 1'b1;
                o_cs_en = 1'b1;
            end

            ST_TST_WA :
            begin
                o_addrcnt_en    = 1'b1;
            end

            ST_STORE_MAX_ADDR :
            begin
                s_maxaddr_en = 1'b1;
            end

            ST_TST_UP_XA_YB :
            begin
                s_addrcnt_dir_en    = 1'b1;
                d_addrcnt_dir       = C_UP;
                o_addrcnt_preset_en = 1'b1;
                o_addrcnt_en        = 1'b1;

                s_ab_sel_en         = 1'b1;
                d_ab_sel            = C_SEL_XA_YB;
            end

            ST_TST_UP_XB_YA :
            begin
                s_addrcnt_dir_en    = 1'b1;
                d_addrcnt_dir       = C_UP;
                o_addrcnt_preset_en = 1'b1;
                o_addrcnt_en        = 1'b1;

                s_ab_sel_en         = 1'b1;
                d_ab_sel            = C_SEL_XB_YA;
            end

            ST_TST_DW_XA_YB :
            begin
                s_addrcnt_dir_en    = 1'b1;
                d_addrcnt_dir       = C_DW;
                o_addrcnt_preset_en = 1'b1;
                o_addrcnt_en        = 1'b1;

                s_ab_sel_en         = 1'b1;
                d_ab_sel            = C_SEL_XA_YB;
            end

            ST_TST_DW_XB_YA :
            begin
                s_addrcnt_dir_en    = 1'b1;
                d_addrcnt_dir       = C_DW;
                o_addrcnt_preset_en = 1'b1;
                o_addrcnt_en        = 1'b1;

                s_ab_sel_en         = 1'b1;
                d_ab_sel            = C_SEL_XB_YA;
            end

            ST_TST_SS_RX1_SET, ST_TST_SS_RX2_SET, ST_TST_SS_RX3_SET, ST_TST_XC_RX_SET :
            begin
                o_write = 1'b0;
                o_cs_en = 1'b1;
            end

            ST_TST_SS_STOREX1, ST_TST_SS_STOREX2, ST_TST_SS_STOREX3, ST_TST_XC_STOREX :
            begin
                o_err_update        = 1'b1;
                o_rdata_reg_en      = 1'b1;
            end

            ST_TST_SS_CHECKX1, ST_TST_SS_CHECKX2, ST_TST_SS_CHECKX3,
            ST_TST_XC_CHECKX, ST_TST_XCSS_CHECKA :
            begin
                s_error_reg_en      = 1'b1;
            end

            ST_TST_SS_FA1, ST_TST_SS_FA2, ST_TST_SS_FA3, ST_TST_XC_FA :
            begin
                o_status_paused_hwclr       = 1'b0;
                o_status_paused_hwset       = 1'b1;
                o_command_continue_hwclr    = 1'b0;
            end

            ST_TST_SS_WY_SET, ST_TST_XC_WY_SET :
            begin
                s_wdata_sel = C_WY;
                o_write = 1'b1;
                o_cs_en = 1'b1;
            end

            ST_TST_SS_WY :
            begin
                o_addrcnt_en = 1'b1;
            end

            ST_TST_XC_WY :
            begin
                o_addrcnt_en    = 1'b1;
            end

            ST_TST_XCSS_UP :
            begin
                s_addrcnt_dir_en    = 1'b1;
                d_addrcnt_dir       = C_UP;
                o_addrcnt_preset_en = 1'b1;
                o_addrcnt_en        = 1'b1;

                //o_write             = 1'b0;
                //o_cs_en             = 1'b1;

                s_ab_sel_en         = 1'b1;
                d_ab_sel            = C_SEL_XA_YB;
            end

            ST_TST_XCSS_RA_SET_ADDR :
            begin
                o_addrcnt_en        = 1'b1;
            end

            ST_TST_XCSS_RA_SET_READ :
            begin
                o_write             = 1'b0;
                o_cs_en             = 1'b1;
            end

            ST_TST_XCSS_RA :
            begin
            end

            ST_TST_XCSS_STOREA :
            begin
                o_err_update        = 1'b1;
                o_rdata_reg_en      = 1'b1;
            end

            ST_TST_XCSS_FA :
            begin
                o_status_paused_hwclr       = 1'b0;
                o_status_paused_hwset       = 1'b1;
                o_command_continue_hwclr    = 1'b0;
            end

            ST_TST_RT1 :
            begin
                s_retention_1_en    = 1'b1;
            end

            ST_TST_RT2 :
            begin
                s_retention_2_en    = 1'b1;
            end

            ST_MEM_CLR_SETUP : begin
                s_addrcnt_dir_en    = 1'b1;
                d_addrcnt_dir       = C_UP;
                o_addrcnt_preset_en = 1'b1;
                o_addrcnt_en        = 1'b1;
                s_mses_en           = 1'b1;

                if ( i_mem_clr_req )
                    d_mses          = C_MSES_HW;
                else
                    d_mses          = C_MSES_SW;
            end

            ST_MEM_CLR_WR_SET : begin
                s_wdata_sel         = C_WR;
                o_write             = 1'b1;
                o_cs_en             = 1'b1;
            end

            ST_MEM_CLR_WR : begin
                o_addrcnt_en        = 1'b1;
            end

            ST_MEM_CLR_GNT : begin
                if ( !i_mem_clr_req ) begin
                    d_hw_clr_running        = 1'b0;
                    s_hw_clr_running_en     = 1'b1;
                end

                o_mem_clr_gnt       = 1'b1;
            end

            ST_TST_DONE :
            begin
                o_status_done_hwset = 1'b1;
                //o_running           = 1'b0;
                s_addrcnt_dir_en    = 1'b1;
                d_addrcnt_dir       = C_UP;
                o_addrcnt_preset_en = 1'b1;
                o_addrcnt_en        = 1'b1;
                s_result_reg_en     = 1'b1;
            end

            default :
            begin
            end
        endcase
    end

  endmodule