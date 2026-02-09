/**************************************************************************************************
* MAC and destroy - Datapath
*
*   Contains:
*       2 x 256 bit key register
*       2 x KMAC core
*       2 x KMAC clock gater
*       F1 KMAC input mux
*       F2 KMAC input mux
*       Slot register
*       Random1, Random2 registers
*       Flash write data registers
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Decription: MAC and Destroy
**************************************************************************************************/

module macandd_datapath import macandd_pkg::*; (

        // Reset and clock
        input  logic                            clk_sys_stealed,
        input  logic                            rst,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        //////////////////////////////////////////////////////////////////////////////////////////

        // Random number input (from RNG)
        input  logic [31:0]                     macandd_rng_val,

        // Command processing block (CPB) data interface
        input  logic [31:0]                     macandd_data_in,
        output logic [31:0]                     macandd_data_out,

        // Key Handling Unit (KHU) interface
        input  logic [31:0]                     macandd_key_val,

        // Flash subsystem interface (kmac IO)
        output logic [31:0]                     macandd_flash_write_data,
        input  logic [31:0]                     macandd_flash_read_data,
        output logic [7:0]                      macandd_flash_sector,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Control signals from controller
        //////////////////////////////////////////////////////////////////////////////////////////

        // Key register control
        input  t_key_reg_cmd                    f1_key_reg_cmd,
        input  t_key_reg_cmd                    f2_key_reg_cmd,

        // KMAC core control
        input  t_kmac_cmd                       f1_kmac_cmd,
        input  t_kmac_cmd                       f2_kmac_cmd,

        // KMAC input data selector
        input  t_kmac_data_in_src               kmac_data_in_sel,

        // CPB Data selector
        input  t_cpb_data_src                   cpb_data_sel,
        input  logic                            cpb_data_ce,

        // Result Register control
        input  logic                            result_set_fail,
        input  logic                            result_set_ok,

        // Flash Write data register
        input  t_flash_ifc_write_data_src       flash_write_data_sel,
        input  logic                            flash_write_data_ce,
        input  logic                            flash_write_data_clr,
        input  logic                            flash_sector_clr,
        input  logic                            flash_sector_ce,

        // Slot register
        input  logic                            slot_register_ce,

        // RANDOM1, RANDOM2 handling
        input  logic                            random_1_val_ce,
        input  logic                            prev_random_number_ce,

        input  logic                            data_out_buffer_clr,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Register map configuration
        //////////////////////////////////////////////////////////////////////////////////////////

        // Dump Raw Data mode
        input  logic                            mode_drd,

        // Debug clock enables from register map
        input  logic                            mode_clk_f1_en,
        input  logic                            mode_clk_f2_en,

        // CONFIG register
        input  logic [7:0]                      config_id,
        input  logic [7:0]                      config_fail,
        input  logic [7:0]                      config_ok,

        input  logic                            command_clear_keys,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Config from outside of MAC-And-Destroy controller
        //////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                     rubbish,
        input  logic                            scan_mode,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Status signals
        //////////////////////////////////////////////////////////////////////////////////////////

        // KMACs are calculating
        output logic                            f1_kmac_busy,
        output logic                            f2_kmac_busy,

        // Mismatch on CMD ID
        output logic                            config_id_is_ok,

        // Mismatches during MAC-and-Destroy sequence
        output logic                            mismatch_slot_register,
        output logic                            mismatch_prev_random_number,

        // Signals to/from data output buffer
        input  logic [2:0]                      dbuf_addr,

        output logic [31:0]                     dbuf_read_data_a,
        output logic [31:0]                     dbuf_read_data_b,
        output logic [31:0]                     dbuf_read_data_c,

        // Error (bit flip) on slot register
        output logic                            bit_flip_err
    );

    // Key register content
    logic [255:0]       f1_key_reg_val;
    logic [255:0]       f2_key_reg_val;

    // Input data to KMAC
    logic [31:0]        f1_kmac_data_in;
    logic [31:0]        f2_kmac_data_in;

    // Output data from KMAC
    logic [31:0]        f1_kmac_data_out;
    logic [31:0]        f1_kmac_data_out_a;
    logic [31:0]        f1_kmac_data_out_b;
    logic [31:0]        f1_kmac_data_out_c;
    logic [31:0]        f2_kmac_data_out;

    genvar              i;

    // Reset of KMACs
    logic               f1_kmac_rst;
    logic               f1_kmac_rst_n;
    logic               f2_kmac_rst;
    logic               f2_kmac_rst_n;

    // Clocks for KMAC
    logic               clk_kmac_f1;
    logic               clk_kmac_f2;

    // Slot register
    logic [7:0]         slot_register;

    // Result register
    logic [7:0]         result_byte;

    // RANDOM1 and RANDOM2 values
    logic [31:0]        random_1_val;
    logic [31:0]        prev_random_number;

    // Bit flips
    logic               bit_flip_err_f1;
    logic               bit_flip_err_f2;
    logic               bit_flip_err_f2_mux;
    logic               bit_flip_err_f1_mux;
    logic               bit_flip_err_flash_sel;
    logic               err_slot_register;

    logic [31:0]        macandd_data_out_d;


    //////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////////////////////////////////
    // Internal data values
    //////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////////////////////////////////

    // Slot register
    macandd_slot_register macandd_slot_register_inst (
        // Reset and clock
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),

        // Datapath connections
        .macandd_data_in            (macandd_data_in[15:8]),
        .slot_register              (slot_register),

        // Control / Status signals
        .slot_register_ce           (slot_register_ce),
        .err_slot_register          (err_slot_register)
    );

    // RANDOM1, prev_random_number registers
    macandd_random_1_2_register macandd_random_1_2_register_inst (
        // Reset and clock
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),

        // Datapath connections
        .macandd_flash_read_data    (macandd_flash_read_data),
        .macandd_rng_val            (macandd_rng_val),

        .random_1_val               (random_1_val),
        .prev_random_number         (prev_random_number),

        // Control signals
        .random_1_val_ce            (random_1_val_ce),
        .prev_random_number_ce      (prev_random_number_ce)
    );


    //////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////////////////////////////////
    // F1 KMAC datapath
    //////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////////////////////////////////

    //////////////////////////////////////////////////////////////////////////////////////////
    // Key register
    //////////////////////////////////////////////////////////////////////////////////////////
    macandd_key_register macandd_key_register_f1_inst (
        // Reset and clock
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),

        // Datapath connections
        .macandd_key_val            (macandd_key_val),
        .key_reg_val                (f1_key_reg_val),

        // Control signals
        .key_reg_cmd                (f1_key_reg_cmd),
        .command_clear_keys         (command_clear_keys),

        .scan_mode                  (scan_mode)
    );

    //////////////////////////////////////////////////////////////////////////////////////////
    // KMAC input mux
    //////////////////////////////////////////////////////////////////////////////////////////
    macandd_f1_kmac_mux macandd_f1_kmac_mux_inst (
        // Datapath interface
        .macandd_data_in            (macandd_data_in),
        .macandd_rng_val            (macandd_rng_val),
        .slot_register              (slot_register),
        .kmac_data_in               (f1_kmac_data_in),

        .rubbish                    (rubbish),

        // Control signals
        .kmac_data_in_sel           (kmac_data_in_sel),
        .bit_flip_err               (bit_flip_err_f1_mux)
    );

    //////////////////////////////////////////////////////////////////////////////////////////
    // KMAC clock gater
    //////////////////////////////////////////////////////////////////////////////////////////
    macandd_kmac_clock_gater macandd_kmac_clock_gater_f1_inst (
        .rst                        (rst),
        .clk_sys_stealed            (clk_sys_stealed),

        // Clock gating enables
        .kmac_cmd_din_valid         (f1_kmac_cmd.din_valid),
        .kmac_cmd_compute_perm      (f1_kmac_cmd.compute_permutation),
        .kmac_cmd_compute_share_c   (f1_kmac_cmd.compute_share_c),
        .kmac_cmd_absorb_key        (f1_kmac_cmd.absorb_key),
        .kmac_cmd_get_output        (f1_kmac_cmd.get_output),
        .kmac_busy                  (f1_kmac_busy),
        .mode_clk_en                (mode_clk_f1_en),

        .scan_mode                  (scan_mode),

        // Output clock
        .clk_kmac                   (clk_kmac_f1)
    );

    //////////////////////////////////////////////////////////////////////////////////////////
    // Reset register
    //////////////////////////////////////////////////////////////////////////////////////////
    rst_reg #(
        .G_RST_VALUE                (1'b1)
    ) rst_reg_kmac_f1_inst (
        .rst                        (rst),
        .clk                        (clk_sys_stealed),

        .tst_en                     (scan_mode),

        .d                          (f1_kmac_cmd.reset),
        .q                          (f1_kmac_rst)
    );

    assign f1_kmac_rst_n = !f1_kmac_rst;

    //////////////////////////////////////////////////////////////////////////////////////////
    // KMAC instance (F1)
    //////////////////////////////////////////////////////////////////////////////////////////
    ts_kmac_top #(
        .P_S                        (C_KMAC_CUSTOM_STRING),
        .P_S_SIZE                   (C_KMAC_CUSTOM_STRING_LEN)
    ) ts_kmac_top_f1_inst (
        .clk                        (clk_kmac_f1),
        .rst                        (f1_kmac_rst),

        .scan_mode                  (scan_mode),

        .data_in_valid              (f1_kmac_cmd.din_valid),
        .data_in_type               (f1_kmac_cmd.din_type),
        .compute_permutation        (f1_kmac_cmd.compute_permutation),
        .compute_share_c            (f1_kmac_cmd.compute_share_c),
        .get_output                 (f1_kmac_cmd.get_output),
        .key_in_valid               (f1_kmac_cmd.absorb_key),

        .busy                       (f1_kmac_busy),

        .data_in                    (f1_kmac_data_in),
        .key_in                     (f1_key_reg_val),

        .data_out                   (f1_kmac_data_out),
        .data_out_a                 (f1_kmac_data_out_a),
        .data_out_b                 (f1_kmac_data_out_b),
        .data_out_c                 (f1_kmac_data_out_c),

        .bit_flip_err               (bit_flip_err_f1)
   );

    //////////////////////////////////////////////////////////////////////////////////////////
    // MACANDD Data Buffer
    //////////////////////////////////////////////////////////////////////////////////////////
    macandd_data_buffer macandd_data_buffer_inst(

        // Clock and Reset
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),
        .scan_mode                  (scan_mode),

        // Control from MACANDD controller
        .data_out_buffer_clr        (data_out_buffer_clr),

        // Write port from F1 KMAC
        .f1_kmac_cmd_get_output     (f1_kmac_cmd.get_output),
        .f1_kmac_data_out_a         (f1_kmac_data_out_a),
        .f1_kmac_data_out_b         (f1_kmac_data_out_b),
        .f1_kmac_data_out_c         (f1_kmac_data_out_c),

        // Control/Status signals to/from register map
        .mode_drd                   (mode_drd),
        .dbuf_addr                  (dbuf_addr),
        .dbuf_read_data_a           (dbuf_read_data_a),
        .dbuf_read_data_b           (dbuf_read_data_b),
        .dbuf_read_data_c           (dbuf_read_data_c)
    );

    //////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////////////////////////////////
    // F2 KMAC datapath
    //////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////////////////////////////////

    //////////////////////////////////////////////////////////////////////////////////////////
    // Key register
    //////////////////////////////////////////////////////////////////////////////////////////
    macandd_key_register macandd_key_register_f2_inst (
        // Reset and clock
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),

        // Datapath connections
        .macandd_key_val            (macandd_key_val),
        .key_reg_val                (f2_key_reg_val),

        // Control signals
        .key_reg_cmd                (f2_key_reg_cmd),
        .command_clear_keys         (command_clear_keys),

        .scan_mode                  (scan_mode)
    );

    //////////////////////////////////////////////////////////////////////////////////////////
    // KMAC input/output mux
    //////////////////////////////////////////////////////////////////////////////////////////
    macandd_f2_kmac_mux macandd_f2_kmac_mux_inst (
        // Datapath interface
        .macandd_flash_read_data    (macandd_flash_read_data),
        .macandd_rng_val            (macandd_rng_val),
        .slot_register              (slot_register),
        .kmac_data_in               (f2_kmac_data_in),
        .kmac_data_out              (f2_kmac_data_out),
        .macandd_data_out_d         (macandd_data_out_d),
        .result_byte                (result_byte),

        .rubbish                    (rubbish),

        // Control signals
        .kmac_data_in_sel           (kmac_data_in_sel),
        .cpb_data_sel               (cpb_data_sel),
        .bit_flip_err               (bit_flip_err_f2_mux)
    );

    // Register output data
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            macandd_data_out <= '0;
        end else begin
            if (cpb_data_ce) begin
                macandd_data_out <= macandd_data_out_d;
            end
        end
    end

    //////////////////////////////////////////////////////////////////////////////////////////
    // KMAC clock gater
    //////////////////////////////////////////////////////////////////////////////////////////
    macandd_kmac_clock_gater macandd_kmac_clock_gater_f2_inst (
        .rst                        (rst),
        .clk_sys_stealed            (clk_sys_stealed),

        // Clock gating enables
        .kmac_cmd_din_valid         (f2_kmac_cmd.din_valid),
        .kmac_cmd_compute_perm      (f2_kmac_cmd.compute_permutation),
        .kmac_cmd_compute_share_c   (f2_kmac_cmd.compute_share_c),
        .kmac_cmd_absorb_key        (f2_kmac_cmd.absorb_key),
        .kmac_cmd_get_output        (f2_kmac_cmd.get_output),
        .kmac_busy                  (f2_kmac_busy),
        .mode_clk_en                (mode_clk_f2_en),

        .scan_mode                  (scan_mode),

        // Output clock
        .clk_kmac                   (clk_kmac_f2)
    );

    //////////////////////////////////////////////////////////////////////////////////////////
    // Reset register
    //////////////////////////////////////////////////////////////////////////////////////////
    rst_reg #(
        .G_RST_VALUE                (1'b1)
    ) rst_reg_kmac_f2_inst (
        .rst                        (rst),
        .clk                        (clk_sys_stealed),

        .tst_en                     (scan_mode),

        .d                          (f2_kmac_cmd.reset),
        .q                          (f2_kmac_rst)
    );

    assign f2_kmac_rst_n = !f2_kmac_rst;

    //////////////////////////////////////////////////////////////////////////////////////////
    // KMAC instance
    //////////////////////////////////////////////////////////////////////////////////////////
    ts_kmac_top #(
        .P_S                        (C_KMAC_CUSTOM_STRING),
        .P_S_SIZE                   (C_KMAC_CUSTOM_STRING_LEN)
    ) ts_kmac_top_f2_inst (
        .clk                        (clk_kmac_f2),
        .rst                        (f2_kmac_rst),

        .scan_mode                  (scan_mode),

        .data_in_valid              (f2_kmac_cmd.din_valid),
        .data_in_type               (f2_kmac_cmd.din_type),
        .compute_permutation        (f2_kmac_cmd.compute_permutation),
        .compute_share_c            (f2_kmac_cmd.compute_share_c),
        .get_output                 (f2_kmac_cmd.get_output),
        .key_in_valid               (f2_kmac_cmd.absorb_key),

        .busy                       (f2_kmac_busy),

        .data_in                    (f2_kmac_data_in),
        .key_in                     (f2_key_reg_val),

        .data_out                   (f2_kmac_data_out),

        // We will not use F2 KMAC raw data outputs F1 KMAC outputs are sufficient for SCA!
        .data_out_a                 (),
        .data_out_b                 (),
        .data_out_c                 (),

        .bit_flip_err               (bit_flip_err_f2)
    );


    //////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////////////////////////////////
    // Handshake interface write data registers
    //////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////////////////////////////////

    // Flash interface write data
    macandd_flash_ifc_registers macandd_flash_ifc_registers_inst(
        // Reset and clock
        .clk_sys_stealed                (clk_sys_stealed),
        .rst                            (rst),

        // Datapath connections
        .f1_kmac_data_out               (f1_kmac_data_out),
        .slot_register                  (slot_register),
        .random_1_val                   (random_1_val),
        .prev_random_number             (prev_random_number),

        .macandd_flash_write_data       (macandd_flash_write_data),
        .macandd_flash_sector           (macandd_flash_sector),

        .rubbish                        (rubbish),

        // Control and status signals
        .flash_write_data_sel           (flash_write_data_sel),
        .flash_write_data_ce            (flash_write_data_ce),
        .flash_write_data_clr           (flash_write_data_clr),
        .flash_sector_clr               (flash_sector_clr),
        .flash_sector_ce                (flash_sector_ce),

        .bit_flip_err                   (bit_flip_err_flash_sel)
    );

    //////////////////////////////////////////////////////////////////////////////////////////
    // Holding result of MACANDD sequence
    //////////////////////////////////////////////////////////////////////////////////////////
    macandd_result_register macandd_result_register_inst (

        // Reset and clock
        .clk_sys_stealed                (clk_sys_stealed),
        .rst                            (rst),

        // Register map configuration
        .config_fail                    (config_fail),
        .config_ok                      (config_ok),

        // Datapath connections
        .result_byte                    (result_byte),

        // Control signals
        .result_set_fail                (result_set_fail),
        .result_set_ok                  (result_set_ok)
    );

    //////////////////////////////////////////////////////////////////////////////////////////
    // Module for checking consistency
    //////////////////////////////////////////////////////////////////////////////////////////
    macandd_checker macandd_checker_inst (
        // Datapath connections
        .macandd_flash_read_data        (macandd_flash_read_data),
        .slot_register                  (slot_register),
        .prev_random_number             (prev_random_number),

        // Status signals
        .mismatch_slot_register         (mismatch_slot_register),
        .mismatch_prev_random_number    (mismatch_prev_random_number)
    );

    //////////////////////////////////////////////////////////////////////////////////////////
    // Checking of CMD_ID vs desired ID
    //////////////////////////////////////////////////////////////////////////////////////////
    assign config_id_is_ok = (config_id == macandd_data_in[7:0]) ? 1'b1 : 1'b0;

    assign bit_flip_err =
        bit_flip_err_f1         |
        bit_flip_err_f2         |
        bit_flip_err_f2_mux     |
        bit_flip_err_f1_mux     |
        bit_flip_err_flash_sel  |
        err_slot_register;

endmodule