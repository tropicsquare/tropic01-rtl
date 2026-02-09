/**************************************************************************************************
* SPECT TOP
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module spect_top
    import spect_pkg::*;
    import spect_ctrl_pkg::*;
    import spect_dtph_pkg::*;
    import spect_alu_pkg::*;
    import spect_inst_parse_pkg::*;
    import spect_instruction_pkg::*;
#(
    parameter int       G_RAR_DEPTH             = 4,
    parameter           G_CONST_ROM_PATH        = "",
    parameter int       G_INSTR_PARITY_CHECK_EN = 2,  // 1 odd parity, 2 even parity, else no parity check
    parameter int       G_EMEM_IN_DEPTH         = 36, // Max 64
    parameter int       G_EMEM_OUT_DEPTH        = 32  // Max 64
) (
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               rst,
    input   logic                               clk_sys,
    input   logic                               clk_sys_stealed,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AHB bus
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               hsel,
    input   logic                               hwrite,
    input   logic [C_ADDR_WIDTH-1 : 0]          haddr,
    input   logic [31:0]                        hwdata,
    output  logic [31:0]                        hrdata,
    input   logic [2:0]                         hsize,
    input   logic                               hready_in,
    output  logic                               hready,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Interrupts
    ///////////////////////////////////////////////////////////////////////////////////////////
    output  logic                               int_spect_done,
    output  logic                               int_spect_err,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // CPU boot address
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic [15:0]                        spect_start_addr,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // KBUS Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               spect_kbus_gnt,
    output  logic                               spect_kbus_req,
    input   logic                               spect_kbus_error,
    output  logic [3:0]                         spect_kbus_opcode,
    output  logic [7:0]                         spect_kbus_slot,
    output  logic [7:0]                         spect_kbus_type,
    output  logic [7:0]                         spect_kbus_offset,
    input   logic [31:0]                        spect_kbus_rdata,
    output  logic [31:0]                        spect_kbus_wdata,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // RBUS Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               spect_rbus_gnt,
    output  logic                               spect_rbus_req,
    output  logic                               spect_rbus_fresh,
    input   logic [31:0]                        spect_rbus_rdata,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // EMEM Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               spect_emem_gnt,
    output  logic                               spect_emem_req,
    output  logic                               spect_emem_write,
    input   logic [31:0]                        spect_emem_rdata,
    output  logic [31:0]                        spect_emem_wdata,
    output  logic [7:0]                         spect_emem_addr,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // DFT + MBIST Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               scan_mode,
    input   logic [5:0]                         spect_mbist_en,
    input   logic [5:0]                         spect_mbist_clk,
    input   logic [5:0]                         spect_mbist_cs,
    input   logic                               spect_mbist_write,
    input   logic [C_MBIST_ADDR_WIDTH-1 : 0]    spect_mbist_addr,
    input   logic [C_MBIST_WDATA_WIDTH-1 : 0]   spect_mbist_wdata,
    output  logic [C_MBIST_RDATA_WIDTH-1 : 0]   spect_mbist_rdata,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Other
    ///////////////////////////////////////////////////////////////////////////////////////////
    output  logic                               bit_flip_error,   // fault injection detect
    input   logic [3:0]                         spect_rev_code,   // Revision code entry
    input   logic [31:0]                        rubbish,          // entropy for precharge

    // Instruction Done (for verification only)
    output  logic                               spect_inst_done
);

    // CTRL - DTPH
    logic [11:0]                                imd_val;
    spect_fsm_dtph_ctrl_ret_t                   dtph_ctrl;
    spect_dtph_state_ret_t                      dtph_state;

    // MEM SUBS - DTPH
    logic [31:0]                                from_mem_subs_data;
    logic [31:0]                                to_mem_subs_data;

    // CTRL - MEM SUBS
    logic                                       status_done_r;
    logic                                       status_err_r;
    logic                                       int_ena_int_done_en_r;
    logic                                       int_ena_int_err_en_r;
    logic                                       status_err_hwset;
    logic                                       status_done_hwset;
    logic                                       status_idle_w;
    logic                                       command_start_hwclr;
    logic                                       command_start_r;

    logic                                       config_rf_scram_init_r;
    logic                                       config_rf_scram_init_gated;
    logic                                       config_rf_scram_init_hwclr;
    logic                                       config_rf_scram_en_r;

    logic                                       memsub_read;
    logic                                       memsub_write;
    logic                                       memsub_inst_read;
    logic [C_INST_RAM_ADDR_WIDTH+1 : 0]         inst_addr;
    logic [C_ADDR_WIDTH-1 : 0]                  addr;

    logic [31:0] instruction;
    logic [C_INST_RAM_ADDR_WIDTH+1 : 0]         start_addr_real;

    logic                                       d_bit_flip_error;
    logic                                       r_bit_flip_error;

    spect_fsm_flags_we_t                        dtph_flags_we;
    spect_fsm_flags_prchg_en_t                  flags_prchg_en;

    logic [255:0]                               mbist_rdata_dtph;
    logic [127:0]                               mbist_rdata_mems;

    // SOFT RESET
    logic                                       command_soft_reset_r;
    logic                                       r_rst; // actual reset signal for submodules

    assign start_addr_real = spect_start_addr[C_INST_RAM_ADDR_WIDTH+1 : 0];
    // For spect_inst_done, if it's for verification, direct assignment is fine
    assign spect_inst_done = (((memsub_inst_read == 1'b1) && (inst_addr != start_addr_real)) ||
                              (status_done_hwset == 1'b1) ||
                              (status_err_hwset == 1'b1));


    // SOFT RESET REGISTER
    // Register COMAND[SOFT_RESET] signal
    spect_soft_reset #(
        .G_RST_VALUE (1'b1)
    ) soft_reset_inst (
        .clk                            (clk_sys                                ),
        .rst                            (rst                                    ),
        .tst_en                         (scan_mode                              ),
        .d                              (command_soft_reset_r                   ),
        .q                              (r_rst                                  )
    );

    // SPECT CORE DATAPATH
    spect_core_dtph spect_core_dtph_inst (
        .clk_sys                        (clk_sys_stealed                        ),
        .rst                            (r_rst                                  ),

        .i_mem_subs_data                (from_mem_subs_data                     ),
        .o_mem_subs_data                (to_mem_subs_data                       ),
        .i_imd_val                      (imd_val                                ),

        .i_kbus_rdata                   (spect_kbus_rdata                       ),
        .i_rbus_rdata                   (spect_rbus_rdata                       ),
        .i_emem_rdata                   (spect_emem_rdata                       ),

        .o_kbus_wdata                   (spect_kbus_wdata                       ),
        .i_kbus_error                   (spect_kbus_error                       ),
        .o_emem_wdata                   (spect_emem_wdata                       ),

        .i_dtph_ctrl                    (dtph_ctrl                              ),
        .i_flags_we                     (dtph_flags_we                          ),
        .i_flags_prchg_en               (flags_prchg_en                         ),
        .o_dtph_state                   (dtph_state                             ),

        .i_reg_file_scram_init          (config_rf_scram_init_gated             ),
        .o_reg_file_scram_init_hwclr    (config_rf_scram_init_hwclr             ),
        .i_reg_file_scram_en            (config_rf_scram_en_r                   ),

        .scan_mode                      (scan_mode                              ),
        .bit_flip_error                 (d_bit_flip_error                       ),
        .rubbish                        (rubbish                                ),
        // MBIST port
        .mbist_en                       (spect_mbist_en[5:4]                    ),
        .mbist_clk                      (spect_mbist_clk[5:4]                   ),
        .mbist_cs                       (spect_mbist_cs[5:4]                    ),
        .mbist_write                    (spect_mbist_write                      ),
        .mbist_addr                     (spect_mbist_addr[4:0]                  ),
        .mbist_wdata                    (spect_mbist_wdata                      ),
        .mbist_rdata                    (mbist_rdata_dtph                       )
    );

    // SPECT CORE CONTROLLER
    spect_core_ctrl #(
        .G_RAR_DEPTH                    (G_RAR_DEPTH                            ),
        .G_INST_RAM_ADDR_WIDTH          (C_INST_RAM_ADDR_WIDTH+2                ),
        .G_INSTR_PARITY_CHECK_EN        (G_INSTR_PARITY_CHECK_EN                ),
        .G_EMEM_IN_DEPTH                (G_EMEM_IN_DEPTH                        ),
        .G_EMEM_OUT_DEPTH               (G_EMEM_OUT_DEPTH                       )
    ) spect_core_ctrl_inst (
        .clk_sys                        (clk_sys_stealed                        ),
        .rst                            (r_rst                                  ),

        .i_instruction                  (instruction                            ),

        .i_dtph_state                   (dtph_state                             ),
        .o_dtph_ctrl                    (dtph_ctrl                              ),
        .o_dtph_flags_we                (dtph_flags_we                          ),
        .o_dtph_flags_prchg_en          (flags_prchg_en                         ),
        .o_dtph_immediate               (imd_val                                ),

        .o_memsub_read                  (memsub_read                            ),
        .o_memsub_write                 (memsub_write                           ),
        .o_memsub_inst_read             (memsub_inst_read                       ),
        .o_inst_addr                    (inst_addr                              ),
        .o_addr                         (addr                                   ),

        .i_start_addr                   (start_addr_real                        ),

        .i_status_done_r                (status_done_r                          ),
        .i_status_err_r                 (status_err_r                           ),
        .i_int_ena_int_done_en_r        (int_ena_int_done_en_r                  ),
        .i_int_ena_int_err_en_r         (int_ena_int_err_en_r                   ),

        .o_status_done_hwset            (status_done_hwset                      ),
        .o_status_err_hwset             (status_err_hwset                       ),
        .o_status_idle_w                (status_idle_w                          ),
        .o_command_start_hwclr          (command_start_hwclr                    ),
        .i_command_start_r              (command_start_r                        ),

        .o_int_done                     (int_spect_done                         ),
        .o_int_err                      (int_spect_err                          ),

        .i_kbus_gnt                     (spect_kbus_gnt                         ),
        .i_rbus_gnt                     (spect_rbus_gnt                         ),
        .i_emem_gnt                     (spect_emem_gnt                         ),

        .o_kbus_req                     (spect_kbus_req                         ),
        .o_kbus_opcode                  (spect_kbus_opcode                      ),
        .o_kbus_slot                    (spect_kbus_slot                        ),
        .o_kbus_type                    (spect_kbus_type                        ),
        .o_kbus_offset                  (spect_kbus_offset                      ),

        .o_rbus_req                     (spect_rbus_req                         ),
        .o_rbus_fresh                   (spect_rbus_fresh                       ),

        .o_emem_req                     (spect_emem_req                         ),
        .o_emem_write                   (spect_emem_write                       ),

        .scan_mode                      (scan_mode                              ),
        .bit_flip_error                 (d_bit_flip_error                       )
    );

    // gate Reg. File scrambling init when SPECT is not in IDLE
    assign config_rf_scram_init_gated = config_rf_scram_init_r & status_idle_w;

    // SPECT MEMORY SUBSYSTEM
    spect_mem_subsystem #(
        .G_CONST_ROM_PATH               (G_CONST_ROM_PATH                       ),
        .G_INST_RAM_ADDR_WIDTH          (C_INST_RAM_ADDR_WIDTH+2                )
    ) mem_subs_inst (
        .clk_sys                        (clk_sys                                ),
        .clk_sys_stealed                (clk_sys_stealed                        ),
        .rst                            (r_rst                                  ),

        .i_spect_read                   (memsub_read                            ),
        .i_spect_write                  (memsub_write                           ),
        .i_spect_inst_read              (memsub_inst_read                       ),
        .i_spect_addr                   (addr                                   ),
        .i_spect_inst_addr              (inst_addr                              ),
        .o_instruction                  (instruction                            ),
        .i_dtph_data                    (to_mem_subs_data                       ),
        .o_dtph_data                    (from_mem_subs_data                     ),

        .i_command_start_hwclr          (command_start_hwclr                    ),
        .o_command_start_r              (command_start_r                        ),
        .o_command_soft_reset_r         (command_soft_reset_r                   ),

        .i_status_idle_w                (status_idle_w                          ),
        .i_status_done_hwset            (status_done_hwset                      ),
        .o_status_done_r                (status_done_r                          ),
        .i_status_err_hwset             (status_err_hwset                       ),
        .o_status_err_r                 (status_err_r                           ),

        .o_int_ena_int_done_en_r        (int_ena_int_done_en_r                  ),
        .o_int_ena_int_err_en_r         (int_ena_int_err_en_r                   ),

        .o_config_rf_scram_init_r       (config_rf_scram_init_r                 ),
        .i_config_rf_scram_init_hwclr   (config_rf_scram_init_hwclr             ),
        .o_config_rf_scram_en_r         (config_rf_scram_en_r                   ),

        .hsel                           (hsel                                   ),
        .hwrite                         (hwrite                                 ),
        .haddr                          (haddr                                  ),
        .hwdata                         (hwdata                                 ),
        .hrdata                         (hrdata                                 ),
        .hsize                          (hsize                                  ),
        .hready_in                      (hready_in                              ),
        .hready                         (hready                                 ),

        .spect_rev_code                 (spect_rev_code                         ),

        .scan_mode                      (scan_mode                              ),
        .mbist_en                       (spect_mbist_en[3:0]                    ),
        .mbist_clk                      (spect_mbist_clk[3:0]                   ),
        .mbist_cs                       (spect_mbist_cs[3:0]                    ),
        .mbist_write                    (spect_mbist_write                      ),
        .mbist_addr                     (spect_mbist_addr                       ),
        .mbist_wdata                    (spect_mbist_wdata[31:0]                ),
        .mbist_rdata                    (mbist_rdata_mems                       )
    );

    assign spect_mbist_rdata = {mbist_rdata_dtph, mbist_rdata_mems};

    assign spect_emem_addr = addr[7:0];

    always_ff @(posedge clk_sys or posedge r_rst) begin : bit_flip_error_reg_proc
        if (r_rst) begin
            r_bit_flip_error <= 1'b0;
        end
        else begin
            r_bit_flip_error <= d_bit_flip_error;
        end
    end

    assign bit_flip_error = r_bit_flip_error;

endmodule