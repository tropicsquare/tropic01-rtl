/**************************************************************************************************
* SHA512 / FIPS PUB 180/4 / Tropic Square implementation
***************************************************************************************************
* Operation protocol:
***************************************************************************************************
*
*  Hash register(context) initialization:
*     1. External system sets hash_init=1 for single clock cycle.
*     2. SHA512 unit sets busy=1.
*     2. Hash unit initializes hash register and sets busy = 0.
*
*  Hash calculation:
*     1. External system sets compute_round=1. In the same cycle "message" signal
*        shall contain 1024 bit block of message.
*     2. SHA512 unit sets busy=1. External system shall keep "message" stable until busy=0.
*     2. SHA512 unit performs calculation of next hash value. When finished, it sets busy=0.
*     4. Output signal "hash_val" contains current value of hash.
*
*  Warning: External system shall never set compute_round=1 or hash_init=1 when busy=1.
*
*  Note: Input message shall be padded according to FIPS PUB 180/4 by a system that integrates
*        this unit!
*
***************************************************************************************************
* Bandwidth:
***************************************************************************************************
*      Single message block (1024 bit) calculation lasts 331 cycles. At 12.5 ns clock period,
*      this gives:
*          Maximal possible hashing bandwidth: 80 000 000 / 331 = 25.8 MB/s
*
*      Such bandwidth should be sufficient for TASSIC needs.
*
***************************************************************************************************
* Implementation considerations:
***************************************************************************************************
*   Datapath registers are implemented from flops without set/rest to save area!
*
***************************************************************************************************
* Testability considerations:
***************************************************************************************************
*   Datapath of this core is intended to be excluded from scan chain for security reasons.
*   It shall be tested by functional test. All control signals going from controller to
*   datapath are bypassed in scan mode to provide observability of signals feeding into
*   non-scanned design part.
*
***************************************************************************************************
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_sha_512_top import ts_sha_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                clk,
        input  logic                rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control and status signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Do next round of SHA512 calculation
        input  logic                compute_round,

        // Initialize hash unit (clear context)
        input  logic                hash_init,

        // Unit is computing
        output logic                busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Next block of input message. Must be already padded by integrating system.
        //  1023 / 960 / M0  / First 64/bit block of message
        //      ...
        //    63 /  0  / M15 / Last 64/bit block of message
        input logic [1023:0]        message,

        // Current hash value (valid after busy goes to 0)
        output logic [511:0]        hash_val,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Manufacturing testability
        ///////////////////////////////////////////////////////////////////////////////////////////
        input logic                 scan_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Fault resistance
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                bit_flip_err
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Clock enables for datapath
    logic [7:0]     hash_ce;
    logic           abcdefgh_ce;
    logic           w_ce;
    logic           w_i_ce;
    logic           w_plus_k_ce;
    logic           t1_ce;

    // Selector for state variable next state
    //  0 / Choose initial value (previous H0 / H7)
    //  1 / Choose new value (calculation step)
    logic           abcdefgh_init;

    // Round counter
    logic [6:0]     rnd_cnt;

    // Multiplexor counter
    logic [2:0]     mux_cnt;

    // Reset for Hash register - No need to mux out of scan -> Already handled by rst_reg!
    logic           rst_hash_reg;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Scanned alternatives
    ///////////////////////////////////////////////////////////////////////////////////////////////

    logic [7:0]     hash_ce_scan;
    logic           abcdefgh_ce_scan;
    logic           w_ce_scan;
    logic           w_i_ce_scan;
    logic           w_plus_k_ce_scan;
    logic           t1_ce_scan;

    logic           abcdefgh_init_scan;

    logic [6:0]     rnd_cnt_scan;
    logic [2:0]     mux_cnt_scan;

    // Internal calculation output
    logic [511:0]   hash_val_i;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_sha_256_512_controller  #(
        .P_NUM_ROUNDS           (C_NUM_SHA512_ROUNDS)
    ) ts_sha_512_controller_inst (
        .rst                    (rst),
        .clk                    (clk),

        // Control / Status signals from out of the core
        .compute_round          (compute_round),
        .hash_init              (hash_init),

        .busy                   (busy),

        // Control signals to datapath
        .rst_hash_reg           (rst_hash_reg),

        .hash_ce                (hash_ce),
        .abcdefgh_ce            (abcdefgh_ce),
        .w_ce                   (w_ce),
        .w_i_ce                 (w_i_ce),
        .w_plus_k_ce            (w_plus_k_ce),
        .t1_ce                  (t1_ce),

        .abcdefgh_init          (abcdefgh_init),
        .rnd_cnt                (rnd_cnt),
        .mux_cnt                (mux_cnt),
        .scan_mode              (scan_mode),

        .bit_flip_err           (bit_flip_err)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Scan wrapper
    ///////////////////////////////////////////////////////////////////////////////////////////////
    scan_wrapper #(
        .G_INPUT_WIDTH          (24),
        .G_OUTPUT_WIDTH         (512)
    ) scan_wrapper_inst (

        // Scan mode control
        .scan_mode              (scan_mode),

        // Inputs to datapath
        .input_sigs             ({hash_ce,
                                  abcdefgh_ce,
                                  w_ce,
                                  w_i_ce,
                                  w_plus_k_ce,
                                  t1_ce,
                                  abcdefgh_init,
                                  rnd_cnt,
                                  mux_cnt}),

        .input_sigs_scan        ({hash_ce_scan,
                                  abcdefgh_ce_scan,
                                  w_ce_scan,
                                  w_i_ce_scan,
                                  w_plus_k_ce_scan,
                                  t1_ce_scan,
                                  abcdefgh_init_scan,
                                  rnd_cnt_scan,
                                  mux_cnt_scan}),

        // Outputs from datapath
        .output_sigs            ({hash_val_i}),

        .output_sigs_scan       ({hash_val})
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Datapath
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_sha_512_datapath ts_sha_512_datapath_no_scan_inst (
        .rst_hash_reg           (rst_hash_reg),
        .clk                    (clk),
        .message                (message),
        .hash_val               (hash_val_i),

        // Clock enable for datapath
        .hash_ce                (hash_ce_scan),
        .abcdefgh_ce            (abcdefgh_ce_scan),
        .w_ce                   (w_ce_scan),
        .w_i_ce                 (w_i_ce_scan),
        .w_plus_k_ce            (w_plus_k_ce_scan),
        .t1_ce                  (t1_ce_scan),

        // Selector for state variable next state
        //  0 / Choose initial value (previous H0 / H7)
        //  1 / Choose new value (calculation step)
        .abcdefgh_init          (abcdefgh_init_scan),

        // Round counter
        .rnd_cnt                (rnd_cnt_scan),
        .mux_cnt                (mux_cnt_scan)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on


endmodule