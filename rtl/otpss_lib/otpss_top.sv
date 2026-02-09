/**************************************************************************************************
* OTP Subsystem Top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module otpss_top import otpss_pkg::*; #(
        parameter int                   G_NUM_DMIS                  = C_NUM_DMIS                  ,
        parameter logic [2047:0]        G_DMI_RIGHTS [G_NUM_DMIS]   = C_DMI_RIGHTS                ,
        parameter logic [2047:0]        G_AHB_RIGHTS                = C_AHB_RIGHTS                ,
        parameter logic [  31:0]        G_LOCK_KEY                  = C_LOCK_KEY                  
    
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys                     ,
        input  logic                    rst                         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    ahb_hsel                    ,
        input  logic                    ahb_hwrite                  ,
        input  logic [2:0]              ahb_hsize                   ,
        input  logic [1:0]              ahb_htrans                  ,
        input  logic [13:0]             ahb_haddr                   ,
        input  logic [31:0]             ahb_hwdata                  ,
        input  logic                    ahb_hready_in               ,
        output logic [31:0]             ahb_hrdata                  ,
        output logic                    ahb_hready                  ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    dmi_req     [G_NUM_DMIS]    ,
        output logic                    dmi_gnt     [G_NUM_DMIS]    ,
        input  logic [31:0]             dmi_wdata   [G_NUM_DMIS]    ,
        output logic [31:0]             dmi_rdata   [G_NUM_DMIS]    ,
        input  logic [31:0]             dmi_address [G_NUM_DMIS]    ,
        input  logic [ 3:0]             dmi_opcode  [G_NUM_DMIS]    ,
        output logic                    dmi_error   [G_NUM_DMIS]    ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Other
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    int_otpss                   ,
        input  logic [ 3:0]             otpss_rev_code              ,
        input  logic                    scan_mode                   ,
        input  logic [31:0]             lock_bus                    ,
        input  logic                    vdd_2v5_en                  ,
        output logic                    bit_flip_err                ,
        input  logic [31:0]             rubbish                     ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OTP Memory Macro Analogue Signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        inout  wire                     PENVDD2_VDD2
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AHB Interface -- Main Controller
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic                               mctrl_ahb_hsel              ;
    logic                               mctrl_ahb_hwrite            ;
    logic [12:0]                        mctrl_ahb_haddr             ;
    logic [31:0]                        mctrl_ahb_hrdata            ;
    logic                               mctrl_ahb_hready            ;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AHB Interface -- Register Map
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic                               rm_ahb_hsel                 ;
    logic                               rm_ahb_hwrite               ;
    logic [ 2:0]                        rm_ahb_hsize                ;
    logic [ 1:0]                        rm_ahb_htrans               ;
    logic [ 6:0]                        rm_ahb_haddr                ;
    logic [31:0]                        rm_ahb_hwdata               ;
    logic                               rm_ahb_hready_in            ;  
    logic [31:0]                        rm_ahb_hrdata               ;
    logic                               rm_ahb_hready               ;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Registers
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Config
    logic [3:0]                         config_ptm                  ;
    logic                               config_ptr                  ;
    logic                               config_tst_ena              ;
    // Status
    logic [2:0]                         status_opmode               ;
    logic                               status_progd_hwset          ;
    logic                               status_progd                ;
    logic                               status_cmdd_hwset           ;
    logic                               status_cmdd                 ;
    // Interrupt Enable
    logic                               progd_int_en                ;
    logic                               cmdd_int_en                 ;
    // Command
    logic                               command_rrdydis             ;
    logic                               command_rrdydis_hwclr       ;
    logic                               command_dstdby              ;
    logic                               command_dstdby_hwclr        ;
    logic                               command_progreq             ;
    logic                               command_progreq_hwclr       ;
    logic                               command_wakeup              ;
    logic                               command_wakeup_hwclr        ;
    // Program Addr
    logic [12:0]                        prog_addr                   ;
    // Program Data
    logic [31:0]                        prog_data                   ;
    // Timing Course (struct)
    t_timing_course                     timing_course               ;
    // OMM Timing (struct)
    t_omm_timing                        omm_timing                  ;
    // Scrambling
    logic [ 3:0]                        scram           [C_OMM_AW]  ;
    // Test Ctrl (struct)
    t_omm_sigs                          test_omm_sigs               ;
    // Test Address
    logic [10:0]                        test_omm_pa                 ;
    // Test Data In
    logic [31:0]                        test_omm_pdin               ;
    // Test Data Out
    logic [31:0]                        test_omm_pdout              ;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Main Controller <-> OMM Controller
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic                               omm_test_en                 ;
    logic [10:0]                        omm_ctrl_addr               ;
    logic [31:0]                        omm_ctrl_wdata              ;
    logic [31:0]                        omm_ctrl_rdata              ;
    logic                               omm_ctrl_write              ;
    logic                               omm_ctrl_req                ;
    logic                               omm_ctrl_gnt                ;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // OTP Memory Macro Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    t_omm_sigs                          omm_sigs                    ;
    logic [10:0]                        omm_pa                      ;
    logic [31:0]                        omm_pdin                    ;
    logic [31:0]                        omm_pdout                   ;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Others
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic                               internal_rst                ;
    logic                               bit_flip_err_mctrl          ;
    logic                               bit_flip_err_omm_ctrl       ;

    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////

    assign bit_flip_err = bit_flip_err_mctrl | bit_flip_err_omm_ctrl;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AHB Crossbar
    ///////////////////////////////////////////////////////////////////////////////////////////
    otpss_ahb_crossbar  otpss_ahb_crossbar_inst (
        // OTPSS AHB Interface
        .ahb_hsel                       (ahb_hsel                   ),
        .ahb_haddr                      (ahb_haddr                  ),
        .ahb_hwrite                     (ahb_hwrite                 ),
        .ahb_hsize                      (ahb_hsize                  ),
        .ahb_htrans                     (ahb_htrans                 ),
        .ahb_hwdata                     (ahb_hwdata                 ),
        .ahb_hrdata                     (ahb_hrdata                 ),
        .ahb_hready                     (ahb_hready                 ),
        // Register Map AHB Interface
        .rm_ahb_hsel                    (rm_ahb_hsel                ),
        .rm_ahb_haddr                   (rm_ahb_haddr               ),
        .rm_ahb_hwrite                  (rm_ahb_hwrite              ),
        .rm_ahb_hsize                   (rm_ahb_hsize               ),
        .rm_ahb_htrans                  (rm_ahb_htrans              ),
        .rm_ahb_hwdata                  (rm_ahb_hwdata              ),
        .rm_ahb_hrdata                  (rm_ahb_hrdata              ),
        .rm_ahb_hready_in               (rm_ahb_hready_in           ),
        .rm_ahb_hready                  (rm_ahb_hready              ),
        // Main Controller AHB Interface
        .mctrl_ahb_hsel                 (mctrl_ahb_hsel             ),
        .mctrl_ahb_haddr                (mctrl_ahb_haddr            ),
        .mctrl_ahb_hwrite               (mctrl_ahb_hwrite           ),
        .mctrl_ahb_hsize                (),
        .mctrl_ahb_htrans               (),
        .mctrl_ahb_hwdata               (),
        .mctrl_ahb_hrdata               (mctrl_ahb_hrdata           ),
        .mctrl_ahb_hready_in            (),
        .mctrl_ahb_hready               (mctrl_ahb_hready           ),
        // Clock and Reset
        .clk_sys                        (clk_sys                    ),
        .rst                            (internal_rst               )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Main Controller
    ///////////////////////////////////////////////////////////////////////////////////////////
    otpss_mctrl # (
        .G_NUM_DMIS                     (G_NUM_DMIS                 ),
        .G_DMI_RIGHTS                   (G_DMI_RIGHTS               ),
        .G_AHB_RIGHTS                   (G_AHB_RIGHTS               ),
        .G_LOCK_KEY                     (G_LOCK_KEY                 )
    )
    otpss_mctrl_inst (
        // Clock and Reset
        .clk_sys                        (clk_sys                    ),
        .rst                            (internal_rst               ),
        // Lock Bus
        .i_lock_bus                     (lock_bus                   ),
        // Memory Interface (master)
        .o_omm_ctrl_addr                (omm_ctrl_addr              ),
        .o_omm_ctrl_wdata               (omm_ctrl_wdata             ),
        .i_omm_ctrl_rdata               (omm_ctrl_rdata             ),
        .o_omm_ctrl_write               (omm_ctrl_write             ),
        .o_omm_ctrl_req                 (omm_ctrl_req               ),
        .i_omm_ctrl_gnt                 (omm_ctrl_gnt               ),
        // Operation mode of OTP (from omm controller)
        .i_opmode                       (status_opmode              ),
        // Status
        .o_sts_progd_hwset              (status_progd_hwset         ),
        .o_sts_cmdd_hwset               (status_cmdd_hwset          ),
        // Config
        .i_test_ena                     (config_tst_ena             ),
        // Command
        .i_cmd_dstdby                   (command_dstdby             ),
        .i_cmd_wakeup                   (command_wakeup             ),
        .i_cmd_rrdydis                  (command_rrdydis            ),
        .i_cmd_progreq                  (command_progreq            ),

        .o_cmd_dstdby_hwclr             (command_dstdby_hwclr       ),
        .o_cmd_wakeup_hwclr             (command_wakeup_hwclr       ),
        .o_cmd_rrdydis_hwclr            (command_rrdydis_hwclr      ),
        .o_cmd_progreq_hwclr            (command_progreq_hwclr      ),
        // Register Programm
        .i_prog_addr                    (prog_addr                  ),
        .i_prog_data                    (prog_data                  ),
        // DMI Interface
        .i_dmi_req                      (dmi_req                    ),
        .o_dmi_gnt                      (dmi_gnt                    ),
        .i_dmi_wdata                    (dmi_wdata                  ),
        .o_dmi_rdata                    (dmi_rdata                  ),
        .i_dmi_address                  (dmi_address                ),
        .i_dmi_opcode                   (dmi_opcode                 ),
        .o_dmi_error                    (dmi_error                  ),
        // AHB Interface
        .i_ahb_hsel                     (mctrl_ahb_hsel             ),
        .i_ahb_hwrite                   (mctrl_ahb_hwrite           ),
        .i_ahb_haddr                    (mctrl_ahb_haddr            ),
        .o_ahb_hrdata                   (mctrl_ahb_hrdata           ),
        .o_ahb_hready                   (mctrl_ahb_hready           ),
        // Others
        .o_test_en                      (omm_test_en                ),
        .scan_mode                      (scan_mode                  ),
        .bit_flip_err                   (bit_flip_err_mctrl         )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // OTP Memory Macro Controller
    ///////////////////////////////////////////////////////////////////////////////////////////
    omm_ctrl omm_ctrl_inst (
        // Clock and Reset
        .clk_sys                        (clk_sys                    ),
        .rst                            (internal_rst               ),
        // Memory Interface (slave)
        .i_addr                         (omm_ctrl_addr              ),
        .i_wdata                        (omm_ctrl_wdata             ),
        .o_rdata                        (omm_ctrl_rdata             ),
        .i_write                        (omm_ctrl_write             ),
        .i_req                          (omm_ctrl_req               ),
        .o_gnt                          (omm_ctrl_gnt               ),
        // Operation mode of OTP
        .o_opmode                       (status_opmode              ),
        // Configuration
        .i_timing_course                (timing_course              ),
        .i_omm_timing                   (omm_timing                 ),
        .i_scram                        (scram                      ),
        .i_omm_ptm                      (config_ptm                 ),
        .i_omm_ptr                      (config_ptr                 ),
        // Command
        .i_cmd_dstdby                   (command_dstdby             ),
        .i_cmd_wakeup                   (command_wakeup             ),
        .i_cmd_rrdydis                  (command_rrdydis            ),
        // Direct OTP Memory Macro Controll (from reg map)
        .i_test_en                      (omm_test_en                ),
        .i_test_omm_pa                  (test_omm_pa                ),
        .i_test_omm_pdin                (test_omm_pdin              ),
        .o_test_omm_pdout               (test_omm_pdout             ),
        .i_test_omm_sigs                (test_omm_sigs              ),
        // OTP Memory Macro Interface
        .o_omm_pa                       (omm_pa                     ),
        .o_omm_pdin                     (omm_pdin                   ),
        .i_omm_pdout                    (omm_pdout                  ),
        .o_omm_sigs                     (omm_sigs                   ),
        // Others
        .rubbish                        (rubbish                    ),
        .bit_flip_err                   (bit_flip_err_omm_ctrl      )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register Map
    ///////////////////////////////////////////////////////////////////////////////////////////
    otp_reg_map otp_reg_map_inst (
        // Clock and Reset
        .clk_sys                        (clk_sys                    ),
        .rst                            (rst                        ),
        .scan_mode                      (scan_mode                  ),
        // AHB Interface
        .ahb_hwdata                     (rm_ahb_hwdata              ),
        .ahb_hsel                       (rm_ahb_hsel                ),
        .ahb_hwrite                     (rm_ahb_hwrite              ),
        .ahb_haddr                      (rm_ahb_haddr               ),
        .ahb_hsize                      (rm_ahb_hsize               ),
        .ahb_htrans                     (rm_ahb_htrans              ),
        .ahb_hready_in                  (rm_ahb_hready_in           ),
        .ahb_hready                     (rm_ahb_hready              ),
        .ahb_hrdata                     (rm_ahb_hrdata              ),
        // HW Write -- Block ID
        .r_block_id_f_id_code_w         (OTPSS_ID_CODE              ),
        .r_block_id_f_rev_code_w        (otpss_rev_code             ),
        // HW Write -- Status
        .r_status_f_opmode_w            (status_opmode              ),
        .r_status_f_progd_hwset         (status_progd_hwset         ),
        .r_status_f_cmdd_hwset          (status_cmdd_hwset          ),
        // HW Write -- Command
        .r_command_f_rrdydis_hwclr      (command_rrdydis_hwclr      ),
        .r_command_f_dstdby_hwclr       (command_dstdby_hwclr       ),
        .r_command_f_progreq_hwclr      (command_progreq_hwclr      ),
        .r_command_f_wakeup_hwclr       (command_wakeup_hwclr       ),
        // HW Write -- Test Data Out
        .r_test_pdout_f_pdout_w         (test_omm_pdout             ),
        // HW Read -- Config
        .r_config_f_ptm_r               (config_ptm                 ),
        .r_config_f_ptr_r               (config_ptr                 ),
        .r_config_f_tst_ena_r           (config_tst_ena             ),
        // HW Read -- Status
        .r_status_f_progd_r             (status_progd               ),
        .r_status_f_cmdd_r              (status_cmdd                ),
        // HW Read -- Interrupt Enable
        .r_int_en_f_progd_int_en_r      (progd_int_en               ),
        .r_int_en_f_cmdd_int_en_r       (cmdd_int_en                ),
        // HW Read -- Command
        .r_command_f_rrdydis_r          (command_rrdydis            ),
        .r_command_f_dstdby_r           (command_dstdby             ),
        .r_command_f_progreq_r          (command_progreq            ),
        .r_command_f_wakeup_r           (command_wakeup             ),
        // HW Read -- Program Address
        .r_prog_addr_f_prog_addr_r      (prog_addr                  ),
        // HW Read -- Program Data
        .r_prog_data_f_prog_data_r      (prog_data                  ),
        // HW Read -- Timing Course
        .r_timing_course                (timing_course              ),
        // HW Read -- OMM Timing
        .r_timing                       (omm_timing                 ),
        // HW Read -- Scrambling
        .r_scram                        (scram                      ),
        // HW Read -- Test Ctrl
        .r_test_ctrl                    (test_omm_sigs              ),
        // HW Read -- Test Address
        .r_test_addr_f_pa_r             (test_omm_pa                ),
        // HW Read -- Test Data In
        .r_test_pdin_f_pdin_r           (test_omm_pdin              )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt Gen.
    ///////////////////////////////////////////////////////////////////////////////////////////
    otpss_int_gen  otpss_int_gen_inst (
        .progd                          (status_progd               ),
        .cmdd                           (status_cmdd                ),
        .progd_int_en                   (progd_int_en               ),
        .cmdd_int_en                    (cmdd_int_en                ),
        .int_otpss                      (int_otpss                  )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Reset Gen.
    ///////////////////////////////////////////////////////////////////////////////////////////
    otpss_rst_gen  otpss_rst_gen_inst (
        .clk_sys                        (clk_sys                    ),
        .rst                            (rst                        ),
        .scan_mode                      (scan_mode                  ),
        .vdd_2v5_en                     (vdd_2v5_en                 ),
        .internal_rst                   (internal_rst               )
    );
    ///////////////////////////////////////////////////////////////////////////////////////////
    // OTP Memory
    ///////////////////////////////////////////////////////////////////////////////////////////
    otpss_otp_mem  otpss_otp_mem_inst (
        .clk_sys                        (clk_sys                    ),
        .rst                            (internal_rst               ),
        .omm_sigs                       (omm_sigs                   ),
        .omm_pa                         (omm_pa                     ),
        .omm_pdin                       (omm_pdin                   ),
        .omm_pdout                      (omm_pdout                  ),
        .PENVDD2_VDD2                   (PENVDD2_VDD2               ),
        .scan_mode                      (scan_mode                  )
    );
    
endmodule