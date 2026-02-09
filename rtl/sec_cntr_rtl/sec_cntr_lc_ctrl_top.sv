/**************************************************************************************************
* Security Center - Life cycle controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_lc_ctrl_top import sec_cntr_pkg::*; import soc_ctrl_pkg::*; #(
        parameter logic [31:0]                  G_LOCK_KEY
    )(

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys,
        input  logic                            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Config
        input  logic [31:0]                     provision_ctrl_w,
        input  logic                            provision_ctrl_we,

        input  logic [31:0]                     provision_val,

        input  logic [13:0]                     t_ppw,

        // Status
        output logic                            status_waiting,
        output logic                            status_rdinpr,
        output logic                            status_prinpr,
        output logic [7:0]                      status_lcstate,

        input  logic [31:0]                     refresh_wait_time,
        output logic [31:0]                     refresh_cnt,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // eFuse interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            efuse0_dout,
        output logic                            efuse0_enb,
        output logic                            efuse0_read,
        output logic                            efuse0_program,
        output logic [2:0]                      efuse0_addr,

        input  logic                            efuse1_dout,
        output logic                            efuse1_enb,
        output logic                            efuse1_read,
        output logic                            efuse1_program,
        output logic [2:0]                      efuse1_addr,

        input  logic                            efuse2_dout,
        output logic                            efuse2_enb,
        output logic                            efuse2_read,
        output logic                            efuse2_program,
        output logic [2:0]                      efuse2_addr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI interface to OTP
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            dmi_req,
        input  logic                            dmi_gnt,
        output logic [31:0]                     dmi_wdata,
        input  logic [31:0]                     dmi_rdata,
        output logic [12:0]                     dmi_address,
        output logic [3:0]                      dmi_opcode,
        input  logic                            dmi_error,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Inputs from pads
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            scan_mode_from_pad,
        input  logic                            flash_test_mode,
        input  logic                            test_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Lock signals for the system
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Scan mode for internal system
        output logic                            scan_mode,

        // Scan mode for scan chain inputs/outputs
        output logic                            scan_mode_scan_en,
        output logic                            scan_mode_scan_clk_slow,
        output logic                            scan_mode_scan_clk_fast,
        output logic                            scan_mode_scan_rst,
        output logic                            scan_mode_scan_spc,
        output logic                            scan_mode_scan_edt,

        output logic                            scan_mode_scan_in_0,
        output logic                            scan_mode_scan_out_0,

        output logic                            scan_mode_scan_in_1,
        output logic                            scan_mode_scan_out_1,

        output logic                            scan_mode_scan_in_2,
        output logic                            scan_mode_scan_out_2,

        output logic                            scan_mode_scan_in_3,
        output logic                            scan_mode_scan_out_3,

        output logic                            scan_mode_scan_in_4,
        output logic                            scan_mode_scan_out_4,

        output logic                            scan_mode_scan_in_5,
        output logic                            scan_mode_scan_out_5,

        // Locking of GPO observation
        output logic                            gpo_0_en,
        output logic                            gpo_1_en,
        output logic                            gpo_2_en,
        output logic                            gpo_3_en,

        // Locking of test features within the system
        output logic [31:0]                     lock_bus,

        // Locking of PUF test features.
        output logic [3:0]                      puf_secure_dft,

        // CPU launch infrastructure
        input  logic [3:0]                      cpuss_fetch_enable_soc_ctrl,
        output logic [3:0]                      cpuss_fetch_enable_gated,

        // TPDI bus
        input  logic                            tpdi_lsu_req,
        input  logic [31:0]                     tpdi_lsu_addr,
        input  logic                            tpdi_lsu_we,
        input  logic [31:0]                     tpdi_lsu_wdata,
        input  logic [3:0]                      tpdi_lsu_be,
        output logic                            tpdi_lsu_gnt,
        output logic                            tpdi_lsu_rvalid,
        output logic [31:0]                     tpdi_lsu_rdata,

        output logic                            tpdi_lsu_gated_req,
        output logic [31:0]                     tpdi_lsu_gated_addr,
        output logic                            tpdi_lsu_gated_we,
        output logic [31:0]                     tpdi_lsu_gated_wdata,
        output logic [3:0]                      tpdi_lsu_gated_be,
        input  logic                            tpdi_lsu_gated_gnt,
        input  logic                            tpdi_lsu_gated_rvalid,
        input  logic [31:0]                     tpdi_lsu_gated_rdata,

        // Flash Test mode signals
        input  logic                            fss_spi_ungated_clk,
        input  logic                            fss_spi_ungated_cs,
        input  logic                            fss_spi_ungated_sdi,
        output logic                            fss_spi_ungated_sdo,
        output logic                            fss_spi_ungated_sdo_flag,

        output logic                            fss_spi_clk,
        output logic                            fss_spi_cs,
        output logic                            fss_spi_sdi,
        input  logic                            fss_spi_sdo,
        input  logic                            fss_spi_sdo_flag,

        // Ext clock gating
        input  logic                            sel_ext_clk,
        output logic                            sel_ext_clk_gated,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            lc_ctrl_alarm
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Life-cycle FSM -> EFuse Control FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                       op_req[3];
    logic                       op_gnt[3];
    logic                       op_program[3];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Life-cycle FSM <-> Virgin gating
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // eFuse status signals
    logic                       efuse_rdata_is_virgin[3];
    logic                       efuse_rdata_is_consistent[3];

    // OTP status signals
    logic                       otp_high_low_is_consistent;
    logic                       otp_high_is_virgin;

    // OTP outputs to Virgin gating
    logic [31:0]                otp_rdata;
    logic                       otp_rdata_low_valid;
    logic                       otp_rdata_high_valid;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Efuse FSMs <-> Virgin gating
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic                       efuse_rdata_bit[3];
    logic [2:0]                 efuse_rdata_addr[3];
    logic                       efuse_rdata_valid[3];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Metal options for eFuse timing
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [7:0]                 t_rpw;
    logic [7:0]                 t_rc_minus_rpw;

    logic [13:0]                t_esp;
    logic [13:0]                t_pi;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bit flips
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                       bit_flip_err_efuse_fsm[3];
    logic                       bit_flip_err_lc_ctrl_fsm;
    logic                       bit_flip_err_virgin_gating;
    logic                       lc_ctrl_alarm_fsm;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Life-cycle controller FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_lc_ctrl_fsm sec_cntr_lc_ctrl_fsm_inst (

        // Clock and reset
        .clk_sys                        (clk_sys),
        .rst                            (rst),

        // Register map interface
        .provision_ctrl_w               (provision_ctrl_w),
        .provision_ctrl_we              (provision_ctrl_we),
        .provision_val                  (provision_val),

        .status_waiting                 (status_waiting),
        .status_rdinpr                  (status_rdinpr),
        .status_prinpr                  (status_prinpr),
        .status_lcstate                 (status_lcstate),

        .refresh_wait_time              (refresh_wait_time),
        .refresh_cnt                    (refresh_cnt),

        // Control of eFuse FSMs
        .op_req                         (op_req),
        .op_gnt                         (op_gnt),
        .op_program                     (op_program),

        // Control/Status to/from Virgin gating
        .efuse_rdata_is_virgin          (efuse_rdata_is_virgin),
        .efuse_rdata_is_consistent      (efuse_rdata_is_consistent),

        .otp_high_low_is_consistent     (otp_high_low_is_consistent),
        .otp_high_is_virgin             (otp_high_is_virgin),

        .otp_rdata                      (otp_rdata),
        .otp_rdata_low_valid            (otp_rdata_low_valid),
        .otp_rdata_high_valid           (otp_rdata_high_valid),

        // DMI interface to OTP
        .dmi_req                        (dmi_req),
        .dmi_gnt                        (dmi_gnt),
        .dmi_wdata                      (dmi_wdata),
        .dmi_rdata                      (dmi_rdata),
        .dmi_address                    (dmi_address),
        .dmi_opcode                     (dmi_opcode),
        .dmi_error                      (dmi_error),

        // Control of CPU execution
        .cpuss_fetch_enable_soc_ctrl    (cpuss_fetch_enable_soc_ctrl),
        .cpuss_fetch_enable_gated       (cpuss_fetch_enable_gated),

        // Others
        .lc_ctrl_alarm_fsm              (lc_ctrl_alarm_fsm),
        .bit_flip_err                   (bit_flip_err_lc_ctrl_fsm)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM for EFuse 0
    ///////////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_efuse_fsm sec_cntr_efuse_fsm_0_inst (

        // Clock and reset
        .clk_sys                        (clk_sys),
        .rst                            (rst),

        // Control interface
        .op_req                         (op_req[0]),
        .op_gnt                         (op_gnt[0]),
        .op_program                     (op_program[0]),

        // Timing configuration
        .t_rpw                          (t_rpw),
        .t_rc_minus_rpw                 (t_rc_minus_rpw),

        .t_esp                          (t_esp),
        .t_ppw                          (t_ppw),
        .t_pi                           (t_pi),

        // Datapath interface
        .program_val                    (provision_val[31:24]),

        .efuse_rdata_bit                (efuse_rdata_bit[0]),
        .efuse_rdata_addr               (efuse_rdata_addr[0]),
        .efuse_rdata_valid              (efuse_rdata_valid[0]),

        // eFuse macro connection
        .efuse_dout                     (efuse0_dout),
        .efuse_enb                      (efuse0_enb),
        .efuse_read                     (efuse0_read),
        .efuse_program                  (efuse0_program),
        .efuse_addr                     (efuse0_addr),

        // Others
        .bit_flip_err                   (bit_flip_err_efuse_fsm[0])
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM for EFuse 1
    ///////////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_efuse_fsm sec_cntr_efuse_fsm_1_inst (

        // Clock and reset
        .clk_sys                        (clk_sys),
        .rst                            (rst),

        // Control interface
        .op_req                         (op_req[1]),
        .op_gnt                         (op_gnt[1]),
        .op_program                     (op_program[1]),

        // Timing configuration
        .t_rpw                          (t_rpw),
        .t_rc_minus_rpw                 (t_rc_minus_rpw),

        .t_esp                          (t_esp),
        .t_ppw                          (t_ppw),
        .t_pi                           (t_pi),

        // Datapath interface
        .program_val                    (provision_val[23:16]),

        .efuse_rdata_bit                (efuse_rdata_bit[1]),
        .efuse_rdata_addr               (efuse_rdata_addr[1]),
        .efuse_rdata_valid              (efuse_rdata_valid[1]),

        // eFuse macro connection
        .efuse_dout                     (efuse1_dout),
        .efuse_enb                      (efuse1_enb),
        .efuse_read                     (efuse1_read),
        .efuse_program                  (efuse1_program),
        .efuse_addr                     (efuse1_addr),

        // Others
        .bit_flip_err                   (bit_flip_err_efuse_fsm[1])
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM for EFuse 2
    ///////////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_efuse_fsm sec_cntr_efuse_fsm_2_inst (

        // Clock and reset
        .clk_sys                        (clk_sys),
        .rst                            (rst),

        // Control interface
        .op_req                         (op_req[2]),
        .op_gnt                         (op_gnt[2]),
        .op_program                     (op_program[2]),

        // Timing configuration
        .t_rpw                          (t_rpw),
        .t_rc_minus_rpw                 (t_rc_minus_rpw),

        .t_esp                          (t_esp),
        .t_ppw                          (t_ppw),
        .t_pi                           (t_pi),

        // Datapath interface
        .program_val                    (provision_val[15:8]),

        .efuse_rdata_bit                (efuse_rdata_bit[2]),
        .efuse_rdata_addr               (efuse_rdata_addr[2]),
        .efuse_rdata_valid              (efuse_rdata_valid[2]),

        // eFuse macro connection
        .efuse_dout                     (efuse2_dout),
        .efuse_enb                      (efuse2_enb),
        .efuse_read                     (efuse2_read),
        .efuse_program                  (efuse2_program),
        .efuse_addr                     (efuse2_addr),

        // Others
        .bit_flip_err                   (bit_flip_err_efuse_fsm[2])
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Gating of test control features
    ///////////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_virgin_gating #(
        .G_LOCK_KEY                     (G_LOCK_KEY)
    ) sec_cntr_virgin_gating_inst (
        // Clock and reset
        .clk_sys                        (clk_sys),
        .rst                            (rst),

        // EFuse readout interfaces
        .efuse_rdata_bit                (efuse_rdata_bit),
        .efuse_rdata_addr               (efuse_rdata_addr),
        .efuse_rdata_valid              (efuse_rdata_valid),

        // OTP readout interfaces
        .otp_rdata                      (otp_rdata),
        .otp_rdata_low_valid            (otp_rdata_low_valid),
        .otp_rdata_high_valid           (otp_rdata_high_valid),

        // Efuse output status signals
        .efuse_rdata_is_virgin          (efuse_rdata_is_virgin),
        .efuse_rdata_is_consistent      (efuse_rdata_is_consistent),

        // OTP status signals
        .otp_high_low_is_consistent     (otp_high_low_is_consistent),
        .otp_high_is_virgin             (otp_high_is_virgin),

        // Config
        .provision_val                  (provision_val),

        // Lock bus driving
        .lock_bus                       (lock_bus),

        // Inputs from pads
        .scan_mode_from_pad             (scan_mode_from_pad),
        .flash_test_mode                (flash_test_mode),
        .test_mode                      (test_mode),

        // Lock signals for the system
        .scan_mode                      (scan_mode),

        .scan_mode_scan_en              (scan_mode_scan_en),
        .scan_mode_scan_clk_slow        (scan_mode_scan_clk_slow),
        .scan_mode_scan_clk_fast        (scan_mode_scan_clk_fast),
        .scan_mode_scan_rst             (scan_mode_scan_rst),
        .scan_mode_scan_spc             (scan_mode_scan_spc),
        .scan_mode_scan_edt             (scan_mode_scan_edt),
        .scan_mode_scan_in_0            (scan_mode_scan_in_0),
        .scan_mode_scan_out_0           (scan_mode_scan_out_0),
        .scan_mode_scan_in_1            (scan_mode_scan_in_1),
        .scan_mode_scan_out_1           (scan_mode_scan_out_1),
        .scan_mode_scan_in_2            (scan_mode_scan_in_2),
        .scan_mode_scan_out_2           (scan_mode_scan_out_2),
        .scan_mode_scan_in_3            (scan_mode_scan_in_3),
        .scan_mode_scan_out_3           (scan_mode_scan_out_3),
        .scan_mode_scan_in_4            (scan_mode_scan_in_4),
        .scan_mode_scan_out_4           (scan_mode_scan_out_4),
        .scan_mode_scan_in_5            (scan_mode_scan_in_5),
        .scan_mode_scan_out_5           (scan_mode_scan_out_5),

        .gpo_0_en                       (gpo_0_en),
        .gpo_1_en                       (gpo_1_en),
        .gpo_2_en                       (gpo_2_en),
        .gpo_3_en                       (gpo_3_en),

        .puf_secure_dft                 (puf_secure_dft),

        .tpdi_lsu_req                   (tpdi_lsu_req),
        .tpdi_lsu_addr                  (tpdi_lsu_addr),
        .tpdi_lsu_we                    (tpdi_lsu_we),
        .tpdi_lsu_wdata                 (tpdi_lsu_wdata),
        .tpdi_lsu_be                    (tpdi_lsu_be),
        .tpdi_lsu_gnt                   (tpdi_lsu_gnt),
        .tpdi_lsu_rvalid                (tpdi_lsu_rvalid),
        .tpdi_lsu_rdata                 (tpdi_lsu_rdata),

        .tpdi_lsu_gated_req             (tpdi_lsu_gated_req),
        .tpdi_lsu_gated_addr            (tpdi_lsu_gated_addr),
        .tpdi_lsu_gated_we              (tpdi_lsu_gated_we),
        .tpdi_lsu_gated_wdata           (tpdi_lsu_gated_wdata),
        .tpdi_lsu_gated_be              (tpdi_lsu_gated_be),
        .tpdi_lsu_gated_gnt             (tpdi_lsu_gated_gnt),
        .tpdi_lsu_gated_rvalid          (tpdi_lsu_gated_rvalid),
        .tpdi_lsu_gated_rdata           (tpdi_lsu_gated_rdata),

        .fss_spi_ungated_clk            (fss_spi_ungated_clk),
        .fss_spi_ungated_cs             (fss_spi_ungated_cs),
        .fss_spi_ungated_sdi            (fss_spi_ungated_sdi),
        .fss_spi_ungated_sdo            (fss_spi_ungated_sdo),
        .fss_spi_ungated_sdo_flag       (fss_spi_ungated_sdo_flag),

        .fss_spi_clk                    (fss_spi_clk),
        .fss_spi_cs                     (fss_spi_cs),
        .fss_spi_sdi                    (fss_spi_sdi),
        .fss_spi_sdo                    (fss_spi_sdo),
        .fss_spi_sdo_flag               (fss_spi_sdo_flag),

        .sel_ext_clk                    (sel_ext_clk),
        .sel_ext_clk_gated              (sel_ext_clk_gated),

        // Others
        .bit_flip_err                   (bit_flip_err_virgin_gating)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Metal options for eFuse timing configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // T_RPW
    mopt_vect #(
        .G_WIDTH        (8),
        .G_VALUE        (EFUSE_T_RPW)
    ) mopt_vect_t_rpw_inst (
        .mopt_val       (t_rpw)
    );

    // T_RC_MINUS_RPW
    mopt_vect #(
        .G_WIDTH        (8),
        .G_VALUE        (EFUSE_T_RC_MINUS_RPW)
    ) mopt_vect_t_rc_minus_rpw_inst (
        .mopt_val       (t_rc_minus_rpw)
    );

    // T_ESP
    mopt_vect #(
        .G_WIDTH        (14),
        .G_VALUE        (EFUSE_T_ESP)
    ) mopt_vect_t_esp_inst (
        .mopt_val       (t_esp)
    );

    // T_PI
    mopt_vect #(
        .G_WIDTH        (14),
        .G_VALUE        (EFUSE_T_PI)
    ) mopt_vect_t_pi_inst (
        .mopt_val       (t_pi)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bit flip error detection
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign lc_ctrl_alarm =
        bit_flip_err_efuse_fsm[0]   |
        bit_flip_err_efuse_fsm[1]   |
        bit_flip_err_efuse_fsm[2]   |
        bit_flip_err_lc_ctrl_fsm    |
        bit_flip_err_virgin_gating  |
        lc_ctrl_alarm_fsm;

endmodule