/**************************************************************************************************
* MAC and destroy - Controller
*
*   Contains:
*       - MAC And Destroy controller FSM (Implements Steps 1-6)
*       - Handshake handler (initiates handshakes on CPB, RNG, KHU, Flash interfaces)
*       - Counter (Counting of various events, controlled by FSM)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module macandd_controller import macandd_pkg::*; (

        // Reset and clock
        input   logic                           clk_sys_stealed,
        input   logic                           rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Handshakes to external world
        ///////////////////////////////////////////////////////////////////////////////////////////

        input  logic                            macandd_compute_req,
        output logic                            macandd_compute_gnt,

        // CPB interface
        output logic                            macandd_data_req,
        input  logic                            macandd_data_gnt,
        output logic [7:0]                      macandd_data_address,
        output logic                            macandd_data_write,

        // KHU interface
        output logic                            macandd_key_req,
        input  logic                            macandd_key_gnt,
        output logic [2:0]                      macandd_key_index,
        output logic                            macandd_key_id,

        // RNG interface
        output logic                            macandd_rng_req,
        input  logic                            macandd_rng_gnt,
        output logic                            macandd_rng_first,

        // Flash interface
        output logic                            macandd_flash_req,
        input  logic                            macandd_flash_gnt,
        input  logic                            macandd_flash_err,
        output logic [3:0]                      macandd_flash_opcode,
        output logic [6:0]                      macandd_flash_address,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map config/status signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Configuration registers (persistent R/W registers)
        input  logic                            mode_debug,
        input  logic                            mode_kkp,

        // Commands to controller (pulse in stealed domain)
        input  logic                            command_start,
        input  logic                            command_next_step,

        // Status bits
        input  logic                            status_kvld_f1,
        input  logic                            status_kvld_f2,

        input  logic                            status_fread_err,
        input  logic                            status_fwrite_err,
        input  logic                            status_fprogram_err,
        input  logic                            status_ferase_err,
        input  logic                            status_fvrfers_err,
        input  logic                            status_atomicity_err,

        input  logic                            status_bit_flip_err,

        // Control signals back to register map
        output logic                            status_kvld_f1_set,
        output logic                            status_kvld_f1_clear,
        output logic                            status_kvld_f2_set,
        output logic                            status_kvld_f2_clear,
        output logic                            status_done_set,
        output logic                            status_step_done_set,

        output logic                            status_fread_err_set,
        output logic                            status_fwrite_err_set,
        output logic                            status_fprogram_err_set,
        output logic                            status_ferase_err_set,
        output logic                            status_fvrfers_err_set,
        output logic                            status_atomicity_err_set,

        // Error indications
        output logic                            err_counter,
        output logic                            err_hsh,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath control signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Key register control
        output t_key_reg_cmd                    f1_key_reg_cmd,
        output t_key_reg_cmd                    f2_key_reg_cmd,

        // KMAC core control
        output t_kmac_cmd                       f1_kmac_cmd,
        output t_kmac_cmd                       f2_kmac_cmd,

        // KMAC input data selector
        output t_kmac_data_in_src               kmac_data_in_sel,

        // CPB Data selector
        output t_cpb_data_src                   cpb_data_sel,
        output logic                            cpb_data_ce,

        // Result Register control
        output logic                            result_set_fail,
        output logic                            result_set_ok,

        // Flash Write data/Sector register
        output t_flash_ifc_write_data_src       flash_write_data_sel,
        output logic                            flash_write_data_ce,
        output logic                            flash_write_data_clr,
        output logic                            flash_sector_clr,
        output logic                            flash_sector_ce,

        // Slot register
        output logic                            slot_register_ce,

        // RANDOM1, RANDOM2 handling
        output logic                            random_1_val_ce,
        output logic                            prev_random_number_ce,

        // Clear of data output buffer
        output logic                            data_out_buffer_clr,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath status signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            f1_kmac_busy,
        input  logic                            f2_kmac_busy,

        input  logic                            config_id_is_ok,

        input  logic                            mismatch_slot_register,
        input  logic                            mismatch_prev_random_number,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            rubbish_lsb,
        output logic                            fsm_bit_flip_err
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller FSM <-> Handshake handler
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                                       hsh_start;
    logic                                       hsh_done;

    logic                                       hsh_req_set;
    logic                                       hsh_req_clr;
    logic                                       hsh_read_sample;

    t_hs_ifc_type                               hs_ifc_type;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller FSM <-> Counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                                       counter_ce;
    logic                                       counter_clr;
    logic [5:0]                                 counter_threshold;

    logic                                       counter_expired;
    logic [5:0]                                 counter_val;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MAC-and-Destroy controller FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    macandd_controller_fsm macandd_controller_fsm_inst(

        // Reset and clock
        .clk_sys_stealed            (clk_sys_stealed),
        .rst                        (rst),

        // Datapath control signals
        .f1_key_reg_cmd             (f1_key_reg_cmd),
        .f2_key_reg_cmd             (f2_key_reg_cmd),

        .f1_kmac_cmd                (f1_kmac_cmd),
        .f2_kmac_cmd                (f2_kmac_cmd),

        .kmac_data_in_sel           (kmac_data_in_sel),

        .cpb_data_sel               (cpb_data_sel),
        .cpb_data_ce                (cpb_data_ce),

        .result_set_fail            (result_set_fail),
        .result_set_ok              (result_set_ok),

        .flash_write_data_sel       (flash_write_data_sel),
        .flash_write_data_ce        (flash_write_data_ce),
        .flash_write_data_clr       (flash_write_data_clr),
        .flash_sector_clr           (flash_sector_clr),
        .flash_sector_ce            (flash_sector_ce),

        .slot_register_ce           (slot_register_ce),

        .random_1_val_ce            (random_1_val_ce),
        .prev_random_number_ce      (prev_random_number_ce),

        .data_out_buffer_clr        (data_out_buffer_clr),

        // Datapath status signals
        .f1_kmac_busy               (f1_kmac_busy),
        .f2_kmac_busy               (f2_kmac_busy),

        .status_fread_err           (status_fread_err),
        .status_fwrite_err          (status_fwrite_err),
        .status_fprogram_err        (status_fprogram_err),
        .status_ferase_err          (status_ferase_err),
        .status_fvrfers_err         (status_fvrfers_err),
        .status_atomicity_err       (status_atomicity_err),

        .status_bit_flip_err        (status_bit_flip_err),
        .config_id_is_ok            (config_id_is_ok),
        .mismatch_slot_register     (mismatch_slot_register),
        .mismatch_prev_random_number(mismatch_prev_random_number),

        // Counter Interface
        .counter_ce                 (counter_ce),
        .counter_clr                (counter_clr),
        .counter_threshold          (counter_threshold),

        .counter_expired            (counter_expired),
        .counter_val                (counter_val),

        // Handshake handler Interface
        .hsh_start                  (hsh_start),
        .hsh_done                   (hsh_done),

        .hsh_req_set                (hsh_req_set),
        .hsh_req_clr                (hsh_req_clr),
        .hsh_read_sample            (hsh_read_sample),

        .hs_ifc_type                (hs_ifc_type),

        // Control/status signals from/to register map
        .mode_debug                 (mode_debug),
        .mode_kkp                   (mode_kkp),

        .command_start              (command_start),
        .command_next_step          (command_next_step),

        .status_kvld_f1             (status_kvld_f1),
        .status_kvld_f2             (status_kvld_f2),

        // Control signals back to register map
        .status_kvld_f1_set         (status_kvld_f1_set),
        .status_kvld_f1_clear       (status_kvld_f1_clear),
        .status_kvld_f2_set         (status_kvld_f2_set),
        .status_kvld_f2_clear       (status_kvld_f2_clear),
        .status_done_set            (status_done_set),
        .status_step_done_set       (status_step_done_set),

        .status_fread_err_set       (status_fread_err_set),
        .status_fwrite_err_set      (status_fwrite_err_set),
        .status_fprogram_err_set    (status_fprogram_err_set),
        .status_ferase_err_set      (status_ferase_err_set),
        .status_fvrfers_err_set     (status_fvrfers_err_set),
        .status_atomicity_err_set   (status_atomicity_err_set),

        // Signals from/to top
        .macandd_compute_req        (macandd_compute_req),
        .macandd_compute_gnt        (macandd_compute_gnt),

        // CPB handshake
        .macandd_data_address       (macandd_data_address),
        .macandd_data_write         (macandd_data_write),

        // Key handshake
        .macandd_key_index          (macandd_key_index),
        .macandd_key_id             (macandd_key_id),

        // Random Number Generator
        .macandd_rng_first          (macandd_rng_first),

        // Flash interface
        .macandd_flash_opcode       (macandd_flash_opcode),
        .macandd_flash_address      (macandd_flash_address),
        .macandd_flash_err          (macandd_flash_err),

        // Others
        .rubbish_lsb                (rubbish_lsb),
        .fsm_bit_flip_err           (fsm_bit_flip_err)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Handshake handler
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    macandd_handshake_handler macandd_handshake_handler_inst (

        // Reset and clock
        .clk_sys_stealed                (clk_sys_stealed),
        .rst                            (rst),

        // Communication with MAC-and-Destroy controller
        .hsh_start                      (hsh_start),
        .hsh_done                       (hsh_done),

        .hsh_req_set                    (hsh_req_set),
        .hsh_req_clr                    (hsh_req_clr),
        .hsh_read_sample                (hsh_read_sample),

        .hs_ifc_type                    (hs_ifc_type),

        // Handshake interfaces
        .macandd_data_req               (macandd_data_req),
        .macandd_data_gnt               (macandd_data_gnt),

        .macandd_key_req                (macandd_key_req),
        .macandd_key_gnt                (macandd_key_gnt),

        .macandd_rng_req                (macandd_rng_req),
        .macandd_rng_gnt                (macandd_rng_gnt),

        .macandd_flash_req              (macandd_flash_req),
        .macandd_flash_gnt              (macandd_flash_gnt),

        // Status signals
        .err_hsh                        (err_hsh)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    macandd_counter macandd_counter_inst(

        // Reset and clock
        .clk_sys_stealed                (clk_sys_stealed),
        .rst                            (rst),

        // Control signals
        .counter_ce                     (counter_ce),
        .counter_clr                    (counter_clr),
        .counter_threshold              (counter_threshold),

        // Status signals
        .counter_expired                (counter_expired),
        .counter_val                    (counter_val),
        .err_counter                    (err_counter)
    );


endmodule
