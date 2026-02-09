/**************************************************************************************************
* EDB - KECCAK Top
*
*   -   edb_keccak_ctrl module running load and the KECCAK function for rounds_num number of rounds
*
*   -   KECCAK state and round blocks are wrapped into scan_wrapper
*
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
//VCS coverage exclude_module
module edb_keccak_top  import edb_pkg::*; import ts_keccak_pkg::*;(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic               clk_sys_stealed,
        input  logic               rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control Signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic               enable,
        input  logic               scan_mode,
        input  logic               load,
        input  logic               fresh,

        output logic               bit_flip_err,
        output logic               done,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [7:0]         rounds_num,
        input  logic [31:0]        keccak_rate_in,

        output logic [31:0]        keccak_rate_out
    );

    /***********************************************************************************************
    *   EDB/KECCAK ->  Scan wrapper
    ***********************************************************************************************/
    logic                       w_sel_perm;
    logic                       w_sel_xor_mask;
    logic                       w_sel_r_data_in;
    logic                       w_sel_c_data_in;
    logic                       w_sel_r_ce;
    logic                       w_sel_c_ce;
    logic [C_DATA_WIDTH-1:0]    w_s_data_in;
    logic [C_DATA_WIDTH-1:0]    w_data_out;
    logic [7:0]                 w_round_nr;

    /***********************************************************************************************
    *  Scan wrapper -> KECCAK/EDB
    ***********************************************************************************************/
    logic [7:0]                 w_scan_round_nr;
    logic                       w_scan_sel_perm;
    logic                       w_scan_sel_r_data_in;
    logic                       w_scan_sel_c_data_in;
    logic                       w_scan_sel_xor_mask;
    logic                       w_scan_sel_r_ce;
    logic                       w_scan_sel_c_ce;
    logic [C_DATA_WIDTH-1:0]    w_scan_data_in;
    logic [C_DATA_WIDTH-1:0]    w_scan_data_out;

    edb_keccak_ctrl i_edb_keccak_ctrl ( .* );

    scan_wrapper        #(
        .G_INPUT_WIDTH      (   P_KCK_INPUT_WIDTH),
        .G_OUTPUT_WIDTH     (   P_KCK_OUTPUT_WIDTH)
    )  i_scan_wrapper (
        .scan_mode          (   scan_mode),
        .input_sigs         ({  w_round_nr,
                                w_sel_perm,
                                w_sel_xor_mask,
                                w_sel_r_data_in,
                                w_sel_c_data_in,
                                w_sel_r_ce,
                                w_sel_c_ce,
                                w_s_data_in}),

        .input_sigs_scan    ({  w_scan_round_nr,
                                w_scan_sel_perm,
                                w_scan_sel_xor_mask,
                                w_scan_sel_r_data_in,
                                w_scan_sel_c_data_in,
                                w_scan_sel_r_ce,
                                w_scan_sel_c_ce,
                                w_scan_data_in}),

        .output_sigs        ({  w_data_out }),

        .output_sigs_scan   ({  w_scan_data_out })
    );

    edb_keccak_wrapper i_edb_keccak_wrapper_no_scan(
        .round_nr           (w_scan_round_nr), //[5]

        .clk                (clk_sys_stealed),
        .absorb_string_bit  (1'b0),
        .xor_c_head         (1'b0),
        .sel_perm           (w_scan_sel_perm),   //0 -> rotating, 1 -> next state from round output
        .sel_r_tail         (1'b0), //rate higher chunk <= rate lower chunk

        .sel_r_data_in      (w_scan_sel_r_data_in), //sel input data to rate
        .sel_c_data_in      (w_scan_sel_c_data_in), //sel input data to capacity

        .sel_xor_mask       (w_scan_sel_xor_mask),  //xor r with data_in
        .rate_ce            (w_scan_sel_r_ce),      //clock en
        .capacity_ce        (w_scan_sel_c_ce),

        .data_in            (w_scan_data_in),       //data in [P_DATA_WIDTH]
        .string_bit         (1'b0),

        .data_out           (w_data_out)

       );




endmodule;