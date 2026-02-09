/**************************************************************************************************
* OTM Memory Macro Controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module omm_ctrl import otpss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys             ,
        input  logic                    rst                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Memory Interface (slave)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [10:0]             i_addr              ,
        input  logic [31:0]             i_wdata             ,
        output logic [31:0]             o_rdata             ,

        input  logic                    i_write             ,
        input  logic                    i_req               ,
        output logic                    o_gnt               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Operation mode of OTP
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [2:0]              o_opmode            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Configuration
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  t_timing_course          i_timing_course     ,
        input  t_omm_timing             i_omm_timing        ,
        input  logic [ 3:0]             i_scram [C_OMM_AW]  ,
        input  logic [ 3:0]             i_omm_ptm           ,
        input  logic                    i_omm_ptr           ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Command
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_cmd_dstdby        ,
        input  logic                    i_cmd_wakeup        ,
        input  logic                    i_cmd_rrdydis       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Direct OTP Memory Macro Controll (from reg map)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_test_en           ,
        input  logic [10:0]             i_test_omm_pa       ,
        input  logic [31:0]             i_test_omm_pdin     ,
        output logic [31:0]             o_test_omm_pdout    ,
        input  t_omm_sigs               i_test_omm_sigs     ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OTP Memory Macro Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [10:0]             o_omm_pa            ,
        output logic [31:0]             o_omm_pdin          ,
        input  logic [31:0]             i_omm_pdout         ,
        output t_omm_sigs               o_omm_sigs          ,
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]             rubbish             ,
        output logic                    bit_flip_err
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM <-> Datapath
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                               pdout_ce            ;
    logic                               pdin_ce             ;
    logic                               paio_ce             ;
    t_omm_sigs_set                      omm_sigs_set        ;
    t_omm_sigs_clr                      omm_sigs_clr        ;
    logic                               pdout_precharge     ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM <-> Timers
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // 1 us timer
    logic                               timer_1us_ce        ;
    logic                               timer_1us_clr       ;
    logic [ 7:0]                        timer_1us_limit     ;
    logic                               timer_1us_done      ;

    // 10 ns timer
    logic                               timer_10ns_ce       ;
    logic                               timer_10ns_clr      ;
    logic [ 7:0]                        timer_10ns_limit_1  ;
    logic [ 7:0]                        timer_10ns_limit_2  ;
    logic                               timer_10ns_done_1   ;
    logic                               timer_10ns_done_2   ;

    // paio counter
    logic                               paio_cnt_clr        ;
    logic                               paio_cnt_inc        ;
    logic                               paio_cnt_done       ;
    logic [ 5:0]                        paio_cnt_val        ;

    omm_ctrl_fsm  omm_ctrl_fsm_inst (
        .clk_sys                        (clk_sys            ),
        .rst                            (rst                ),

        .i_omm_timing                   (i_omm_timing       ),

        .i_write                        (i_write            ),
        .i_req                          (i_req              ),
        .o_gnt                          (o_gnt              ),

        .o_pdout_ce                     (pdout_ce           ),
        .o_pdin_ce                      (pdin_ce            ),
        .o_paio_ce                      (paio_ce            ),
        .o_omm_sigs_set                 (omm_sigs_set       ),
        .o_omm_sigs_clr                 (omm_sigs_clr       ),
        .o_pdout_precharge              (pdout_precharge    ),

        .i_cmd_dstdby                   (i_cmd_dstdby       ),
        .i_cmd_wakeup                   (i_cmd_wakeup       ),
        .i_cmd_rrdydis                  (i_cmd_rrdydis      ),

        .o_opmode                       (o_opmode           ),
        
        .o_timer_1us_ce                 (timer_1us_ce       ),
        .o_timer_1us_clr                (timer_1us_clr      ),
        .o_timer_1us_limit              (timer_1us_limit    ),
        .i_timer_1us_done               (timer_1us_done     ),

        .o_timer_10ns_ce                (timer_10ns_ce      ),
        .o_timer_10ns_clr               (timer_10ns_clr     ),
        .o_timer_10ns_limit_1           (timer_10ns_limit_1 ),
        .o_timer_10ns_limit_2           (timer_10ns_limit_2 ),
        .i_timer_10ns_done_1            (timer_10ns_done_1  ),
        .i_timer_10ns_done_2            (timer_10ns_done_2  ),
        
        .o_paio_cnt_clr                 (paio_cnt_clr       ),
        .o_paio_cnt_inc                 (paio_cnt_inc       ),
        .i_paio_cnt_done                (paio_cnt_done      ),

        .bit_flip_err                   (bit_flip_err       )
    );

    omm_ctrl_timers #(
        .G_PAIO_MAX                     (C_PAIO_MAX         )
    ) omm_ctrl_timers_inst (
        .clk_sys                        (clk_sys            ),
        .rst                            (rst                ),

        .i_timing_course                (i_timing_course    ),

        .i_timer_1us_ce                 (timer_1us_ce       ),
        .i_timer_1us_clr                (timer_1us_clr      ),
        .i_timer_1us_limit              (timer_1us_limit    ),
        .o_timer_1us_done               (timer_1us_done     ),

        .i_timer_10ns_ce                (timer_10ns_ce      ),
        .i_timer_10ns_clr               (timer_10ns_clr     ),
        .i_timer_10ns_limit_1           (timer_10ns_limit_1 ),
        .i_timer_10ns_limit_2           (timer_10ns_limit_2 ),
        .o_timer_10ns_done_1            (timer_10ns_done_1  ),
        .o_timer_10ns_done_2            (timer_10ns_done_2  ),

        .i_paio_cnt_clr                 (paio_cnt_clr       ),
        .i_paio_cnt_inc                 (paio_cnt_inc       ),
        .o_paio_cnt_done                (paio_cnt_done      ),
        .o_paio_cnt_val                 (paio_cnt_val       )
    );

    omm_ctrl_datapath  omm_ctrl_datapath_inst (
        .clk_sys                        (clk_sys            ),
        .rst                            (rst                ),

        .i_scram                        (i_scram            ),
        .rubbish                        (rubbish            ),

        .i_test_en                      (i_test_en          ),
        .i_test_omm_pa                  (i_test_omm_pa      ),
        .i_test_omm_pdin                (i_test_omm_pdin    ),
        .o_test_omm_pdout               (o_test_omm_pdout   ),
        .i_test_omm_sigs                (i_test_omm_sigs    ),

        .i_ptm                          (i_omm_ptm          ),
        .i_ptr                          (i_omm_ptr          ),
        .i_paio                         (paio_cnt_val       ),
        .i_pa                           (i_addr             ),
        .i_pdin                         (i_wdata            ),
        .o_pdout                        (o_rdata            ),

        .i_pdout_ce                     (pdout_ce           ),
        .i_pdin_ce                      (pdin_ce            ),
        .i_paio_ce                      (paio_ce            ),
        .i_omm_sigs_set                 (omm_sigs_set       ),
        .i_omm_sigs_clr                 (omm_sigs_clr       ),
        .i_pdout_precharge              (pdout_precharge    ),
        
        .o_omm_pa                       (o_omm_pa           ),
        .o_omm_pdin                     (o_omm_pdin         ),
        .i_omm_pdout                    (i_omm_pdout        ),
        .o_omm_sigs                     (o_omm_sigs         )
    );
    
endmodule
