/**************************************************************************************************
* MAC and destroy - Top
*
* Contains:
*     - Register map (AHB slave, implements configuration)
*     - MAC And Destroy datapath (F1, F2 KMAC, Slot / Key registers)
*     - MAC And Destroy controller (Main FSMs handling MAC and Destroy sequence)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module macandd_top import macandd_pkg::*; (
      // Reset and clock
      input  logic                              clk_sys,
      input  logic                              clk_sys_stealed,
      input  logic                              rst,

      // AHB interface
      input  logic                              ahb_hsel,
      input  logic                              ahb_hwrite,
      input  logic [15:0]                       ahb_haddr,
      input  logic [2:0]                        ahb_hsize,
      input  logic [31:0]                       ahb_hwdata,
      input  logic [1:0]                        ahb_htrans,
      input  logic                              ahb_hready,
      output logic                              ahb_hready_out,
      output logic [31:0]                       ahb_hrdata,

      // Command Processing Block (CPB) compute interface
      input  logic                              macandd_compute_req,
      input  logic [3:0]                        macandd_compute_req_id,
      output logic                              macandd_compute_gnt,

      // Command Processing Block (CPB) data interface
      input  logic [31:0]                       macandd_data_in,
      output logic [31:0]                       macandd_data_out,
      output logic [7:0]                        macandd_data_address,
      output logic                              macandd_data_write,
      output logic                              macandd_data_req,
      input  logic                              macandd_data_gnt,

      // key handling unit (KHU) inteface
      input  logic [31:0]                       macandd_key_val,
      output logic                              macandd_key_req,
      input  logic                              macandd_key_gnt,
      output logic [2:0]                        macandd_key_index,
      output logic                              macandd_key_id,

      // random number generator (RNG) inteface
      input  logic [31:0]                       macandd_rng_val,
      output logic                              macandd_rng_first,
      output logic                              macandd_rng_req,
      input  logic                              macandd_rng_gnt,

      // configuration/status interface
      input  logic [3:0]                        macandd_rev_code,
      output logic                              macandd_bit_flip,

      // flash subsystem (FSS) interface
      output logic                              macandd_flash_req,
      input  logic                              macandd_flash_gnt,
      input  logic                              macandd_flash_err,
      output logic [3:0]                        macandd_flash_opcode,
      output logic [7:0]                        macandd_flash_sector,
      output logic [31:0]                       macandd_flash_write_data,
      output logic [6:0]                        macandd_flash_address,
      input  logic [31:0]                       macandd_flash_read_data,

      // Interrupt outputs
      output logic                              int_macandd_done,
      output logic                              int_macandd_flash_read_err,
      output logic                              int_macandd_bit_flip_err,

      // Power randomization
      input  logic [31:0]                       rubbish,

      // Scan mode
      input  logic                              scan_mode
   );


   ////////////////////////////////////////////////////////////////////////////////////////////////
   // Register map <-> Controller
   ////////////////////////////////////////////////////////////////////////////////////////////////
   logic                mode_debug;
   logic                mode_clk_f1_en;
   logic                mode_clk_f2_en;
   logic                mode_kkp;
   logic                mode_drd;

   logic [7:0]          config_id;
   logic [7:0]          config_fail;
   logic [7:0]          config_ok;

   logic                command_start;
   logic                command_next_step;
   logic                command_clear_keys;

   logic                status_kvld_f1;
   logic                status_kvld_f2;

   logic                status_kvld_f1_set;
   logic                status_kvld_f1_clear;
   logic                status_kvld_f2_set;
   logic                status_kvld_f2_clear;
   logic                status_done_set;
   logic                status_step_done_set;

   logic                status_fread_err_set;
   logic                status_fwrite_err_set;
   logic                status_fprogram_err_set;
   logic                status_ferase_err_set;
   logic                status_fvrfers_err_set;
   logic                status_atomicity_err_set;

   logic                status_fread_err;
   logic                status_fwrite_err;
   logic                status_fprogram_err;
   logic                status_ferase_err;
   logic                status_fvrfers_err;
   logic                status_atomicity_err;

   logic                status_bit_flip_err;


   ////////////////////////////////////////////////////////////////////////////////////////////////
   // Controller <-> Datapath
   ////////////////////////////////////////////////////////////////////////////////////////////////
   t_key_reg_cmd              f1_key_reg_cmd;
   t_key_reg_cmd              f2_key_reg_cmd;

   t_kmac_cmd                 f1_kmac_cmd;
   t_kmac_cmd                 f2_kmac_cmd;

   t_kmac_data_in_src         kmac_data_in_sel;

   t_cpb_data_src             cpb_data_sel;
   logic                      cpb_data_ce;

   logic                      result_set_fail;
   logic                      result_set_ok;

   t_flash_ifc_write_data_src flash_write_data_sel;
   logic                      flash_write_data_ce;
   logic                      flash_write_data_clr;
   logic                      flash_sector_clr;
   logic                      flash_sector_ce;

   logic                      slot_register_ce;

   logic                      random_1_val_ce;
   logic                      prev_random_number_ce;

   logic                      f1_kmac_busy;
   logic                      f2_kmac_busy;

   logic                      mismatch_slot_register;
   logic                      mismatch_prev_random_number;

   logic                      config_id_is_ok;

   // Datapath -> Register map
   logic                      status_bit_flip_err_set;
   logic                      bit_flip_err_datapath;
   logic                      err_counter;
   logic                      err_hsh;

   // Register map <-> Data output buffer
   logic [2:0]                dbuf_addr;

   logic [31:0]               dbuf_read_data_a;
   logic [31:0]               dbuf_read_data_b;
   logic [31:0]               dbuf_read_data_c;

   logic                      data_out_buffer_clr;
   logic                      fsm_bit_flip_err;


   ////////////////////////////////////////////////////////////////////////////////////////////////
   // Merge bit flips from following:
   //    1. Slot register (Tripple majority protected).
   //    2. Control counter (Tripple majority protected).
   //    3. Handshake handler (Automata encoded with re-dundance).
   //    4. MAC-and-Destroy FSM (Hamming code redundancy)
   ////////////////////////////////////////////////////////////////////////////////////////////////
   assign status_bit_flip_err_set =
      bit_flip_err_datapath |
      err_counter |
      fsm_bit_flip_err |
      err_hsh;

   // Bring-out bit-flip as status signal possibly to security monitor!
   assign macandd_bit_flip = status_bit_flip_err_set;

   ////////////////////////////////////////////////////////////////////////////////////////////////
   ////////////////////////////////////////////////////////////////////////////////////////////////
   // Register map
   ////////////////////////////////////////////////////////////////////////////////////////////////
   ////////////////////////////////////////////////////////////////////////////////////////////////
   macandd_reg_map macandd_reg_map_inst (

      // Reset and clock
      .clk_sys                         (clk_sys),
      .clk_sys_stealed                 (clk_sys_stealed),
      .rst                             (rst),

      // AHB bus
      .ahb_hsel                        (ahb_hsel),
      .ahb_hwrite                      (ahb_hwrite),
      .ahb_haddr                       (ahb_haddr),
      .ahb_hsize                       (ahb_hsize),
      .ahb_hwdata                      (ahb_hwdata),
      .ahb_htrans                      (ahb_htrans),
      .ahb_hready                      (ahb_hready),
      .ahb_hready_out                  (ahb_hready_out),
      .ahb_hrdata                      (ahb_hrdata),

      // Configuration registers (persistent R/W registers)
      .mode_debug                      (mode_debug),
      .mode_clk_f1_en                  (mode_clk_f1_en),
      .mode_clk_f2_en                  (mode_clk_f2_en),
      .mode_kkp                        (mode_kkp),
      .mode_drd                        (mode_drd),

      // CONFIG register
      .config_id                       (config_id),
      .config_fail                     (config_fail),
      .config_ok                       (config_ok),

      // Commands to controller (pulse in stealed domain)
      .command_start                   (command_start),
      .command_next_step               (command_next_step),
      .command_clear_keys              (command_clear_keys),

      // Status bits
      .status_kvld_f1                  (status_kvld_f1),
      .status_kvld_f2                  (status_kvld_f2),

      .status_fread_err                (status_fread_err),
      .status_fwrite_err               (status_fwrite_err),
      .status_fprogram_err             (status_fprogram_err),
      .status_ferase_err               (status_ferase_err),
      .status_fvrfers_err              (status_fvrfers_err),
      .status_atomicity_err            (status_atomicity_err),

      .status_bit_flip_err             (status_bit_flip_err),

      // Control signals from controller (from stealed domain)
      .status_kvld_f1_set              (status_kvld_f1_set),
      .status_kvld_f1_clear            (status_kvld_f1_clear),
      .status_kvld_f2_set              (status_kvld_f2_set),
      .status_kvld_f2_clear            (status_kvld_f2_clear),
      .status_done_set                 (status_done_set),
      .status_step_done_set            (status_step_done_set),

      .status_fread_err_set            (status_fread_err_set),
      .status_fwrite_err_set           (status_fwrite_err_set),
      .status_fprogram_err_set         (status_fprogram_err_set),
      .status_ferase_err_set           (status_ferase_err_set),
      .status_fvrfers_err_set          (status_fvrfers_err_set),
      .status_atomicity_err_set        (status_atomicity_err_set),

      .status_bit_flip_err_set         (status_bit_flip_err_set),

      // Interrupt outputs
      .int_macandd_done                (int_macandd_done),
      .int_macandd_flash_read_err      (int_macandd_flash_read_err),
      .int_macandd_bit_flip_err        (int_macandd_bit_flip_err),

      // Data buffer Inputs Outputs
      .dbuf_addr                       (dbuf_addr),

      .dbuf_read_data_a                (dbuf_read_data_a),
      .dbuf_read_data_b                (dbuf_read_data_b),
      .dbuf_read_data_c                (dbuf_read_data_c),

      // Others
      .macandd_rev_code                (macandd_rev_code),
      .scan_mode                       (scan_mode)
   );


   ////////////////////////////////////////////////////////////////////////////////////////////////
   ////////////////////////////////////////////////////////////////////////////////////////////////
   // MAC-And-Destroy controller
   ////////////////////////////////////////////////////////////////////////////////////////////////
   ////////////////////////////////////////////////////////////////////////////////////////////////
   macandd_controller macandd_controller_inst (

      // Reset and clock
      .clk_sys_stealed                 (clk_sys_stealed),
      .rst                             (rst),

      // Handshakes to external world
      .macandd_compute_req             (macandd_compute_req),
      .macandd_compute_gnt             (macandd_compute_gnt),

      .macandd_data_req                (macandd_data_req),
      .macandd_data_gnt                (macandd_data_gnt),
      .macandd_data_address            (macandd_data_address),
      .macandd_data_write              (macandd_data_write),

      .macandd_key_req                 (macandd_key_req),
      .macandd_key_gnt                 (macandd_key_gnt),
      .macandd_key_index               (macandd_key_index),
      .macandd_key_id                  (macandd_key_id),

      .macandd_rng_req                 (macandd_rng_req),
      .macandd_rng_gnt                 (macandd_rng_gnt),
      .macandd_rng_first               (macandd_rng_first),

      .macandd_flash_req               (macandd_flash_req),
      .macandd_flash_gnt               (macandd_flash_gnt),
      .macandd_flash_err               (macandd_flash_err),
      .macandd_flash_opcode            (macandd_flash_opcode),
      .macandd_flash_address           (macandd_flash_address),

      // Register map config/status signals
      .mode_debug                      (mode_debug),
      .mode_kkp                        (mode_kkp),

      .command_start                   (command_start),
      .command_next_step               (command_next_step),

      .status_kvld_f1                  (status_kvld_f1),
      .status_kvld_f2                  (status_kvld_f2),

      .status_fread_err                (status_fread_err),
      .status_fwrite_err               (status_fwrite_err),
      .status_fprogram_err             (status_fprogram_err),
      .status_ferase_err               (status_ferase_err),
      .status_fvrfers_err              (status_fvrfers_err),
      .status_atomicity_err            (status_atomicity_err),

      .status_bit_flip_err             (status_bit_flip_err),

      .status_kvld_f1_set              (status_kvld_f1_set),
      .status_kvld_f1_clear            (status_kvld_f1_clear),
      .status_kvld_f2_set              (status_kvld_f2_set),
      .status_kvld_f2_clear            (status_kvld_f2_clear),
      .status_done_set                 (status_done_set),
      .status_step_done_set            (status_step_done_set),

      .status_fread_err_set            (status_fread_err_set),
      .status_fwrite_err_set           (status_fwrite_err_set),
      .status_fprogram_err_set         (status_fprogram_err_set),
      .status_ferase_err_set           (status_ferase_err_set),
      .status_fvrfers_err_set          (status_fvrfers_err_set),
      .status_atomicity_err_set        (status_atomicity_err_set),

      // Error outputs
      .err_counter                     (err_counter),
      .err_hsh                         (err_hsh),

      // Datapath control signals
      .f1_key_reg_cmd                  (f1_key_reg_cmd),
      .f2_key_reg_cmd                  (f2_key_reg_cmd),

      .f1_kmac_cmd                     (f1_kmac_cmd),
      .f2_kmac_cmd                     (f2_kmac_cmd),

      .kmac_data_in_sel                (kmac_data_in_sel),

      .cpb_data_sel                    (cpb_data_sel),
      .cpb_data_ce                     (cpb_data_ce),

      .result_set_fail                 (result_set_fail),
      .result_set_ok                   (result_set_ok),

      .flash_write_data_sel            (flash_write_data_sel),
      .flash_write_data_ce             (flash_write_data_ce),
      .flash_write_data_clr            (flash_write_data_clr),
      .flash_sector_clr                (flash_sector_clr),
      .flash_sector_ce                 (flash_sector_ce),

      .slot_register_ce                (slot_register_ce),

      .random_1_val_ce                 (random_1_val_ce),
      .prev_random_number_ce           (prev_random_number_ce),

      .data_out_buffer_clr             (data_out_buffer_clr),

      // Datapath Status signals
      .f1_kmac_busy                    (f1_kmac_busy),
      .f2_kmac_busy                    (f2_kmac_busy),
      .config_id_is_ok                 (config_id_is_ok),
      .mismatch_slot_register          (mismatch_slot_register),
      .mismatch_prev_random_number     (mismatch_prev_random_number),

      // Others
      .rubbish_lsb                     (rubbish[0]),
      .fsm_bit_flip_err                (fsm_bit_flip_err)
   );


   ////////////////////////////////////////////////////////////////////////////////////////////////
   ////////////////////////////////////////////////////////////////////////////////////////////////
   // MAC-And-Destroy datapath
   ////////////////////////////////////////////////////////////////////////////////////////////////
   ////////////////////////////////////////////////////////////////////////////////////////////////
   macandd_datapath macandd_datapath_inst (

        // Reset and clock
        .clk_sys_stealed               (clk_sys_stealed),
        .rst                           (rst),

        // Datapath connections
        .macandd_rng_val               (macandd_rng_val),
        .macandd_data_in               (macandd_data_in),
        .macandd_data_out              (macandd_data_out),
        .macandd_key_val               (macandd_key_val),
        .macandd_flash_write_data      (macandd_flash_write_data),
        .macandd_flash_sector          (macandd_flash_sector),
        .macandd_flash_read_data       (macandd_flash_read_data),

        // Control signals from controller
        .f1_key_reg_cmd                (f1_key_reg_cmd),
        .f2_key_reg_cmd                (f2_key_reg_cmd),
        .f1_kmac_cmd                   (f1_kmac_cmd),
        .f2_kmac_cmd                   (f2_kmac_cmd),
        .kmac_data_in_sel              (kmac_data_in_sel),
        .cpb_data_sel                  (cpb_data_sel),
        .cpb_data_ce                   (cpb_data_ce),
        .result_set_fail               (result_set_fail),
        .result_set_ok                 (result_set_ok),
        .flash_write_data_sel          (flash_write_data_sel),
        .flash_write_data_ce           (flash_write_data_ce),
        .flash_write_data_clr          (flash_write_data_clr),
        .flash_sector_clr              (flash_sector_clr),
        .flash_sector_ce               (flash_sector_ce),
        .slot_register_ce              (slot_register_ce),
        .random_1_val_ce               (random_1_val_ce),
        .prev_random_number_ce         (prev_random_number_ce),
        .data_out_buffer_clr           (data_out_buffer_clr),

        // Register map configuration
        .mode_drd                      (mode_drd),
        .mode_clk_f1_en                (mode_clk_f1_en),
        .mode_clk_f2_en                (mode_clk_f2_en),
        .command_clear_keys            (command_clear_keys),

        .config_id                     (config_id),
        .config_ok                     (config_ok),
        .config_fail                   (config_fail),

        // Config from outside of MAC-And-Destroy controller
        .rubbish                       (rubbish),
        .scan_mode                     (scan_mode),

        // Status signals
        .f1_kmac_busy                  (f1_kmac_busy),
        .f2_kmac_busy                  (f2_kmac_busy),
        .mismatch_slot_register        (mismatch_slot_register),
        .mismatch_prev_random_number   (mismatch_prev_random_number),
        .config_id_is_ok               (config_id_is_ok),

        // Data buffer control / status signals
        .dbuf_addr                     (dbuf_addr),

        .dbuf_read_data_a              (dbuf_read_data_a),
        .dbuf_read_data_b              (dbuf_read_data_b),
        .dbuf_read_data_c              (dbuf_read_data_c),

        // Error (bit flip) on slot register
        .bit_flip_err                  (bit_flip_err_datapath)
    );

endmodule
