/**************************************************************************************************
* SPECT CORE DATAPATH
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Datapath of SPECT core. Consists of 5 components:
*   * Arithmetic Unit (ALU) "spect_alu"
*     Includes all calculation units and implements all necessary arithmetic algorithms.
*   * Register File "spect_reg_file"
*     32 256-bit registers.
*   * Intermediate Register "spect_intermediate_reg"
*     512-bit register for intermediate values, e. g., ALU results, private key from handshake
*     for composing 256-bit value out of eight 32-bit words from Memory Subsystem or random
*     value from handshake. Stores secret result when SPECT is in mode IDLE.
*   * Flag Register "spect_flags"
*     Registers for CARRY and ZERO flags.
*   * Selects "spect_dtph_selects"
*     Includes all necessary data selections.
*     Takes care of data flow within the datapath.
*
* This unit does not implement any additional logic.
*
* Inputs:
*   * Gets data from Memory Subsystem "spect_mem_subsystem" on "i_mem_subs_data" port.
*   * Gets immediate value from instruction on "i_imd_val" port.
*   * Gets all control signals from controller "spect_core_ctrl" on "i_dtph_ctrl" port.
*     See "spect_fsm_dtph_ctrl_ret_t" type in spect_pkg.vhd.
*
* Outputs:
*   * Data to Memory Subsystem are on "o_mem_subs_data" port.
*   * State signals for controller are on "o_dtph_state" port. See "spect_dtph_state_ret_t" type
*     in spect_pkg.vhd.
*
* Protocol for operation:
*   Does not have any. Is controlled by "spect_core_ctrl" via control signals specified in
*   "spect_fsm_dtph_ctrl_ret_t" record type.
*
**************************************************************************************************/

module spect_core_dtph
    import spect_pkg::*;
    import spect_dtph_pkg::*;
    import spect_alu_pkg::*;
(
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                            clk_sys                     ,
    input  logic                            rst                         ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Memory Subsystem Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [31:0]                     i_mem_subs_data             ,
    output logic [31:0]                     o_mem_subs_data             ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // KBUS, RBUS, EMEM Interfaces
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [31:0]                     i_kbus_rdata                ,
    output logic [31:0]                     o_kbus_wdata                ,
    input  logic                            i_kbus_error                ,

    input  logic [31:0]                     i_rbus_rdata                ,

    input  logic [31:0]                     i_emem_rdata                ,
    output logic [31:0]                     o_emem_wdata                ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Control Interface from spect_core_ctrl
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [11:0]                     i_imd_val                   ,
    input  spect_fsm_dtph_ctrl_ret_t        i_dtph_ctrl                 ,
    input  spect_fsm_flags_we_t             i_flags_we                  ,
    input  spect_fsm_flags_prchg_en_t       i_flags_prchg_en            ,
    output spect_dtph_state_ret_t           o_dtph_state                ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register File Scrambling Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                            i_reg_file_scram_init       ,
    output logic                            o_reg_file_scram_init_hwclr ,
    input  logic                            i_reg_file_scram_en         ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Other
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                            scan_mode                   ,
    output logic                            bit_flip_error              ,
    input  logic [31:0]                     rubbish                     ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // MBIST Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [1:0]                      mbist_en                    ,
    input  logic [1:0]                      mbist_clk                   ,
    input  logic [1:0]                      mbist_cs                    ,
    input  logic                            mbist_write                 ,
    input  logic [4:0]                      mbist_addr                  ,
    input  logic [127:0]                    mbist_wdata                 ,
    output logic [255:0]                    mbist_rdata
);

    logic [255:0]           from_reg_file_data;

    alu_in_reg_values_ret_t alu_in;
    logic [511:0]           alu_res;

    intr_reg_write_mode_t   alu_intr_reg_ctrl_mode;
    logic [1:0]             alu_intr_reg_ctrl_write;

    logic [511:0]           to_inter_reg_val;
    logic [255:0]           from_inter_reg_val;
    intr_reg_ctrl_ret_t     inter_reg_ctrl;

    logic [31:0]            output_data;

    logic                   alu_flag_c;
    logic                   alu_flag_z;

    logic                   alu_clk;

    logic                   r_reg_file_scram_init;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // ARITHMETIC UNIT
    ///////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE    ("BYPASS")
    ) alu_clk_gate_inst (
        .clk_en                     (i_dtph_ctrl.alu_clk_en),
        .clk_in                     (clk_sys),
        .tst_en                     (scan_mode),
        .clk_out                    (alu_clk)
    );

    spect_alu spect_dtph_alu_inst (
        .clk_sys                    (alu_clk),
        .rst                        (rst),
        .i_alu_in                   (alu_in),
        .i_alu_op                   (i_dtph_ctrl.alu_op),
        .i_alu_op_we                (i_dtph_ctrl.alu_op_we),
        .o_alu_res                  (alu_res),
        .i_alu_in_reg_ctrl_we       (i_dtph_ctrl.alu_in_reg_we),
        .i_alu_in_reg_prchg_en      (i_dtph_ctrl.alu_in_reg_prchg_en),
        .o_alu_intr_reg_ctrl_mode   (alu_intr_reg_ctrl_mode),
        .o_alu_intr_reg_ctrl_write  (alu_intr_reg_ctrl_write),
        .o_alu_flag_c               (alu_flag_c),
        .o_alu_flag_z               (alu_flag_z),
        .i_alu_start                (i_dtph_ctrl.alu_start),
        .o_alu_done                 (o_dtph_state.alu_done),
        .scan_mode                  (scan_mode),
        .bit_flip_error             (bit_flip_error),
        .rubbish                    (rubbish)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // REGISTER FILE
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_reg_file spect_dtph_reg_file_inst (
        .clk_sys                    (clk_sys),
        .rst                        (rst),
        .i_address                  (i_dtph_ctrl.reg_file_addr),
        .i_write                    (i_dtph_ctrl.reg_file_wr),
        .i_read                     (i_dtph_ctrl.reg_file_rd),
        .i_data                     (from_inter_reg_val),
        .o_data                     (from_reg_file_data),
        .scram_init                 (i_reg_file_scram_init),
        .scram_en                   (i_reg_file_scram_en),
        .precharge_en               (i_dtph_ctrl.reg_file_precharge_en),
        .rubbish                    (rubbish),
        // DFT
        .scan_mode                  (scan_mode),
        .mbist_en                   (mbist_en),
        .mbist_clk                  (mbist_clk),
        .mbist_cs                   (mbist_cs),
        .mbist_write                (mbist_write),
        .mbist_addr                 (mbist_addr),
        .mbist_wdata                (mbist_wdata),
        .mbist_rdata                (mbist_rdata)
    );

    assign o_dtph_state.from_regfile = from_reg_file_data[15:0];

    ///////////////////////////////////////////////////////////////////////////////////////////
    // INTERMEDIATE REGISTER
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_intermediate_reg spect_dtph_intermediate_reg_inst (
        .clk_sys                    (clk_sys),
        .rst                        (rst),
        .i_intr_reg_val             (to_inter_reg_val),
        .o_intr_reg_val             (from_inter_reg_val),
        .i_intr_reg_ctrl            (inter_reg_ctrl),
        .i_intr_reg_prchg_en        (i_dtph_ctrl.inter_reg_prchg_en),
        .rubbish                    (rubbish)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // FLAG REGISTERS
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_flag_reg spect_dtph_flag_z_inst (
        .clk_sys                    (clk_sys),
        .rst                        (rst),
        .i_flag                     (alu_flag_z),
        .o_flag                     (o_dtph_state.flag_z),
        .i_we                       (i_flags_we.z_we),
        .i_prchg_en                 (i_flags_prchg_en.z_en),
        .rubbish                    (rubbish[0])
    );

    spect_flag_reg spect_dtph_flag_c_inst (
        .clk_sys                    (clk_sys),
        .rst                        (rst),
        .i_flag                     (alu_flag_c),
        .o_flag                     (o_dtph_state.flag_c),
        .i_we                       (i_flags_we.c_we),
        .i_prchg_en                 (i_flags_prchg_en.c_en),
        .rubbish                    (rubbish[1])
    );

    spect_flag_reg spect_dtph_flag_e_inst (
        .clk_sys                    (clk_sys),
        .rst                        (rst),
        .i_flag                     (i_kbus_error),
        .o_flag                     (o_dtph_state.flag_e),
        .i_we                       (i_flags_we.e_we),
        .i_prchg_en                 (i_flags_prchg_en.e_en),
        .rubbish                    (rubbish[2])
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SELECTS
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_core_dtph_selects spect_core_dtph_selects_inst (
        // SELECT SIGNALS
        .i_output_index             (i_dtph_ctrl.output_index),
        .i_to_inter_reg_select      (i_dtph_ctrl.to_inter_reg_sel),
        .i_inter_reg_ctrl_select    (i_dtph_ctrl.inter_reg_ctrl_sel),
        .i_to_alu_select            (i_dtph_ctrl.to_alu_sel),
        // VALUES TO SELECT FROM
        .i_from_alu                 (alu_res),
        .i_from_mem_subs            (i_mem_subs_data),
        .i_from_reg_file            (from_reg_file_data),
        .i_kbus_rdata               (i_kbus_rdata),
        .i_rbus_rdata               (i_rbus_rdata),
        .i_emem_rdata               (i_emem_rdata),
        .i_imd_val                  (i_imd_val),
        // CONTROL SIGNALS TO SELECT FORM
        .i_from_controller_ctrl     (i_dtph_ctrl.inter_reg_ctrl),
        .i_from_alu_ctrl_mode       (alu_intr_reg_ctrl_mode),
        .i_from_alu_ctrl_write      (alu_intr_reg_ctrl_write),
        // SELECTED VALUES AND CONTROL SIGNALS
        .o_inter_reg_ctrl           (inter_reg_ctrl),
        .o_to_inter_reg             (to_inter_reg_val),
        .o_to_alu_b                 (alu_in.b),
        .o_to_alu_m                 (alu_in.m),
        .o_output_data              (output_data)
    );

    assign alu_in.a = from_reg_file_data;
    assign alu_in.h = from_reg_file_data;

    assign o_mem_subs_data = output_data;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // WDATA REGISTERS FOR KBUS AND EMEM INTERFACES
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Input data of these two registers are the same, but the difference is when the input is
    // enabled or when the registers are reset. It needs to be ensured that synthesis tool
    // does not merge these two registers.
    ///////////////////////////////////////////////////////////////////////////////////////////
    spect_ifc_reg spect_dtph_kbus_wdata_reg_inst (
        .clk_sys                    (clk_sys),
        .rst                        (rst),
        .i_data                     (output_data),
        .rubbish                    (rubbish),
        .i_en                       (i_dtph_ctrl.kbus_wdata_en),
        .i_prchg_en                 (i_dtph_ctrl.kbus_wdata_prchg_en),
        .o_data                     (o_kbus_wdata)
    );

    spect_ifc_reg spect_dtph_emem_wdata_reg_inst (
        .clk_sys                    (clk_sys),
        .rst                        (rst),
        .i_data                     (output_data),
        .rubbish                    (rubbish),
        .i_en                       (i_dtph_ctrl.emem_wdata_en),
        .i_prchg_en                 (i_dtph_ctrl.emem_wdata_prchg_en),
        .o_data                     (o_emem_wdata)
    );

    always_ff @( posedge clk_sys or posedge rst ) begin : reg_file_scram_init_reg_proc
        if (rst) begin
            r_reg_file_scram_init <= 1'b0;
        end
        else begin
            r_reg_file_scram_init <= i_reg_file_scram_init;
        end
    end

    assign o_reg_file_scram_init_hwclr = r_reg_file_scram_init;

endmodule