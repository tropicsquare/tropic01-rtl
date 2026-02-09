/**************************************************************************************************
***************************************************************************************************
* ISAP-K-128 Top
*
* Implements Isap-K-128 according to ISAP 2.0
*   (https://isap.iaik.tugraz.at/files/isapv20.pdf)
*
* Underlying sponge implementation is protected according to paper:
*   "Changing of the Guards:
*       A Simple and Efficient Method for Achieving Uniformity in Threshold Sharing"
*
*  Contains:
*   - Isap controller
*   - Isap datapath
*   - Isap scan wrapper
*
*  Inputs:
*   - Data to be encrypted / decrypted (data_in).
*   - Encryption key (key_in).
*   - Nonce (nonce_in), shall be different for each encryption. When decrypting, shall be equal
*     to a value used for encryption.
*
*  Outputs:
*   - Encrypted / decrypted data (data_out)
*   - Authentication tag (tag)
*   - Indication a tag is OK
*
***************************************************************************************************
***************************************************************************************************
* Data format
***************************************************************************************************
***************************************************************************************************
* Keccak permutation used in ISAP has p=400 and rate = 18 bytes (144 bits).
* IO Data width of ISAP is 16 bits. Therefore to load "rate" bytes once,
* user needs to load data 9 times (9*16=144).
*
* Data format is little endian. Byte-stream of plaintext/ciphertext is loaded like so:
*       15       8 7        0
*      |  Byte 1  |  Byte 0  |      Word 1
*      |  Byte 3  |  Byte 2  |      Word 2
*                ...
*      |  Byte 17 |  Byte 16 |      Word 9
*
* If ciphertext/plaintext is not aligned to 18 bytes, user must pad the data to multiple of
* 18 bytes. Padding is like so:
*   - Single byte of 0x80
*   - Remaining bytes of 0x00 until multiple of 18 bytes is loaded.
*
***************************************************************************************************
***************************************************************************************************
* Nonce and Key format
***************************************************************************************************
***************************************************************************************************
*
* Format of "nonce_in", "key_in" and "tag" are also little endian:
*
*    127     120 119     112       ...        15       8 7        0
*   |  Byte 15  |  Byte 14  |      ...       |  Byte 1  |  Byte 0  |
*
***************************************************************************************************
***************************************************************************************************
* Operation protocol
***************************************************************************************************
***************************************************************************************************
*
* ISAP Core supports following operations:
*
*   Sponge preparation (SPONGE_PREP):
*       Inputs: Random values for threshold sharing
*
*   Encryption / Decryption (ISAP_ENC):
*       Inputs: Key, Nonce, Authenticated data, Message (Plaintext / Ciphetext)
*       Outputs: Message (Ciphertext / Plaintext)
*
*   MAC computation and check (ISAP_MAC):
*       Inputs: Key, Nonce, Authenticated data, Ciphertext, (Tag)
*       Outputs: Status indicating that a Tag is correct/incorrect or a tag itself
*
* To encrypt data by ISAP core, a system that integrates ISAP core needs to execute:
*       1. SPONGE_PREP
*       2. ISAP_ENC
*       3. ISAP_MAC
*
* To decrypt data, a system that integrates ISAP Core needs to execute:
*       1. SPONGE_PREP
*       1. ISAP_MAC
*       2. Check tag matches, if not DO NOT PROCEED TO ISAP_ENC !!!
*       3. ISAP_ENC
*
***************************************************************************************************
* SPONGE_PREP
***************************************************************************************************
*  To initialize ISAP core sponge function, execute following:
*    1. Set "data_in_type=C_ISAP_DIN_SHARE_A".
*    2. Repeat 25 times following:
*           "data_in_valid=1" and "data_in=<random value>" for single cycle.
*       Each <random value> shall be different.
*    3. Set "data_in_type=C_ISAP_DIN_SHARE_B".
*    4. Repeat 25 times following:
*           "data_in_valid=1" and "data_in=<random value>" for single cycle.
*       Each <random value> shall be different.
*    5. Set "data_in_type=C_ISAP_DIN_GUARD" and "data_in=<random_value>" for single cycle.
*    6. Set "compute_share_c=1" for single cycle.
*    7. ISAP core sets "busy=1".
*    8. Wait until "busy=0".
*
*  Note:
*   If a system that integrates ISAP core does not have sufficient entropy available to provide
*   fresh Share A and B before each ISAP_ENC and ISAP_MAC, it may only execute steps 6-8 of
*   SPONGE_PREP. The effect will be that previous sponge state will be treated as random rubbish,
*   and Sponge C will be re-computed from A ^ B. Thus, after step 8, it is always valid that:
*       A ^ B ^ C = 0
*
*   Loading share A and share B needs to be done at least once after power-up of a system.
*   Otherwise, ISAP datapath would need to be deposited with random values to avoid X flooding.
*   !!! DO NOT USE FORCE/DEPOSIT TO INITIALIZE SPONGE STATES !!!
*
***************************************************************************************************
* ISAP_ENC
***************************************************************************************************
*
* ISAP_ENC consists of following steps:
*   1. Initialization
*   2. Load Message - Plaintext (encryption) / ciphertext (decryption) in this context
*                      (see section below)
*
* Initialization:
*   1. Set "init_enc=1" for single clock cycle.
*   2. ISAP core sets "busy=1".
*   3. Wait until ISAP core sets "busy=0".
*
* Note: key_in and nonce_in must be valid and stable during ISAP_ENC Initialization.
*
* Loading message (message = plaintext for encryption, ciphertext for decryption):
*   1. n = 0 (n is auxiliarly variable)
*   2. Set "data_in_valid=1", "data_in_type=C_ISAP_DIN_MESSAGE" and "data_in" to 2 bytes
*      of message for single cycle.
*   3. n = n + 1
*   4. If n < 9 go to step 2, otherwise go to next step.
*   5. Set "compute_enc_permutation=1" for single cycle. ISAP sets "busy=1". Wait until ISAP core
*      sets "busy=0".
*   6. If whole message was loaded, then finish. Otherwise go to step 2 Otherwise go to next step.
*
*   When user loads 2 bytes of message (plaintext / ciphertext) in clock cycle x, ISAP core provides
*   2 bytes of ciphertext/plaintext in cycle x+2.
*
*   User always needs to load at multiple of 18 bytes of message! Even if message has 0 length, user
*   needs to add at least single padding byte (0x80). Then user fills remaining bytes
*   (till 18) with 0x00.
*
***************************************************************************************************
* ISAP_MAC
***************************************************************************************************
*
* ISAP_MAC consists of following steps:
*   1. Initialization
*   2. Load associated data
*   3. Load ciphertext
*   4. Finish tag
*
* After these 4 steps "tag_out" contains result of tag calculation. At this point in time
* following is valid:
*    if (tag_out == tag_in) then
*       tag_ok = C_ISAP_TAG_VALID
*    else
*       tag_ok = C_ISAP_TAG_INVALID
*
* Initialization:
*   1. Set "init_mac=1" for single clock cycle.
*   2. ISAP core sets "busy=1".
*   3. Wait until ISAP sets "busy=0".
*
* Note: nonce_in must be valid and stable during ISAP_MAC Initialization.
*
* Load associated data:
*   1. n = 0 (n is auxiliarly variable)
*   2. Set "data_in_valid=1", "data_in_type=C_ISAP_DIN_ASS_DATA" and "data_in" to 2 bytes
*      of associated data for single cycle.
*   3. n = n + 1
*   4. If n < 9 go to step 2, otherwise go to next step
*   5. Set "compute_mac_permutation=1" for single cycle. ISAP sets "busy=1". Wait until ISAP
*      sets "busy=0".
*   6. If there is more data to load, go to step 2, otherwise go to next step.
*   7. Set "finish_ass_data=1" for single clock cycle.
*
*   User always needs to load multiple of 18 bytes of associated data! Even if associated data
*   have 0 length, user needs to add at least single padding byte (0x80). Then user fills
*   remaining bytes (till 18) with 0x00.
*
* Loading ciphertext:
*   1. n = 0 (n is auxiliarly variable)
*   2. Set "data_in_valid=1", "data_in_type=C_ISAP_DIN_CIPHERTEXT" and "data_in" to 2 bytes
*      of "text" for single cycle.
*   3. n = n + 1
*   4. If n < 9 go to step 2, otherwise go to next step
*   5. Set "compute_mac_permutation=1" for single cycle. ISAP sets "busy=1". Wait until ISAP
*      sets "busy=0".
*   6. If there is more ciphertext to load, go to step 2 Otherwise go to next step.
*
* Finish MAC consists of following steps:
*   1. Set "finish_mac=1" fr single cycle. ISAP core sets "busy=1".
*   2. Wait until "busy=0".
*
* Note: key_in must be valid and stable during ISAP_MAC Finish MAC.
*
***************************************************************************************************
***************************************************************************************************
* Throughput considerations
***************************************************************************************************
***************************************************************************************************
*
* SPONGE_PREPARE:       75 cycles
* ISAP_ENC:             1641 + (21 / 18) * L_{M}
* ISAP_MAC:             1756 + (29 / 18) * L_{A} + (21 / 18) * L_{M}
*
* L_{M} - Length of Message in bytes
* L_{A} - Length of Associated data in bytes
*
* Example:
*   Encrypting 512-bytes of data with no associated data (only dummy round with padding) with
*   80 MHz clk frequency takes:
*       ISAP_ENC ~= 28 us
*       ISAP_MAC ~= 30 us
*
***************************************************************************************************
***************************************************************************************************
* Implementation considerations:
***************************************************************************************************
***************************************************************************************************
*   Keccak states (3 x 400 bits) are implemented from DFFs without set/reset.
*   This is to reduce area. When keeping the procedure above, all states will correctly
*   initialize. If your design is flooding with Xs, its likely that you don't control the
*   core correctly. !!! DO NOT USE ANY FORCES OF X VALUES !!!
*
***************************************************************************************************
***************************************************************************************************
* Testability considerations:
***************************************************************************************************
***************************************************************************************************
*   Datapath of this core is intended to be excluded from scan chain for security reasons.
*   It shall be tested by a functional test. All control signals going from controller to
*   datapath are bypassed in scan mode to provide observability of signals feeding into
*   non-scanned design part.
*
***************************************************************************************************
***************************************************************************************************
* Power consumption considerations:
***************************************************************************************************
***************************************************************************************************
*   Keccak states are implemented with inferred clock gating. However, these are still many flip
*   flops and hierarchical clock gating is beneficial for ISAP Core. A system that integrates
*   this core may gate clock for the core. A clock for ISAP core shall be enabled:
*       - When "data_in_valid=1" in cycle N, then clock shall be enabled in cycles N, N+1
*       - In any cycle when "busy=1".
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_isap_k_128_top import ts_isap_k_128_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Manufacturing testability
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        scan_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        data_in_valid,
        input  logic [2:0]                  data_in_type,

        input  logic                        compute_share_c,
        input  logic                        init_enc,
        input  logic                        init_mac,

        input  logic                        compute_enc_permutation,
        input  logic                        compute_mac_permutation,

        input  logic                        finish_ass_data,
        input  logic                        finish_mac,

        output logic                        busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [15:0]                 data_in,
        input  logic [127:0]                key_in,
        input  logic [127:0]                nonce_in,
        input  logic [127:0]                tag_in,

        output logic [15:0]                 data_out,
        output logic [127:0]                tag_out,

        output logic [7:0]                  tag_ok,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Error output - Indicates bit flip on FSM state vector
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        bit_flip_err
    );

    // Control signals (data mux)
    logic           iv_sel;
    logic           string_sel;
    logic [2:0]     data_in_sel;
    logic [6:0]     sel_cnt;
    logic           state_cache_ce;

    // Control signals for sponges A,B,C
    logic           sel_perm;
    logic           sel_r_tail_a_b_c;
    logic           sel_r_data_in_a;
    logic           sel_c_data_in_a;
    logic           sel_c_data_in_b;
    logic           sel_c_data_in_c;
    logic           xor_c_head_a;
    logic           absorb_string_bit_a;
    logic           sel_xor_mask;
    logic           state_a_rate_ce;
    logic           state_a_capacity_ce;
    logic           state_b_rate_ce;
    logic           state_b_capacity_ce;
    logic           state_c_rate_ce;
    logic           state_c_capacity_ce;

    // Preload guards register
    logic           guards_pload;
    logic           guards_ce;

    // Round number
    logic [4:0]     round_nr;

    // Ungate state propagation for tag compute
    logic           ungate_tag;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Scanned versions of datapath signals
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Inputs
    logic           iv_sel_scan;
    logic           string_sel_scan;
    logic [2:0]     data_in_sel_scan;
    logic [6:0]     sel_cnt_scan;
    logic           state_cache_ce_scan;
    logic           sel_perm_scan;
    logic           sel_r_tail_a_b_c_scan;
    logic           sel_r_data_in_a_scan;
    logic           sel_c_data_in_a_scan;
    logic           sel_c_data_in_b_scan;
    logic           sel_c_data_in_c_scan;
    logic           xor_c_head_a_scan;
    logic           absorb_string_bit_a_scan;
    logic           sel_xor_mask_scan;
    logic           state_a_rate_ce_scan;
    logic           state_a_capacity_ce_scan;
    logic           state_b_rate_ce_scan;
    logic           state_b_capacity_ce_scan;
    logic           state_c_rate_ce_scan;
    logic           state_c_capacity_ce_scan;
    logic           guards_pload_scan;
    logic           guards_ce_scan;
    logic [4:0]     round_nr_scan;
    logic           ungate_tag_scan;
    logic [15:0]    data_in_scan;
    logic [127:0]   key_in_scan;
    logic [127:0]   nonce_in_scan;

    // Outputs
    logic [15:0]    data_out_i;
    logic [127:0]   tag_out_i;


    //////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP Controller
    //////////////////////////////////////////////////////////////////////////////////////////////
    ts_isap_k_128_controller ts_isap_k_128_controller_inst (

        // Clock and synchronized reset
        .clk                        (clk),
        .rst                        (rst),

        // Control signals from outside
        .data_in_valid              (data_in_valid),
        .data_in_type               (data_in_type),

        .compute_share_c            (compute_share_c),
        .init_enc                   (init_enc),
        .init_mac                   (init_mac),

        .compute_enc_permutation    (compute_enc_permutation),
        .compute_mac_permutation    (compute_mac_permutation),

        .finish_ass_data            (finish_ass_data),
        .finish_mac                 (finish_mac),

        // Control signals to Datapath (Input Mux)
        .iv_sel                     (iv_sel),
        .string_sel                 (string_sel),
        .data_in_sel                (data_in_sel),
        .sel_cnt                    (sel_cnt),
        .state_cache_ce             (state_cache_ce),

        // Control signals to Datapath (Sponge functions)
        .sel_perm                   (sel_perm),
        .sel_r_tail_a_b_c           (sel_r_tail_a_b_c),
        .sel_r_data_in_a            (sel_r_data_in_a),
        .sel_c_data_in_a            (sel_c_data_in_a),
        .sel_c_data_in_b            (sel_c_data_in_b),
        .sel_c_data_in_c            (sel_c_data_in_c),

        .xor_c_head_a               (xor_c_head_a),
        .absorb_string_bit_a        (absorb_string_bit_a),
        .sel_xor_mask               (sel_xor_mask),

        .state_a_rate_ce            (state_a_rate_ce),
        .state_a_capacity_ce        (state_a_capacity_ce),
        .state_b_rate_ce            (state_b_rate_ce),
        .state_b_capacity_ce        (state_b_capacity_ce),
        .state_c_rate_ce            (state_c_rate_ce),
        .state_c_capacity_ce        (state_c_capacity_ce),

        .guards_pload               (guards_pload),
        .guards_ce                  (guards_ce),
        .round_nr                   (round_nr),
        .ungate_tag                 (ungate_tag),

        // Status signals
        .busy                       (busy),

        // Error output - Indicates bit flip on FSM state vector
        .bit_flip_err               (bit_flip_err)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Scan wrapper
    ///////////////////////////////////////////////////////////////////////////////////////////////
    scan_wrapper #(
        .G_INPUT_WIDTH              (308),
        .G_OUTPUT_WIDTH             (144)
    ) scan_wrapper_inst (

        // Scan mode control
        .scan_mode                  (scan_mode),

        // Inputs to datapath
        .input_sigs                 ({iv_sel,
                                      string_sel,
                                      data_in_sel,
                                      sel_cnt,
                                      state_cache_ce,
                                      sel_perm,
                                      sel_r_tail_a_b_c,
                                      sel_r_data_in_a,
                                      sel_c_data_in_a,
                                      sel_c_data_in_b,
                                      sel_c_data_in_c,
                                      xor_c_head_a,
                                      absorb_string_bit_a,
                                      sel_xor_mask,
                                      state_a_rate_ce,
                                      state_a_capacity_ce,
                                      state_b_rate_ce,
                                      state_b_capacity_ce,
                                      state_c_rate_ce,
                                      state_c_capacity_ce,
                                      guards_pload,
                                      guards_ce,
                                      round_nr,
                                      ungate_tag,
                                      data_in,
                                      key_in,
                                      nonce_in
                                    }),

        .input_sigs_scan            ({iv_sel_scan,
                                      string_sel_scan,
                                      data_in_sel_scan,
                                      sel_cnt_scan,
                                      state_cache_ce_scan,
                                      sel_perm_scan,
                                      sel_r_tail_a_b_c_scan,
                                      sel_r_data_in_a_scan,
                                      sel_c_data_in_a_scan,
                                      sel_c_data_in_b_scan,
                                      sel_c_data_in_c_scan,
                                      xor_c_head_a_scan,
                                      absorb_string_bit_a_scan,
                                      sel_xor_mask_scan,
                                      state_a_rate_ce_scan,
                                      state_a_capacity_ce_scan,
                                      state_b_rate_ce_scan,
                                      state_b_capacity_ce_scan,
                                      state_c_rate_ce_scan,
                                      state_c_capacity_ce_scan,
                                      guards_pload_scan,
                                      guards_ce_scan,
                                      round_nr_scan,
                                      ungate_tag_scan,
                                      data_in_scan,
                                      key_in_scan,
                                      nonce_in_scan
                                    }),

        // Outputs from datapath
        .output_sigs                ({data_out_i,
                                      tag_out_i
                                    }),

        .output_sigs_scan           ({data_out,
                                      tag_out})
    );

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Datapath
    //////////////////////////////////////////////////////////////////////////////////////////////
    ts_isap_k_128_datapath #(
        .P_LANE_WIDTH               (16),
        .P_RATE                     (18),
        .P_NUM_ROUNDS               (20)
    ) ts_isap_k_128_datapath_no_scan_inst (
        // Clock and synchronized reset
        .clk                        (clk),
        .rst                        (rst),

        // Control signals to Input Mux
        .iv_sel                     (iv_sel_scan),
        .string_sel                 (string_sel_scan),
        .data_in_sel                (data_in_sel_scan),
        .sel_cnt                    (sel_cnt_scan),
        .state_cache_ce             (state_cache_ce_scan),

        // Control signals to Sponge functions
        .sel_perm                   (sel_perm_scan),
        .sel_r_tail_a_b_c           (sel_r_tail_a_b_c_scan),
        .sel_r_data_in_a            (sel_r_data_in_a_scan),
        .sel_c_data_in_a            (sel_c_data_in_a_scan),
        .sel_c_data_in_b            (sel_c_data_in_b_scan),
        .sel_c_data_in_c            (sel_c_data_in_c_scan),

        .xor_c_head_a               (xor_c_head_a_scan),
        .absorb_string_bit_a        (absorb_string_bit_a_scan),
        .sel_xor_mask               (sel_xor_mask_scan),

        .state_a_rate_ce            (state_a_rate_ce_scan),
        .state_a_capacity_ce        (state_a_capacity_ce_scan),
        .state_b_rate_ce            (state_b_rate_ce_scan),
        .state_b_capacity_ce        (state_b_capacity_ce_scan),
        .state_c_rate_ce            (state_c_rate_ce_scan),
        .state_c_capacity_ce        (state_c_capacity_ce_scan),

        .guards_pload               (guards_pload_scan),
        .guards_ce                  (guards_ce_scan),
        .round_nr                   (round_nr_scan),
        .ungate_tag                 (ungate_tag_scan),

        // Datapath connections
        .data_in                    (data_in_scan),
        .key_in                     (key_in_scan),
        .nonce_in                   (nonce_in_scan),

        .data_out                   (data_out_i),
        .tag_out                    (tag_out_i)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Check valid tag
    // Do it here, not in datapath since its combo logic only and there is no need to increase
    // number of signals going through the scan wrapper
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign tag_ok = (tag_in == tag_out) ? C_ISAP_TAG_VALID : C_ISAP_TAG_INVALID;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on

endmodule