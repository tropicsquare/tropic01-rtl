/**************************************************************************************************
* OTP Subsystem Register Map
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module otp_reg_map import otpss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk_sys                         ,
        input  logic                        rst                             ,
        input  logic                        scan_mode                       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                 ahb_hwdata                      ,
        input  logic                        ahb_hsel                        ,
        input  logic                        ahb_hwrite                      ,
        input  logic [ 6:0]                 ahb_haddr                       ,
        input  logic [ 2:0]                 ahb_hsize                       ,
        input  logic [ 1:0]                 ahb_htrans                      ,
        input  logic                        ahb_hready_in                   ,
        output logic                        ahb_hready                      ,
        output logic [31:0]                 ahb_hrdata                      ,
    
        ///////////////////////////////////////////////////////////////////////////////////////////
        // HW Write
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Block ID
        input  logic [15:0]                 r_block_id_f_id_code_w          ,
        input  logic [ 3:0]                 r_block_id_f_rev_code_w         ,
        // Status
        input  logic [ 2:0]                 r_status_f_opmode_w             ,
        input  logic                        r_status_f_progd_hwset          ,
        input  logic                        r_status_f_cmdd_hwset           ,

        input  logic                        r_command_f_rrdydis_hwclr       ,
        input  logic                        r_command_f_dstdby_hwclr        ,
        input  logic                        r_command_f_progreq_hwclr       ,
        input  logic                        r_command_f_wakeup_hwclr        ,
        
        // Test Data Out
        input  logic [31:0]                 r_test_pdout_f_pdout_w          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // HW Read
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Config
        output logic [ 3:0]                 r_config_f_ptm_r                ,
        output logic                        r_config_f_ptr_r                ,
        output logic                        r_config_f_tst_ena_r            ,
        // Status
        output logic                        r_status_f_progd_r              ,
        output logic                        r_status_f_cmdd_r               ,
        // Interrupt Enable
        output logic                        r_int_en_f_progd_int_en_r       ,
        output logic                        r_int_en_f_cmdd_int_en_r        ,
        // Command
        output logic                        r_command_f_rrdydis_r           ,
        output logic                        r_command_f_dstdby_r            ,
        output logic                        r_command_f_progreq_r           ,
        output logic                        r_command_f_wakeup_r            ,
        // Program Address
        output logic [12:0]                 r_prog_addr_f_prog_addr_r       ,
        // Program Data
        output logic [31:0]                 r_prog_data_f_prog_data_r       ,
        // Timing Course (struct)
        output t_timing_course              r_timing_course                 ,
        // OMM Timing (struct)
        output t_omm_timing                 r_timing                        ,
        // Scrambling
        output logic [ 3:0]                 r_scram [C_OMM_AW]              ,
        // Test Ctrl (struct)
        output t_omm_sigs                   r_test_ctrl                     ,
        // Test Address
        output logic [10:0]                 r_test_addr_f_pa_r              ,
        // Test Data In
        output logic [31:0]                 r_test_pdin_f_pdin_r
    );

    logic clk_sys_reg_map   ;
    logic reg_map_clk_en    ;

    otp_ctrl_pio i_otp_ctrl_pio(
        .uclk                               (clk_sys                        ),
        .reset                              (rst                            ),
        .gclk                               (clk_sys_reg_map                ),

        .ahb_hwdata                         (ahb_hwdata                     ),
        .ahb_hsel                           (ahb_hsel                       ),
        .ahb_hwrite                         (ahb_hwrite                     ),
        .ahb_haddr                          (ahb_haddr[6:2]                 ),
        .ahb_hsize                          (ahb_hsize                      ),
        .ahb_htrans                         (ahb_htrans                     ),
        .ahb_hready_in                      (ahb_hready_in                  ),
        .ahb_hready                         (ahb_hready                     ),
        .ahb_hrdata                         (ahb_hrdata                     ), 

        .h2l_r_block_id_f_id_code_w         (r_block_id_f_id_code_w         ),
        .h2l_r_block_id_f_rev_code_w        (r_block_id_f_rev_code_w        ),

        .h2l_r_status_f_opmode_w            (r_status_f_opmode_w            ),
        .h2l_r_status_f_progd_hwset         (r_status_f_progd_hwset         ),
        .h2l_r_status_f_cmdd_hwset          (r_status_f_cmdd_hwset          ),

        .h2l_r_command_f_rrdydis_hwclr      (r_command_f_rrdydis_hwclr      ),
        .h2l_r_command_f_dstdby_hwclr       (r_command_f_dstdby_hwclr       ),
        .h2l_r_command_f_progreq_hwclr      (r_command_f_progreq_hwclr      ),
        .h2l_r_command_f_wakeup_hwclr       (r_command_f_wakeup_hwclr       ),

        .h2l_r_test_pdout_f_pdout_w         (r_test_pdout_f_pdout_w         ),

        .gclk_en                            (reg_map_clk_en                 ),

        .l2h_r_config_f_ptm_r               (r_config_f_ptm_r               ),
        .l2h_r_config_f_ptr_r               (r_config_f_ptr_r               ),
        .l2h_r_config_f_tst_ena_r           (r_config_f_tst_ena_r           ),

        .l2h_r_status_f_progd_r             (r_status_f_progd_r             ),
        .l2h_r_status_f_cmdd_r              (r_status_f_cmdd_r              ),

        .l2h_r_int_en_f_progd_int_en_r      (r_int_en_f_progd_int_en_r      ),
        .l2h_r_int_en_f_cmdd_int_en_r       (r_int_en_f_cmdd_int_en_r       ),

        .l2h_r_command_f_rrdydis_r          (r_command_f_rrdydis_r          ),
        .l2h_r_command_f_dstdby_r           (r_command_f_dstdby_r           ),
        .l2h_r_command_f_progreq_r          (r_command_f_progreq_r          ),
        .l2h_r_command_f_wakeup_r           (r_command_f_wakeup_r           ),

        .l2h_r_prog_addr_f_prog_addr_r      (r_prog_addr_f_prog_addr_r      ),
        .l2h_r_prog_data_f_prog_data_r      (r_prog_data_f_prog_data_r      ),

        .l2h_r_timing_course_f_10ns_r       (r_timing_course.timing_10ns    ),
        .l2h_r_timing_course_f_1us_r        (r_timing_course.timing_1us     ),

        .l2h_r_timing_0_f_pwi_r             (r_timing.pwi                   ),
        .l2h_r_timing_0_f_pw_r              (r_timing.pw                    ),
        .l2h_r_timing_1_f_ppr_r             (r_timing.ppr                   ),
        .l2h_r_timing_1_f_pps_r             (r_timing.pps                   ),
        .l2h_r_timing_1_f_pph_r             (r_timing.pph                   ),
        .l2h_r_timing_1_f_pch_r             (r_timing.pch                   ),
        .l2h_r_timing_2_f_cs_r              (r_timing.cs                    ),
        .l2h_r_timing_2_f_csp_r             (r_timing.csp                   ),
        .l2h_r_timing_3_f_ah_r              (r_timing.ah                    ),
        .l2h_r_timing_3_f_cd_r              (r_timing.cd                    ),
        .l2h_r_timing_4_f_kh_r              (r_timing.kh                    ),
        .l2h_r_timing_4_f_cyc_r             (r_timing.cyc                   ),
        .l2h_r_timing_5_f_sas_r             (r_timing.sas                   ),
        .l2h_r_timing_5_f_ash_r             (r_timing.ash                   ),
        .l2h_r_timing_5_f_pens_r            (r_timing.pens                  ),

        .l2h_r_scram_0_f_addr_0_r           (r_scram[0]                     ),
        .l2h_r_scram_0_f_addr_1_r           (r_scram[1]                     ),
        .l2h_r_scram_0_f_addr_2_r           (r_scram[2]                     ),
        .l2h_r_scram_0_f_addr_3_r           (r_scram[3]                     ),
        .l2h_r_scram_0_f_addr_4_r           (r_scram[4]                     ),
        .l2h_r_scram_0_f_addr_5_r           (r_scram[5]                     ),
        .l2h_r_scram_0_f_addr_6_r           (r_scram[6]                     ),
        .l2h_r_scram_0_f_addr_7_r           (r_scram[7]                     ),
        .l2h_r_scram_1_f_addr_8_r           (r_scram[8]                     ),
        .l2h_r_scram_1_f_addr_9_r           (r_scram[9]                     ),
        .l2h_r_scram_1_f_addr_10_r          (r_scram[10]                    ),

        .l2h_r_test_ctrl_f_pdstb_r          (r_test_ctrl.SIG1              ),
        .l2h_r_test_ctrl_f_pas_r            (r_test_ctrl.SIG2                ),
        .l2h_r_test_ctrl_f_pce_r            (r_test_ctrl.SIG3                ),
        .l2h_r_test_ctrl_f_pclk_r           (r_test_ctrl.SIG4               ),
        .l2h_r_test_ctrl_f_pprog_r          (r_test_ctrl.SIG5              ),
        .l2h_r_test_ctrl_f_ptr_r            (r_test_ctrl.SIG6                ),
        .l2h_r_test_ctrl_f_pwe_r            (r_test_ctrl.SIG7                ),
        .l2h_r_test_ctrl_f_paio_r           (r_test_ctrl.SIG8               ),
        .l2h_r_test_ctrl_f_ptm_r            (r_test_ctrl.SIG9                ),
        .l2h_r_test_addr_f_pa_r             (r_test_addr_f_pa_r             ),
        .l2h_r_test_pdin_f_pdin_r           (r_test_pdin_f_pdin_r           )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map clock gater
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE("BYPASS")
    ) i_reg_map_ck(
        .clk_in                             (clk_sys                        ),
        .clk_en                             (reg_map_clk_en                 ),
        .tst_en                             (scan_mode                      ),
        .clk_out                            (clk_sys_reg_map                )
    );

endmodule