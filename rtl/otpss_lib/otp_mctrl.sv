/**************************************************************************************************
* OTP Subsystem Main Controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module otpss_mctrl import otpss_pkg::*; #(
        parameter int                   G_NUM_DMIS                  ,
        parameter logic [2047:0]        G_DMI_RIGHTS [G_NUM_DMIS]   ,
        parameter logic [2047:0]        G_AHB_RIGHTS                ,
        parameter logic [  31:0]        G_LOCK_KEY
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys                     ,
        input  logic                    rst                         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Lock Bus
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]             i_lock_bus                  ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Memory Interface (master)
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [10:0]             o_omm_ctrl_addr             ,
        output logic [31:0]             o_omm_ctrl_wdata            ,
        input  logic [31:0]             i_omm_ctrl_rdata            ,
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
        // Config
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_test_ena                  ,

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
        // Register Programm
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [12:0]             i_prog_addr                 ,
        input  logic [31:0]             i_prog_data                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_dmi_req     [G_NUM_DMIS]  ,
        output logic                    o_dmi_gnt     [G_NUM_DMIS]  ,
        input  logic [31:0]             i_dmi_wdata   [G_NUM_DMIS]  ,
        output logic [31:0]             o_dmi_rdata   [G_NUM_DMIS]  ,
        input  logic [31:0]             i_dmi_address [G_NUM_DMIS]  ,
        input  logic [ 3:0]             i_dmi_opcode  [G_NUM_DMIS]  ,
        output logic                    o_dmi_error   [G_NUM_DMIS]  ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_ahb_hsel                  ,
        input  logic                    i_ahb_hwrite                ,
        input  logic [12:0]             i_ahb_haddr                 ,
        output logic [31:0]             o_ahb_hrdata                ,
        output logic                    o_ahb_hready                ,
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    o_test_en                   ,
        input  logic                    scan_mode                   ,
        output logic                    bit_flip_err
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DMI Interface from DMI Arbiter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                               dmi_mctrl_req               ;
    logic                               dmi_mctrl_gnt               ;
    logic [31:0]                        dmi_mctrl_wdata             ;
    logic [31:0]                        dmi_mctrl_rdata             ;
    logic [31:0]                        dmi_mctrl_address           ;
    logic [ 3:0]                        dmi_mctrl_opcode            ;
    logic                               dmi_mctrl_error             ;

    logic [$clog2(G_NUM_DMIS)-1:0]      dmi_mctrl_req_idx           ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Mem Interface from AHB Slave
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [12:0]                        ahb_addr                    ;
    logic                               ahb_req                     ;
    logic                               ahb_gnt                     ;
    
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Authorization
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                               ahb_auth_r                  ;
    logic                               ahb_auth_w                  ;
    logic                               dmi_auth                    ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM <-> Datapath
    ///////////////////////////////////////////////////////////////////////////////////////////////
    t_master_sel                        master_sel                  ;
    logic                               ahb_rdata_rst               ;
    logic                               ahb_rdata_ce                ;
    logic                               dmi_wdata_ce                ;
    logic                               dmi_output_ce               ;
    logic                               dmi_rdata_ce                ;
    logic                               dmi_rdata_clr               ;
    logic                               dmi_gnt                     ;
    logic                               dmi_error                   ;
    logic                               dmi_last_ce                 ;
    logic                               dmi_last_eq                 ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DMI Arbiter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    otpss_mctrl_dmi_arbiter # (
        .G_NUM_DMIS(G_NUM_DMIS)
    )
    otpss_mctrl_dmi_arbiter_inst (
        // Clock and Reset
        .clk_sys                        (clk_sys                    ),
        .rst                            (rst                        ),
        // DMI Master Interface
        .i_master_dmi_req               (i_dmi_req                  ),
        .o_master_dmi_gnt               (o_dmi_gnt                  ),
        .i_master_dmi_wdata             (i_dmi_wdata                ),
        .o_master_dmi_rdata             (o_dmi_rdata                ),
        .i_master_dmi_address           (i_dmi_address              ),
        .i_master_dmi_opcode            (i_dmi_opcode               ),
        .o_master_dmi_error             (o_dmi_error                ),
        // DMI Slave Interface
        .o_slave_dmi_req                (dmi_mctrl_req              ),
        .i_slave_dmi_gnt                (dmi_mctrl_gnt              ),
        .o_slave_dmi_wdata              (dmi_mctrl_wdata            ),
        .i_slave_dmi_rdata              (dmi_mctrl_rdata            ),
        .o_slave_dmi_address            (dmi_mctrl_address          ),
        .o_slave_dmi_opcode             (dmi_mctrl_opcode           ),
        .i_slave_dmi_error              (dmi_mctrl_error            ),
        // DMI Master Index
        .o_slave_dmi_req_idx            (dmi_mctrl_req_idx          )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DMI Arbiter instance
    ///////////////////////////////////////////////////////////////////////////////////////////////
    otpss_mctrl_ahb_slave  otpss_mctrl_ahb_slave_inst (
        // Clock and Reset
        .clk_sys                        (clk_sys                    ),
        .rst                            (rst                        ),
        // AHB Interface (slave, read only, controll only)
        .i_ahb_hsel                     (i_ahb_hsel                 ),
        .i_ahb_hwrite                   (i_ahb_hwrite               ),
        .i_ahb_haddr                    (i_ahb_haddr                ),
        .o_ahb_hready                   (o_ahb_hready               ),
        // Memory Interface (master, read only, controll only)
        .o_addr                         (ahb_addr                   ),
        .o_req                          (ahb_req                    ),
        .i_gnt                          (ahb_gnt                    ),
        // OTPSS Operation Mode
        .i_opmode                       (i_opmode                   )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Firewall
    ///////////////////////////////////////////////////////////////////////////////////////////////
    otpss_ctrl_firewall # (
        .G_NUM_DMIS                     (G_NUM_DMIS                 ),
        .G_DMI_RIGHTS                   (G_DMI_RIGHTS               ),
        .G_AHB_RIGHTS                   (G_AHB_RIGHTS               ),
        .G_LOCK_KEY                     (G_LOCK_KEY                 )
    )
    otpss_ctrl_firewall_inst (
        // Lock Bus Value
        .i_lock_bus                     (i_lock_bus                 ),
        // Adresses (dmi, ahb read, ahb write), DMI index, Test enable
        .i_ahb_addr                     (ahb_addr                   ),
        .i_dmi_req_idx                  (dmi_mctrl_req_idx          ),
        .i_dmi_address                  (dmi_mctrl_address          ),
        .i_prog_addr                    (i_prog_addr                ),
        .i_test_en                      (i_test_ena                 ),
        //  Authorization and Test enable pass
        .o_ahb_auth_r                   (ahb_auth_r                 ),
        .o_ahb_auth_w                   (ahb_auth_w                 ),
        .o_dmi_auth                     (dmi_auth                   ),
        .o_test_en                      (o_test_en                  )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Main Controller FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    otpss_mctrl_fsm otpss_mctrl_fsm_inst (
        // Clock and Reset
        .clk_sys                        (clk_sys                    ),
        .rst                            (rst                        ),
        // OMM Controller Interface
        .o_omm_ctrl_write               (o_omm_ctrl_write           ),
        .o_omm_ctrl_req                 (o_omm_ctrl_req             ),
        .i_omm_ctrl_gnt                 (i_omm_ctrl_gnt             ),
        // Operation mode of OTP (from OMM Controller)
        .i_opmode                       (i_opmode                   ),
        // Status
        .o_sts_progd_hwset              (o_sts_progd_hwset          ),
        .o_sts_cmdd_hwset               (o_sts_cmdd_hwset           ),
        // Command
        .i_cmd_dstdby                   (i_cmd_dstdby               ),
        .i_cmd_wakeup                   (i_cmd_wakeup               ),
        .i_cmd_rrdydis                  (i_cmd_rrdydis              ),
        .i_cmd_progreq                  (i_cmd_progreq              ),

        .o_cmd_dstdby_hwclr             (o_cmd_dstdby_hwclr         ),
        .o_cmd_wakeup_hwclr             (o_cmd_wakeup_hwclr         ),
        .o_cmd_rrdydis_hwclr            (o_cmd_rrdydis_hwclr        ),
        .o_cmd_progreq_hwclr            (o_cmd_progreq_hwclr        ),
        // DMI Interface
        .i_dmi_req                      (dmi_mctrl_req              ),
        .o_dmi_gnt                      (dmi_gnt                    ),
        .i_dmi_last_eq                  (dmi_last_eq                ),
        .i_dmi_opcode                   (dmi_mctrl_opcode           ),
        .o_dmi_error                    (dmi_error                  ),
        // AHB Read Request
        .i_ahb_req                      (ahb_req                    ),
        .o_ahb_gnt                      (ahb_gnt                    ),
        // Authorization
        .i_dmi_auth                     (dmi_auth                   ),
        .i_ahb_auth_r                   (ahb_auth_r                 ),
        .i_ahb_auth_w                   (ahb_auth_w                 ),
        // Datapath Contrroll
        .o_ahb_rdata_rst                (ahb_rdata_rst              ),
        .o_ahb_rdata_ce                 (ahb_rdata_ce               ),
        .o_dmi_wdata_ce                 (dmi_wdata_ce               ),
        .o_dmi_last_ce                  (dmi_last_ce                ),
        .o_dmi_output_ce                (dmi_output_ce              ),
        .o_dmi_rdata_ce                 (dmi_rdata_ce               ),
        .o_dmi_rdata_clr                (dmi_rdata_clr              ),
        .o_master_sel                   (master_sel                 ),
        // Bit flip
        .bit_flip_err                   (bit_flip_err               )

    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Main Controller Datapath
    ///////////////////////////////////////////////////////////////////////////////////////////////
    otpss_mctrl_datapath # (
        .G_NUM_DMIS(G_NUM_DMIS)
    )
    otpss_mctrl_datapath_inst (
        // Clock and Reset
        .clk_sys                        (clk_sys                    ),
        .rst                            (rst                        ),
        // OMM Controller Interface (master)
        .o_omm_ctrl_addr                (o_omm_ctrl_addr            ),
        .o_omm_ctrl_wdata               (o_omm_ctrl_wdata           ),
        .i_omm_ctrl_rdata               (i_omm_ctrl_rdata           ),
        // DMI Interface
        .o_dmi_mctrl_gnt                (dmi_mctrl_gnt              ),
        .i_dmi_mctrl_wdata              (dmi_mctrl_wdata            ),
        .o_dmi_mctrl_rdata              (dmi_mctrl_rdata            ),
        .i_dmi_mctrl_address            (dmi_mctrl_address[12:0]    ),
        .o_dmi_mctrl_error              (dmi_mctrl_error            ),
        .i_dmi_mctrl_req_idx            (dmi_mctrl_req_idx          ),
        // AHB / Register Interface
        .i_ahb_addr                     (ahb_addr                   ),
        .o_ahb_rdata                    (o_ahb_hrdata               ),
        .i_prog_addr                    (i_prog_addr                ),
        .i_prog_data                    (i_prog_data                ),
        // FSM Interface
        .i_master_sel                   (master_sel                 ),
        .i_ahb_rdata_rst                (ahb_rdata_rst              ),
        .i_ahb_rdata_ce                 (ahb_rdata_ce               ),
        .i_dmi_wdata_ce                 (dmi_wdata_ce               ),
        .i_dmi_output_ce                (dmi_output_ce              ),
        .i_dmi_rdata_ce                 (dmi_rdata_ce               ),
        .i_dmi_rdata_clr                (dmi_rdata_clr              ),
        .i_dmi_gnt                      (dmi_gnt                    ),
        .i_dmi_error                    (dmi_error                  ),
        .i_dmi_last_ce                  (dmi_last_ce                ),
        .o_dmi_last_eq                  (dmi_last_eq                ),
        // Others
        .scan_mode                      (scan_mode                  )
    );    
    
endmodule