/**************************************************************************************************
* Serial subsystem - Register map
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ss_reg_map import ss_pkg::*; (
        // Clocking and reset
        input  logic        clk_sys,
        input  logic        rst,

        // Scan mode enable
        input  logic        scan_mode,

        // Register map AHB bus
        input  logic [31:0] ahb_hwdata,
        input  logic        ahb_hsel_reg_map,
        input  logic        ahb_hwrite,
        input  logic [5:2]  ahb_haddr,
        input  logic [2:0]  ahb_hsize,
        input  logic [1:0]  ahb_htrans,
        input  logic        ahb_hready,

        output logic        ahb_hready_reg_map,
        output logic [31:0] ahb_hrdata_reg_map,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Access to queues
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Read port to Request queue
        output logic        reqq_read,
        output logic        reqq_rptr_move,
        input  logic [31:0] reqq_read_data,

        // Write port to Response queue
        output logic        rspq_write,
        output logic        rspq_wptr_move,
        output logic [31:0] rspq_write_data,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Connections to/from registers
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic        spi_csn,
        output logic        sys_csn,

        // Queue overflow set signals
        input  logic        reqq_ovrfl_set,
        input  logic        rspq_undfl_set,

        // New request set
        input  logic        reqq_nreq_clr,
        output logic        status_nreqn,

        // Response queue reset
        output logic        rst_rspq_sys,

        // Queue pointers
        input  logic [15:0] reqq_wptr_bin,
        input  logic [15:0] reqq_rptr_bin,
        input  logic [15:0] rspq_wptr_bin,
        input  logic [15:0] rspq_rptr_bin,

        // Interrupt statuses
        input  logic        stat_reqq_nety,
        input  logic        stat_reqq_wmlvl,
        input  logic        stat_rspq_full,
        input  logic        stat_rspq_wmlvl,

        // Interrupt outputs
        output logic        int_reqq_nety,
        output logic        int_reqq_wmlvl,
        output logic        int_rspq_full,
        output logic        int_rspq_wmlvl,

        // Revision code
        input  logic [3:0]  rev_code,

        // Configuration of the SPI slave
        // ("spi_" prefix indicates synchronous to SPI domain)
        output logic        spi_fdpxen,
        output logic        spi_ena,
        output logic [7:0]  spi_get_resp,
        output logic [7:0]  spi_no_resp,
        output logic        spi_bigend,
        output logic        spi_fbstat,
        output logic [3:0]  spi_fbval,

        // Watermark levels
        output logic [15:0] rspq_wmlvl,
        output logic [15:0] reqq_wmlvl
    );

    logic sys_bigend;
    logic sys_fdpxen;
    logic sys_spiena;
    logic sys_fbstat;
    logic [3:0] sys_fbval;
    logic [7:0] sys_get_resp;
    logic [7:0] sys_no_resp;

    // Request queue access
    logic d2h_r_reqq_tail_re;
    logic d2h_r_reqq_pop_re;

    // Response queue access
    logic [31:0] d2h_r_rspq_push_w;
    logic d2h_r_rspq_push_we;
    logic [31:0] d2h_r_rspq_head_w;
    logic d2h_r_rspq_head_we;

    // Response queue clear command register (without gating by CSN=1)
    logic command_rspqclr;
    logic rst_rspq_sys_d;

    // Clock gating of register map
    logic clk_sys_reg_map;
    logic gclk_en;

    // Interrupt enables
    logic reqq_wmlvl_int_en;
    logic rspq_wmlvl_int_en;
    logic reqq_nety_int_en;
    logic rspq_full_int_en;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Instance of generated register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_pio ss_pio_inst (
        .uclk                           (clk_sys),
        .gclk                           (clk_sys_reg_map),
        .gclk_en                        (gclk_en),
        .reset                          (rst),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB memory bus
        ///////////////////////////////////////////////////////////////////////////////////////////
        .ahb_hwdata                     (ahb_hwdata),
        .ahb_hsel                       (ahb_hsel_reg_map),
        .ahb_hwrite                     (ahb_hwrite),
        .ahb_haddr                      (ahb_haddr),
        .ahb_hsize                      (ahb_hsize),
        .ahb_htrans                     (ahb_htrans),
        .ahb_hready_in                  (ahb_hready),
        .ahb_hready                     (ahb_hready_reg_map),
        .ahb_hrdata                     (ahb_hrdata_reg_map),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register Inputs
        ///////////////////////////////////////////////////////////////////////////////////////////

        .h2l_r_block_id_f_id_code_w     (C_SS_ID_CODE),
        .h2l_r_block_id_f_rev_code_w    (rev_code),

        // Queue Statuses
        .h2l_r_status_f_reqqnetys_w     (stat_reqq_nety),
        .h2l_r_status_f_reqqwmls_w      (stat_reqq_wmlvl),
        .h2l_r_status_f_rspqfulls_w     (stat_rspq_full),
        .h2l_r_status_f_rspqwmls_w      (stat_rspq_wmlvl),

        // Overflows
        .h2l_r_status_f_reqovrfl_hwset  (reqq_ovrfl_set),
        .h2l_r_status_f_rspundfl_hwset  (rspq_undfl_set),

        // Chip-select
        .h2l_r_status_f_csn_w           (sys_csn),

        // New request set
        .h2l_r_status_f_nreqn_hwclr     (reqq_nreq_clr),

        // Clear register reset - As soon as command is valid (ungated by CSN)
        .h2l_r_command_f_rspqclr_hwclr  (rst_rspq_sys_d),

        // Queue Pointer values
        .h2l_r_reqqptr_f_rqwp_w         (reqq_wptr_bin),
        .h2l_r_reqqptr_f_rqrp_w         (reqq_rptr_bin),
        .h2l_r_rspqptr_f_rqwp_w         (rspq_wptr_bin),
        .h2l_r_rspqptr_f_rqrp_w         (rspq_rptr_bin),

        // Request queue read port - External register read is active on the same cycle
        // as Hsel, RAM returns data with one cycle delay, exactly when AHB needs them -> no stall!
        .h2d_r_reqq_pop_r               (reqq_read_data),
        .r_reqq_pop_hready              (1'b1),

        .h2d_r_reqq_tail_r              (reqq_read_data),
        .r_reqq_tail_hready             (1'b1),

        // Response queue write port. Write is always active in second cycle of AHB transfer. No
        // need to stall!
        .r_rspq_push_hready             (1'b1),
        .r_rspq_head_hready             (1'b1),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register Outputs
        ///////////////////////////////////////////////////////////////////////////////////////////

        // SPI config
        .l2h_r_config_f_fdpxen_r        (sys_fdpxen),
        .l2h_r_config_f_bigend_r        (sys_bigend),
        .l2h_r_config_f_spiena_r        (sys_spiena),
        .l2h_r_config_f_fbstat_r        (sys_fbstat),
        .l2h_r_config_f_fbval_r         (sys_fbval),

        // Overflow status and new request values for HW. No need to read it by HW!
        .l2h_r_status_f_reqovrfl_r      (),
        .l2h_r_status_f_rspundfl_r      (),
        .l2h_r_status_f_nreqn_r         (status_nreqn),

        // Response Queue reset.
        .l2h_r_command_f_rspqclr_r      (command_rspqclr),

        // Interrupt enables
        .l2h_r_int_en_f_reqqnety_r      (reqq_nety_int_en),
        .l2h_r_int_en_f_reqqwml_r       (reqq_wmlvl_int_en),
        .l2h_r_int_en_f_rspqfull_r      (rspq_full_int_en),
        .l2h_r_int_en_f_rspqwml_r       (rspq_wmlvl_int_en),

        // Codes and Watermark levels
        .l2h_r_codes_f_get_resp_r       (sys_get_resp),
        .l2h_r_codes_f_no_resp_r        (sys_no_resp),
        .l2h_r_watermark_f_reqqlvl_r    (reqq_wmlvl),
        .l2h_r_watermark_f_rspqlvl_r    (rspq_wmlvl),

        // Request queue access
        .d2h_r_reqq_pop_re              (d2h_r_reqq_pop_re),
        .d2h_r_reqq_tail_re             (d2h_r_reqq_tail_re),

        // Response queue access
        .d2h_r_rspq_push_w              (d2h_r_rspq_push_w),
        .d2h_r_rspq_push_we             (d2h_r_rspq_push_we),

        .d2h_r_rspq_head_w              (d2h_r_rspq_head_w),
        .d2h_r_rspq_head_we             (d2h_r_rspq_head_we)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock gating for register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE ("BYPASS")
        ) clk_gate_latch_and_dft_inst(
        .clk_in     (clk_sys),
        .clk_en     (gclk_en),

        .tst_en     (scan_mode),

        .clk_out    (clk_sys_reg_map)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Driving Interrupt
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign int_reqq_nety  = stat_reqq_nety  & reqq_nety_int_en;
    assign int_reqq_wmlvl = stat_reqq_wmlvl & reqq_wmlvl_int_en;
    assign int_rspq_full  = stat_rspq_full  & rspq_full_int_en;
    assign int_rspq_wmlvl = stat_rspq_wmlvl & rspq_wmlvl_int_en;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Access to Request qeue
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Read from response queue on read from REQQ_POP or REQQ_TAIL
    assign reqq_read = d2h_r_reqq_pop_re | d2h_r_reqq_tail_re;

    // Only move Read pointer by read from REQQ_POP
    assign reqq_rptr_move = d2h_r_reqq_pop_re;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Access to Response qeue
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign rspq_write = d2h_r_rspq_push_we | d2h_r_rspq_head_we;

    // Move write pointer when we write to REQQ_PUSH
    assign rspq_wptr_move = d2h_r_rspq_push_we;

    assign rspq_write_data = d2h_r_rspq_push_we ? d2h_r_rspq_push_w : d2h_r_rspq_head_w;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Response queue reset
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign rst_rspq_sys_d = command_rspqclr & sys_csn;

    rst_reg #(
        .G_RST_VALUE(1'b1)
    ) rst_reg_inst (
        .rst        (rst),
        .clk        (clk_sys),

        .tst_en     (scan_mode),

        .d          (rst_rspq_sys_d),
        .q          (rst_rspq_sys)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // CDC handling
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Resynchronize Chip select
    sig_sync sig_sync_inst (
        .clk        (clk_sys),
        .rst        (rst),

        .data_in    (spi_csn),
        .data_out   (sys_csn)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // There is no CDC handling for SPI slave configuration!
    //  It is assumed that these registers are set at system power-up time and they are not
    //  modified later on!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign spi_fdpxen = sys_fdpxen;
    assign spi_ena = sys_spiena;
    assign spi_get_resp = sys_get_resp;
    assign spi_no_resp = sys_no_resp;
    assign spi_bigend = sys_bigend;
    assign spi_fbstat = sys_fbstat;
    assign spi_fbval = sys_fbval;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

// synthesis translate_off
// synthesis translate_on

endmodule