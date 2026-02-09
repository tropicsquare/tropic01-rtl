/**************************************************************************************************
* SPECT Memory Subsystem
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  Groups together memories (RAMs and ROMs) and config. registers for SPECT. Connects them to
*  AHB interface (see AMBA/AHB 5.0) and SPECT core. Implements access rights (wr/rd)
*  to each memory block. Config. registers are generated with ordt (see reg_map/reg_map.rdl).
*
*  SPECT core has dedicated signals (inst_addr and inst_read) for reading instructions
*  from INSTR. ROM.
*
*  Addresses are handled as byte addressing even when all memories and config. regs. are 32-bit
*  word width. Each next word has address +0x4, so the 2 LSBs of address are ignored.
*
*  Whenever there might be a memory access conflict between SPECT core and AHB, SPECT core takes
*  preference and the AHB request will be ignored. It is the responsibility of the AHB master
*  not to write to DATA RAM IN and INSTR. RAM when SPECT core is running (STATUS[IDLE]=0), so these
*  conflict does not occur, or it should be solved with defined protocol between SPECT and AHB master.
*
*  AHB master has unlimited access to config. registers. It can read and write even if STATUS[IDLE]=0
*
*  Generics:
*      G_CONST_ROM_PATH - path to .hex file with content of CONST ROM (simulation only)
*
*  Inputs:
*      * AHB interface
*      * Config. regs inputs
*          cmd. start clear
*          sts. idle
*          sts. done/err set
*      * i_spect_fsm_ctrl
*          . inst_addr  - address of instruction to read by SPECT core from INSTR. RAM
*          . inst_read  - read signal to read instruction from INSTR. RAM
*          . addr       - address to DATA RAM IN, DATA RAM OUT, CONST ROM
*          . read/write - rd/wr signals from SPECT core
*      * i_dtph_data - data from SPECT core datapath to by written to DATA RAM IN or DATA RAM OUT
*      * scan_mode - enables scan mode for test chip
*      * spect_rev_code -
*
*  Outputs:
*      * AHB interface
*      * Config. regs outputs
*          cmd. start/soft_reset
*          sts. done/err
*          int_ena done/err enable
*      * o_instruction - output of INSTR. RAM
*      * o_dtph_data - output of DATA RAM IN or CONST ROM (depends on i_spect_fsm_ctrl.addr)
*
*  Memories:
*                                      SPECT core    AHB
*      * DATA RAM IN     : 512x32  :   wr/rd         wr    : 0x0000
*      * DATA RAM OUT    : 128x32  :   wr            rd    : 0x1000
*      * CONST ROM       : 512x32  :   rd            --    : 0x3000
*      * INSTR. RAM      : 3072x32 :   rd            wr    : 0x8000
*
*  Config. registers:
*      * BLOCK_ID  [ID_CODE, REV_CODE]         : 0x2000
*      * COMMAND   [START, SOFT_RESET]         : 0x2004
*      * STATUS    [IDLE, DONE, ERR]           : 0x2008
*      * INT_ENA   [IND_DONE_EN, INT_ERR_EN]   : 0x200c
*
**************************************************************************************************/

module spect_mem_subsystem
    import spect_pkg::*;
#(
    parameter        G_CONST_ROM_PATH           = "",
    parameter int    G_INST_RAM_ADDR_WIDTH      = C_INST_RAM_ADDR_WIDTH
) (
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               clk_sys,
    input   logic                               clk_sys_stealed,
    input   logic                               rst,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SPECT Core
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               i_spect_read,
    input   logic                               i_spect_write,
    input   logic                               i_spect_inst_read,
    input   logic [C_ADDR_WIDTH-1 : 0]          i_spect_addr,
    input   logic [G_INST_RAM_ADDR_WIDTH-1 : 0] i_spect_inst_addr,
    output  logic [31:0]                        o_instruction,

    input   logic [31:0]                        i_dtph_data,
    output  logic [31:0]                        o_dtph_data,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // RegMap to SPECT Core
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               i_command_start_hwclr,
    output  logic                               o_command_start_r,
    output  logic                               o_command_soft_reset_r,

    input   logic                               i_status_idle_w,
    input   logic                               i_status_done_hwset,
    output  logic                               o_status_done_r,
    input   logic                               i_status_err_hwset,
    output  logic                               o_status_err_r,

    output  logic                               o_int_ena_int_done_en_r,
    output  logic                               o_int_ena_int_err_en_r,

    output  logic                               o_config_rf_scram_init_r,
    input   logic                               i_config_rf_scram_init_hwclr,
    output  logic                               o_config_rf_scram_en_r,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AHB Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               hsel,
    input   logic                               hwrite,
    input   logic [C_ADDR_WIDTH-1 : 0]          haddr,
    input   logic [31:0]                        hwdata,
    output  logic [31:0]                        hrdata,
    input   logic [2:0]                         hsize,
    input   logic                               hready_in,
    output  logic                               hready,

    input   logic                               scan_mode,
    input   logic [3:0]                         spect_rev_code,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // MBIST Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic [3:0]                         mbist_en,
    input   logic [3:0]                         mbist_clk,
    input   logic [3:0]                         mbist_cs,
    input   logic                               mbist_write,
    input   logic [C_MBIST_ADDR_WIDTH-1 : 0]    mbist_addr,
    input   logic [31:0]                        mbist_wdata,
    output  logic [127:0]                       mbist_rdata
);

    // AHB2MS to Memory Subsystem Memories Interface
    logic [C_ADDR_WIDTH-1 : 0]                  ahb2ms_address;
    logic                                       ahb2ms_write;
    logic                                       ahb2ms_read;
    logic [31:0]                                ahb2ms_write_data;
    logic [31:0]                                ahb2ms_read_data;
    logic                                       ahb2ms_req;
    logic                                       ahb2ms_gnt;

    // Mems and Register Map
    logic                                       hsel_mems;
    logic                                       hsel_rgmp;
    logic                                       hready_mems;
    logic                                       hready_mems_gated;
    logic                                       hready_rgmp;
    logic [31:0]                                hrdata_mems;
    logic [31:0]                                hrdata_rgmp;

    // AHB SPLITTER ////////////////////////////////////////////////////////////
    spect_ahb_splitter ahb_splitter_inst (
        .clk_sys                                (clk_sys                        ),
        .rst                                    (rst                            ),
        // AHB
        .haddr                                  (haddr                          ),
        .hsel                                   (hsel                           ),
        .hsel_mems                              (hsel_mems                      ),
        .hsel_rgmp                              (hsel_rgmp                      ),
        .hready                                 (hready                         ),
        .hready_mems                            (hready_mems                    ),
        .hready_rgmp                            (hready_rgmp                    ),
        .hrdata                                 (hrdata                         ),
        .hrdata_mems                            (hrdata_mems                    ),
        .hrdata_rgmp                            (hrdata_rgmp                    )
    );

    // REGISTER MAP ////////////////////////////////////////////////////////////
    spect_reg_map reg_map_inst (
        .clk_sys                                (clk_sys                        ),
        .rst                                    (rst                            ),
        .scan_mode                              (scan_mode                      ),
        // SPECT Core -> Register Map
        .h2l_r_block_id_f_id_code_w             (C_SPECT_ID_CODE                ),
        .h2l_r_block_id_f_rev_code_w            (spect_rev_code                 ),
        .h2l_r_command_f_start_hwclr            (i_command_start_hwclr          ),
        .h2l_r_status_f_idle_w                  (i_status_idle_w                ),
        .h2l_r_status_f_done_hwset              (i_status_done_hwset            ),
        .h2l_r_status_f_err_hwset               (i_status_err_hwset             ),
        .h2l_r_config_f_rf_scram_init_hwclr     (i_config_rf_scram_init_hwclr   ),
        // Register Map -> Spect Core
        .l2h_r_command_f_start_r                (o_command_start_r              ),
        .l2h_r_command_f_soft_reset_r           (o_command_soft_reset_r         ),
        .l2h_r_status_f_done_r                  (o_status_done_r                ),
        .l2h_r_status_f_err_r                   (o_status_err_r                 ),
        .l2h_r_int_ena_f_int_done_en_r          (o_int_ena_int_done_en_r        ),
        .l2h_r_int_ena_f_int_err_en_r           (o_int_ena_int_err_en_r         ),
        .l2h_r_config_f_rf_scram_init_r         (o_config_rf_scram_init_r       ),
        .l2h_r_config_f_rf_scram_en_r           (o_config_rf_scram_en_r         ),
        // AHB
        .ahb_hwdata                             (hwdata                         ),
        .ahb_hsel                               (hsel_rgmp                      ),
        .ahb_hwrite                             (hwrite                         ),
        .ahb_haddr                              (haddr[4:2]                     ),
        .ahb_hsize                              (hsize                          ),
        .ahb_htrans                             (2'b00                          ),
        .ahb_hready_in                          (hready_in                      ),
        .ahb_hready                             (hready_rgmp                    ),
        .ahb_hrdata                             (hrdata_rgmp                    )
    );

    // Lock hready from mems when SPECT is not in IDLE
    assign hready_mems_gated = hsel_mems & i_status_idle_w;

    // AHB2MS //////////////////////////////////////////////////////////////////
    ahb_to_mem_subs ahb2ms_inst (
        .clk_sys                                (clk_sys                        ),
        .rst                                    (rst                            ),
        // AHB Bus
        .hsel                                   (hready_mems_gated              ),
        .hwrite                                 (hwrite                         ),
        .haddr                                  (haddr                          ),
        .hwdata                                 (hwdata                         ),
        .hrdata                                 (hrdata_mems                    ),
        .hsize                                  (hsize),
        .hready_in                              (hready_in),
        .hready                                 (hready_mems),
        // RAM Interface
        .o_ahb2ms_address                       (ahb2ms_address                 ),
        .o_ahb2ms_write                         (ahb2ms_write                   ),
        .o_ahb2ms_read                          (ahb2ms_read                    ),
        .o_ahb2ms_write_data                    (ahb2ms_write_data              ),
        .i_ahb2ms_read_data                     (ahb2ms_read_data               ),
        // Handshake Interface
        .o_ahb2ms_req                           (ahb2ms_req                     ),
        .i_ahb2ms_gnt                           (ahb2ms_gnt                     )
    );

    // SPECT_MEMS //////////////////////////////////////////////////////////////
    spect_mems #(
        .G_CONST_ROM_PATH                       (G_CONST_ROM_PATH               ),
        .G_INST_RAM_ADDR_WIDTH                  (G_INST_RAM_ADDR_WIDTH          )
    ) spect_mems_inst (
        .clk_sys                                (clk_sys_stealed                ),
        .rst                                    (rst                            ),
        // SPECT Core Interface
        .i_spect_read                           (i_spect_read                   ),
        .i_spect_write                          (i_spect_write                  ),
        .i_spect_inst_read                      (i_spect_inst_read              ),
        .i_spect_addr                           (i_spect_addr                   ),
        .i_spect_inst_addr                      (i_spect_inst_addr              ),
        .o_instruction                          (o_instruction                  ),
        .i_dtph_data                            (i_dtph_data                    ),
        .o_dtph_data                            (o_dtph_data                    ),
        // RAM Interface (connected to AHB2MS)
        .i_mems_address                         (ahb2ms_address                 ),
        .i_mems_write                           (ahb2ms_write                   ),
        .i_mems_read                            (ahb2ms_read                    ),
        .i_mems_write_data                      (ahb2ms_write_data              ),
        .o_mems_read_data                       (ahb2ms_read_data               ),
        // Handshake Interface
        .i_mems_req                             (ahb2ms_req                     ),
        .o_mems_gnt                             (ahb2ms_gnt                     ),
        // DFT
        .scan_mode                              (scan_mode                      ),
        .mbist_en                               (mbist_en                       ),
        .mbist_clk                              (mbist_clk                      ),
        .mbist_cs                               (mbist_cs                       ),
        .mbist_write                            (mbist_write                    ),
        .mbist_addr                             (mbist_addr                     ),
        .mbist_wdata                            (mbist_wdata                    ),
        .mbist_rdata                            (mbist_rdata                    )
    );

endmodule