/**************************************************************************************************
* MAC and destroy - Register map
*
*   Contains:
*       - Generated register map by ORDT
*       - Handling of stealed/non-stealed crossing
*       - Interrupt generation
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Decription:
**************************************************************************************************/

module macandd_reg_map import macandd_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reset and clock
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys,
        input  logic                            clk_sys_stealed,
        input  logic                            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB bus
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            ahb_hsel,
        input  logic                            ahb_hwrite,
        input  logic [15:0]                     ahb_haddr,
        input  logic [2:0]                      ahb_hsize,
        input  logic [31:0]                     ahb_hwdata,
        input  logic [1:0]                      ahb_htrans,
        input  logic                            ahb_hready,
        output logic                            ahb_hready_out,
        output logic [31:0]                     ahb_hrdata,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Configuration registers (persistent R/W registers)
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            mode_debug,
        output logic                            mode_clk_f1_en,
        output logic                            mode_clk_f2_en,
        output logic                            mode_kkp,
        output logic                            mode_drd,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Commands to controller (pulse in stealed domain)
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            command_start,
        output logic                            command_next_step,
        output logic                            command_clear_keys,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // CONFIG register
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [7:0]                      config_id,
        output logic [7:0]                      config_fail,
        output logic [7:0]                      config_ok,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Status bits
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            status_kvld_f1,
        output logic                            status_kvld_f2,

        output logic                            status_fread_err,
        output logic                            status_fwrite_err,
        output logic                            status_fprogram_err,
        output logic                            status_ferase_err,
        output logic                            status_fvrfers_err,
        output logic                            status_atomicity_err,

        output logic                            status_bit_flip_err,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals from controller (from stealed domain)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            status_kvld_f1_set,
        input  logic                            status_kvld_f1_clear,
        input  logic                            status_kvld_f2_set,
        input  logic                            status_kvld_f2_clear,
        input  logic                            status_done_set,
        input  logic                            status_step_done_set,

        input  logic                            status_fread_err_set,
        input  logic                            status_fwrite_err_set,
        input  logic                            status_fprogram_err_set,
        input  logic                            status_ferase_err_set,
        input  logic                            status_fvrfers_err_set,
        input  logic                            status_atomicity_err_set,

        input  logic                            status_bit_flip_err_set,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interrupt outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            int_macandd_done,
        output logic                            int_macandd_flash_read_err,
        output logic                            int_macandd_bit_flip_err,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Signals to/from data output buffer
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [2:0]                      dbuf_addr,

        input  logic [31:0]                     dbuf_read_data_a,
        input  logic [31:0]                     dbuf_read_data_b,
        input  logic [31:0]                     dbuf_read_data_c,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [3:0]                      macandd_rev_code,
        input  logic                            scan_mode
    );

    // Interrupt enables
    logic           int_done_en;
    logic           int_fread_err_en;
    logic           int_bit_flip_err_en;

    // COMMAND register (one-shot in stealed domain)
    logic [31:0]    d2h_r_command_w;
    logic           d2h_r_command_we;

    // COMMAND register captured in "non-stealed" domain
    logic [2:0]     command_reg;
    logic           command_reg_clear;

    logic           status_kvld_f1_clear_merged;
    logic           status_kvld_f2_clear_merged;
    logic           status_done;

    logic [31:0]    dbuf_read_data_a_q;
    logic [31:0]    dbuf_read_data_b_q;
    logic [31:0]    dbuf_read_data_c_q;

    logic           dbuf_read_a;
    logic           dbuf_read_b;
    logic           dbuf_read_c;

    logic           clk_reg_map_en;
    logic           clk_sys_regmap;

    // STATUS[KVLD_F1] is cleared by writing to COMMAND[CLEAR_KEYS]!
    assign status_kvld_f1_clear_merged = (d2h_r_command_w[2] & d2h_r_command_we) | status_kvld_f1_clear;
    assign status_kvld_f2_clear_merged = (d2h_r_command_w[2] & d2h_r_command_we) | status_kvld_f2_clear;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Generated register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    macandd_pio macandd_pio_inst (
        .uclk                               (clk_sys),
        .gclk                               (clk_sys_regmap),
        .gclk_en                            (clk_reg_map_en),
        .reset                              (rst),

        // Inputs
        .h2l_r_block_id_f_id_code_w         (C_MACANDD_ID_CODE),
        .h2l_r_block_id_f_rev_code_w        (macandd_rev_code),

        .r_command_hready                   (1'b1),

        .h2l_r_status_f_done_hwset          (status_done_set),
        .h2l_r_status_f_step_done_hwset     (status_step_done_set),

        .h2l_r_status_f_fread_err_hwset     (status_fread_err_set),
        .h2l_r_status_f_ferase_err_hwset    (status_ferase_err_set),

        .h2l_r_status_f_bit_flip_err_hwset  (status_bit_flip_err_set),

        .h2l_r_status_f_kvld_f1_hwset       (status_kvld_f1_set),
        .h2l_r_status_f_kvld_f1_hwclr       (status_kvld_f1_clear_merged),
        .h2l_r_status_f_kvld_f2_hwset       (status_kvld_f2_set),
        .h2l_r_status_f_kvld_f2_hwclr       (status_kvld_f2_clear_merged),

        .h2l_r_status_f_fwrite_err_hwset    (status_fwrite_err_set),
        .h2l_r_status_f_fprogram_err_hwset  (status_fprogram_err_set),
        .h2l_r_status_f_fvrfers_err_hwset   (status_fvrfers_err_set),
        .h2l_r_status_f_atomicity_err_hwset (status_atomicity_err_set),

        .h2d_r_f1_dout_a_r                  (dbuf_read_data_a_q),
        .r_f1_dout_a_hready                 (1'b1),
        .h2d_r_f1_dout_b_r                  (dbuf_read_data_b_q),
        .r_f1_dout_b_hready                 (1'b1),
        .h2d_r_f1_dout_c_r                  (dbuf_read_data_c_q),
        .r_f1_dout_c_hready                 (1'b1),

        .ahb_hwdata                         (ahb_hwdata),
        .ahb_hsel                           (ahb_hsel),
        .ahb_hwrite                         (ahb_hwrite),
        .ahb_haddr                          (ahb_haddr[5:2]),
        .ahb_hsize                          (ahb_hsize),
        .ahb_htrans                         (ahb_htrans),
        .ahb_hready_in                      (ahb_hready),

        // Outputs
        .l2h_r_mode_f_debug_r               (mode_debug),
        .l2h_r_mode_f_clk_f1_en_r           (mode_clk_f1_en),
        .l2h_r_mode_f_clk_f2_en_r           (mode_clk_f2_en),
        .l2h_r_mode_f_kkp_r                 (mode_kkp),
        .l2h_r_mode_f_drd_r                 (mode_drd),

        .d2h_r_command_w                    (d2h_r_command_w),
        .d2h_r_command_we                   (d2h_r_command_we),

        .l2h_r_status_f_done_r              (status_done),
        .l2h_r_status_f_step_done_r         (),

        .l2h_r_status_f_fread_err_r         (status_fread_err),
        .l2h_r_status_f_ferase_err_r        (status_ferase_err),

        .l2h_r_status_f_bit_flip_err_r      (status_bit_flip_err),
        .l2h_r_status_f_kvld_f1_r           (status_kvld_f1),
        .l2h_r_status_f_kvld_f2_r           (status_kvld_f2),

        .l2h_r_status_f_fwrite_err_r        (status_fwrite_err),
        .l2h_r_status_f_fprogram_err_r      (status_fprogram_err),
        .l2h_r_status_f_fvrfers_err_r       (status_fvrfers_err),
        .l2h_r_status_f_atomicity_err_r     (status_atomicity_err),

        .l2h_r_int_en_f_int_done_en_r         (int_done_en),
        .l2h_r_int_en_f_int_fread_err_en_r    (int_fread_err_en),
        .l2h_r_int_en_f_int_bit_flip_err_en_r (int_bit_flip_err_en),

        .l2h_r_config_f_id_r                (config_id),
        .l2h_r_config_f_ok_r                (config_ok),
        .l2h_r_config_f_fail_r              (config_fail),

        .l2h_r_dout_buf_ctrl_f_addr_r       (dbuf_addr),
        .d2h_r_f1_dout_a_re                 (dbuf_read_a),
        .d2h_r_f1_dout_b_re                 (dbuf_read_b),
        .d2h_r_f1_dout_c_re                 (dbuf_read_c),

        .ahb_hready                         (ahb_hready_out),
        .ahb_hrdata                         (ahb_hrdata)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock gater
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_inst (
        .clk_in     (clk_sys),
        .clk_en     (clk_reg_map_en),
        .tst_en     (scan_mode),

        .clk_out    (clk_sys_regmap)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Non-stealed / Stealed clock crossing
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Capture register for commands
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            command_reg <= 3'b000;
        end else begin

            // START, NEXT_STEP, CLEAR_KEYS bits
            for (int i=0; i<3; i++) begin
                if (d2h_r_command_w[i] & d2h_r_command_we) begin
                    command_reg[i] <= 1'b1;
                end else if (command_reg_clear) begin
                    command_reg[i] <= 1'b0;
                end
            end

        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Capture Clear register
    //
    // Write to COMMAND register is captured in non-stealed domain. Capture clear register is then
    // set in stealed domain.
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            command_reg_clear <= 1'b0;
        end else begin
            if (|command_reg) begin
                command_reg_clear <= 1'b1;
            end else begin
                command_reg_clear <= 1'b0;
            end
        end
    end

    // Propagate commands to stealed domain, due to "capture-and-clear" mechanism these signals
    // will contain one stealed clock cycle pulse.
    assign command_start        = command_reg[0];
    assign command_next_step    = command_reg[1];
    assign command_clear_keys   = command_reg[2];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registering read data from output buffer
    //
    // Read combinatorially from output buffer, but must be registered before reading out via AHB,
    // since data phase is one clock cycle later on AHB!
    //
    // This register must be in non-stealed domain!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            dbuf_read_data_a_q <= 32'h00000000;
            dbuf_read_data_b_q <= 32'h00000000;
            dbuf_read_data_c_q <= 32'h00000000;
        end else begin
            if (dbuf_read_a) begin
                dbuf_read_data_a_q <= dbuf_read_data_a;
            end

            if (dbuf_read_b) begin
                dbuf_read_data_b_q <= dbuf_read_data_b;
            end

            if (dbuf_read_c) begin
                dbuf_read_data_c_q <= dbuf_read_data_c;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt generation / gating by enable bits.
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign int_macandd_done             = status_done           & int_done_en;
    assign int_macandd_flash_read_err   = status_fread_err      & int_fread_err_en;
    assign int_macandd_bit_flip_err     = status_bit_flip_err   & int_bit_flip_err_en;

endmodule