/**************************************************************************************************
* ISAP-K-128 controller FSM
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Encoding generated with:
* $ ./util/design/sparse-fsm-encode.py -d 4 -m 23 -n 10 \
*      -s 541973075 --language=sv
*
* Hamming distance histogram:
*
*  0: --
*  1: --
*  2: --
*  3: --
*  4: |||||||||||||||||||| (46.25%)
*  5: || (6.72%)
*  6: ||||||||||||||| (36.76%)
*  7:  (1.98%)
*  8: ||| (7.91%)
*  9: --
* 10:  (0.40%)
*
* Minimum Hamming distance: 4
* Maximum Hamming distance: 10
* Minimum Hamming weight: 1
* Maximum Hamming weight: 8
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_isap_k_128_controller import ts_isap_k_128_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals from outside of ISAP Core
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Control signals from outside of the core
        input  logic                        data_in_valid,
        input  logic [2:0]                  data_in_type,

        input  logic                        compute_share_c,
        input  logic                        init_enc,
        input  logic                        init_mac,

        input  logic                        compute_enc_permutation,
        input  logic                        compute_mac_permutation,

        input  logic                        finish_ass_data,
        input  logic                        finish_mac,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals to Datapath (Input Mux)
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Initialization vector type:
        //      0 - IVKE - Encryption Key (for ISAP_ENC)
        //      1 - IVKA - Authentication Key (for ISAP_MAC)
        output logic                        iv_sel,

        // Nonce selector:
        //      0 - ISAP nonce (input to the algorithm)
        //      1 - Bottom K bits of previous sponge state
        output logic                        string_sel,

        // Data input selector for sponge
        output logic [2:0]                  data_in_sel,

        // Selector counter
        output logic [6:0]                  sel_cnt,

        // Save string (Y) for ISAP_RK during ISAP_MAC
        output  logic                       state_cache_ce,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals to Datapath (Sponge functions)
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Permutation selector -> Next state given by round output
        output logic                        sel_perm,

        // Direct feed of top of the "rate" part of the state with bottom of "rate" part of
        // the state
        output logic                        sel_r_tail_a_b_c,

        // Select "data_in" as input data source to "rate" / "capacity" parts of the state
        output logic                        sel_r_data_in_a,

        output logic                        sel_c_data_in_a,
        output logic                        sel_c_data_in_b,
        output logic                        sel_c_data_in_c,

        // XOR 1 into head (last bit of state) of capacity of sponge A
        output logic                        xor_c_head_a,

        // Absorb single bit of ISAP nonce
        output logic                        absorb_string_bit_a,

        // Select bottom of "rate" part of the state as XOR mask
        output logic                        sel_xor_mask,

        // Clock enables for parts of states
        output logic                        state_a_rate_ce,
        output logic                        state_a_capacity_ce,
        output logic                        state_b_rate_ce,
        output logic                        state_b_capacity_ce,
        output logic                        state_c_rate_ce,
        output logic                        state_c_capacity_ce,

        // Preload guards register
        output logic                        guards_pload,
        output logic                        guards_ce,

        // Round number
        output logic [4:0]                  round_nr,

        // Enable the tag ungating
        output logic                        ungate_tag,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Error output - Indicates bit flip on FSM state vector
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        bit_flip_err
    );

    typedef enum logic [9:0] {
        ST_IDLE                     = 10'b1001011100,

        // Compute C share
        ST_COMP_SHARE_C             = 10'b0101111110,

        // Compute permutation (both during ISAP_ENC and ISAP_MAC)
        ST_COMP_PERM                = 10'b0011100101,

        // Encryption round key initialization
        ST_ENC_RK_INIT              = 10'b0101100011,
        ST_ENC_RK_PK_FIRST          = 10'b1011111011,
        ST_ENC_RK_ABS_NONCE         = 10'b1110000101,
        ST_ENC_RK_PB                = 10'b0111001010,
        ST_ENC_RK_PK_LAST           = 10'b0000000010,
        ST_ENC_RK_ROTATE            = 10'b1010001000,
        ST_ENC_RK_SHIFT_NONCE       = 10'b1111100110,
        ST_ENC_FIRST_PE             = 10'b0000011111,

        // MAC initialization
        ST_MAC_INIT                 = 10'b0001001001,
        ST_MAC_FIRST_PH             = 10'b1100010000,

        // MAC Finish
        ST_MAC_SAVE_STRING          = 10'b0110111000,
        ST_MAC_CLEAN_SPONGE         = 10'b1100101010,
        ST_MAC_RK_INIT              = 10'b0111010100,
        ST_MAC_RK_PK_FIRST          = 10'b0110010011,
        ST_MAC_RK_ABS_NONCE         = 10'b1001000111,
        ST_MAC_RK_PB                = 10'b0001110000,
        ST_MAC_RK_PK_LAST           = 10'b1101110101,
        ST_MAC_RK_ROTATE            = 10'b1010010110,
        ST_MAC_RK_SHIFT_CACHE       = 10'b0100101101,
        ST_ENC_LAST_PH              = 10'b1000100001

    } t_isap_ctrl_fsm;

    t_isap_ctrl_fsm     curr_state;
    t_isap_ctrl_fsm     next_state;
    logic               curr_state_ce;

    // Round counter - Used to count Keccak rounds
    logic [4:0]         round_cnt_d;
    logic [4:0]         round_cnt_q;
    logic               round_cnt_ce;
    logic               round_cnt_zero;

    // Selector counter - Used to count Keccak sponge preloads and modifications
    logic [6:0]         sel_cnt_d;
    logic [6:0]         sel_cnt_q;
    logic               sel_cnt_ce;
    logic               sel_cnt_zero;

    // Registered version of input control signals
    logic               data_in_valid_q;
    logic [2:0]         data_in_type_q;

    logic               init_enc_q;
    logic               init_mac_q;

    logic               compute_enc_permutation_q;
    logic               compute_mac_permutation_q;
    logic               compute_share_c_q;

    logic               finish_ass_data_q;
    logic               finish_mac_q;

    // Control signals to Datapath (Sponge functions) from FSM
    logic               fsm_sel_c_data_in_a;
    logic               fsm_sel_c_data_in_c;

    logic               fsm_sel_xor_mask;

    logic               fsm_state_a_rate_ce;
    logic               fsm_state_a_capacity_ce;
    logic               fsm_state_b_rate_ce;
    logic               fsm_state_b_capacity_ce;
    logic               fsm_state_c_rate_ce;
    logic               fsm_state_c_capacity_ce;

    // FSM outputs
    logic               keccak_states_ce;

    // Other signals
    logic               busy_set;
    logic               busy_clr;

    logic               loading_share_a;
    logic               loading_share_b;
    logic               loading_message;
    logic               loading_ass_data;
    logic               loading_ciphertext;

    logic               ungate_tag_d;

    logic               bit_flip_err_set;
    logic               bit_flip_err_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registering inputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge rst or posedge clk)
    begin
        if (rst) begin
            data_in_valid_q <= '0;
            data_in_type_q <= '0;
            init_enc_q <= '0;
            init_mac_q <= '0;
            compute_enc_permutation_q <= '0;
            compute_mac_permutation_q <= '0;
            compute_share_c_q <= '0;
            finish_ass_data_q <= '0;
            finish_mac_q <= '0;
        end else begin
            data_in_valid_q <= data_in_valid;
            data_in_type_q <= data_in_type;
            init_enc_q <= init_enc;
            init_mac_q <= init_mac;
            compute_enc_permutation_q <= compute_enc_permutation;
            compute_mac_permutation_q <= compute_mac_permutation;
            finish_ass_data_q <= finish_ass_data;
            finish_mac_q <= finish_mac;
            compute_share_c_q <= compute_share_c;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin : next_state_decoder
        case (curr_state)

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Wait until one of the input signals to be active to kick-off an action
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_IDLE:
        begin
            if (compute_share_c_q) begin
                next_state = ST_COMP_SHARE_C;
            end else if (compute_enc_permutation_q | compute_mac_permutation_q) begin
                next_state = ST_COMP_PERM;
            end else if (init_enc_q) begin
                next_state = ST_ENC_RK_INIT;
            end else if (init_mac_q) begin
                next_state = ST_MAC_INIT;
            end else if (finish_mac_q) begin
                next_state = ST_MAC_SAVE_STRING;
            end else begin
                next_state = ST_IDLE;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute share C
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_COMP_SHARE_C:
            next_state = ST_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute permutation
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_COMP_PERM:
            next_state = ST_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Preload sponge with K || IV_{KE}
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_INIT:
            next_state = ST_ENC_RK_PK_FIRST;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_PK_FIRST:
            next_state = ST_ENC_RK_ABS_NONCE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Absorb signle bit of Nonce to ISAP_RK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_ABS_NONCE:
        begin
            if (sel_cnt_zero)
                next_state = ST_ENC_RK_PK_LAST;
            else
                next_state = ST_ENC_RK_PB;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pB during ISAP_RK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_PB:
            next_state = ST_ENC_RK_ABS_NONCE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pK during ISAP_RK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_PK_LAST:
            next_state = ST_ENC_RK_ROTATE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Rotate sponge to get the Nonce to its bottom
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_ROTATE:
            next_state = ST_ENC_RK_SHIFT_NONCE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Shift in nonce_in to head of Sponge
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_SHIFT_NONCE:
            next_state = ST_ENC_FIRST_PE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pE before processing of first plaintext/ciphertext
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_FIRST_PE:
            next_state = ST_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialize MAC (load sponge with N || IV_{A})
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_INIT:
            next_state = ST_MAC_FIRST_PH;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pH
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_FIRST_PH:
            next_state = ST_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Save "String" (Y) from previous ISAP_MAC pipeline for follow-up ISAP_RK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_SAVE_STRING:
            next_state = ST_MAC_CLEAN_SPONGE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clean sponge A from its previous state.
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_CLEAN_SPONGE:
            next_state = ST_MAC_RK_INIT;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialize pipeline from by K || IV_{KA}
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_INIT:
            next_state = ST_MAC_RK_PK_FIRST;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // First pK from ISAP_RK during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_PK_FIRST:
            next_state = ST_MAC_RK_ABS_NONCE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Absorb single bit of nonce nonce in ISAP_RK during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_ABS_NONCE:
        begin
            if (sel_cnt_zero)
                next_state = ST_MAC_RK_PK_LAST;
            else
                next_state = ST_MAC_RK_PB;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // pB in ISAP_RK during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_PB:
            next_state = ST_MAC_RK_ABS_NONCE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Last pK in ISAP_RK during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_PK_LAST:
            next_state = ST_MAC_RK_ROTATE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Rotate sponge to get KA* to its head
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_ROTATE:
            next_state = ST_MAC_RK_SHIFT_CACHE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Shift in cache from previous part of ISAP_MAC calculation
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_SHIFT_CACHE:
            next_state = ST_ENC_LAST_PH;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Last pH during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_LAST_PH:
            next_state = ST_IDLE;

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Invalid state
        ///////////////////////////////////////////////////////////////////////////////////////////
        default:
            next_state = ST_IDLE;

        endcase
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM output decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin : curr_state_decoder
        round_cnt_d = round_cnt_q - 1;
        round_cnt_ce = 1'b0;

        sel_cnt_d = sel_cnt_q - 1;
        sel_cnt_ce = 1'b0;

        curr_state_ce = 1'b0;
        busy_clr = 1'b0;
        bit_flip_err_set = 1'b0;

        iv_sel = '0;
        string_sel = '0;
        data_in_sel = '0;

        sel_perm = '0;
        fsm_sel_c_data_in_a = '0;
        fsm_sel_c_data_in_c = '0;
        absorb_string_bit_a = '0;
        fsm_sel_xor_mask = '0;

        ungate_tag_d = ungate_tag;

        keccak_states_ce = '0;
        state_cache_ce = '0;

        case (curr_state)

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Wait until one of the input signals to be active to kick-off an action
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_IDLE:
        begin
            if (init_enc_q | compute_share_c_q | init_mac_q | finish_mac_q) begin
                curr_state_ce = 1'b1;
                sel_cnt_ce = 1'b1;
                sel_cnt_d = P_NUM_TO_LOAD_SPONGE;
                ungate_tag_d = 1'b0;

            end else if (compute_enc_permutation_q | compute_mac_permutation_q) begin
                curr_state_ce = 1'b1;
                round_cnt_ce = 1'b1;

                if (compute_enc_permutation_q) begin
                    round_cnt_d = P_NUM_PE_ROUNDS;
                end else begin
                    round_cnt_d = P_NUM_PH_ROUNDS;
                end

            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute C share
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_COMP_SHARE_C:
        begin
            keccak_states_ce = 1'b1;

            // Load computed Share C to Sponge C
            fsm_sel_c_data_in_c = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                busy_clr = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute permutation
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_COMP_PERM:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                busy_clr = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Preload sponge with K || IV_{KE}
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_INIT:
        begin
            keccak_states_ce = 1'b1;

            // Choose IV_{KE}
            data_in_sel = 3'b001;

            // Load into the sponge A
            fsm_sel_c_data_in_a = 1'b1;
            fsm_sel_xor_mask = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                round_cnt_ce = 1'b1;
                round_cnt_d  = P_NUM_PK_ROUNDS;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_PK_FIRST:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_ce = 1'b1;
                sel_cnt_d = P_NUM_NONCE_BITS;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Absorb single bit of Nonce to ISAP_RK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_ABS_NONCE:
        begin
            curr_state_ce = 1'b1;
            absorb_string_bit_a = 1'b1;

            if (sel_cnt_zero) begin
                round_cnt_d = P_NUM_PK_ROUNDS;
            end else begin
                round_cnt_d = P_NUM_PB_ROUNDS;
            end

            round_cnt_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pB during ISAP_RK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_PB:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pK during ISAP_RK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_PK_LAST:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_ce = 1'b1;
                sel_cnt_d = P_NUM_TO_ROTATE_SESSION_KEY;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Rotate sponge to get the Nonce to its bottom and Session key K* to top
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_ROTATE:
        begin
            keccak_states_ce = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_d = P_NUM_TO_LOAD_NONCE;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Shift in nonce_in to head of sponge
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_RK_SHIFT_NONCE:
        begin
            keccak_states_ce = 1'b1;

            // Choose nonce_in
            data_in_sel = 3'b010;

            // Load into the sponge A
            fsm_sel_c_data_in_a = 1'b1;
            fsm_sel_xor_mask = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                round_cnt_ce = 1'b1;
                round_cnt_d = P_NUM_PE_ROUNDS;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pE before processing of first plaintext/ciphertext
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_FIRST_PE:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                busy_clr = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialize MAC (load sponge with N || IV_{A})
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_INIT:
        begin
            keccak_states_ce = 1'b1;

            // Choose N || IV_{KA}
            data_in_sel = 3'b011;

            // Load into the sponge A
            fsm_sel_c_data_in_a = 1'b1;
            fsm_sel_xor_mask = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                round_cnt_ce = 1'b1;
                round_cnt_d = P_NUM_PH_ROUNDS;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Compute pH
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_FIRST_PH:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                busy_clr = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Save state of ISAP_MAC pipeline for follow-up ISAP_RK
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_SAVE_STRING:
        begin
            keccak_states_ce = 1'b1;
            state_cache_ce = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_d = P_NUM_TO_LOAD_SPONGE;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clean sponge A from its previous state.
        //
        // Do it by recomputing C share. The previous state of A,B is treated as rubbish data
        // and C sponge is recomptued. This-way the state of A ^ B ^ C = 0 as if sponge was
        // un-initialized.
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_CLEAN_SPONGE:
        begin
            keccak_states_ce = 1'b1;

            fsm_sel_c_data_in_c = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_d = P_NUM_TO_LOAD_SPONGE;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Initialize pipeline by K || IV_{KA}
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_INIT:
        begin
            keccak_states_ce = 1'b1;

            // Choose IV_{KA}
            data_in_sel = 3'b001;
            iv_sel = 1'b1;

            // Load into the sponge A
            fsm_sel_c_data_in_a = 1'b1;
            fsm_sel_xor_mask = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                round_cnt_ce = 1'b1;
                round_cnt_d  = P_NUM_PK_ROUNDS;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // First pK from ISAP_RK during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_PK_FIRST:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_ce = 1'b1;
                sel_cnt_d = P_NUM_NONCE_BITS;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Absorb single bit of nonce nonce in ISAP_RK during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_ABS_NONCE:
        begin
            curr_state_ce = 1'b1;
            absorb_string_bit_a = 1'b1;
            string_sel = 1'b1;

            if (sel_cnt_zero) begin
                round_cnt_d = P_NUM_PK_ROUNDS;
            end else begin
                round_cnt_d = P_NUM_PB_ROUNDS;
            end

            round_cnt_ce = 1'b1;
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // pB in ISAP_RK during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_PB:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;

            string_sel = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Last pK in ISAP_RK during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_PK_LAST:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_ce = 1'b1;
                sel_cnt_d = P_NUM_TO_LOAD_SESSION_KEY;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Rotate sponge A to get 128 bit KA* to its head
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_ROTATE:
        begin
            // Only rotate the sponges
            keccak_states_ce = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                sel_cnt_d = P_NUM_TO_ROTATE_SESSION_KEY;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Shift in cache from previous part of ISAP_MAC calculation
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_MAC_RK_SHIFT_CACHE:
        begin
            keccak_states_ce = 1'b1;

            data_in_sel = 3'b100;
            fsm_sel_c_data_in_a = 1'b1;
            fsm_sel_xor_mask = 1'b1;

            sel_cnt_ce = 1'b1;
            if (sel_cnt_zero) begin
                curr_state_ce = 1'b1;
                round_cnt_d = P_NUM_PH_ROUNDS;
                round_cnt_ce = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Last pH during ISAP_MAC
        ///////////////////////////////////////////////////////////////////////////////////////////
        ST_ENC_LAST_PH:
        begin
            keccak_states_ce = 1'b1;
            sel_perm = 1'b1;
            ungate_tag_d = 1'b1;

            round_cnt_ce = 1'b1;
            if (round_cnt_zero) begin
                curr_state_ce = 1'b1;
                busy_clr = 1'b1;
            end
        end

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Invalid state
        ///////////////////////////////////////////////////////////////////////////////////////////
        default:
        begin
            bit_flip_err_set = 1'b1;
            curr_state_ce = 1'b1;
            busy_clr = 1'b1;
        end

        endcase
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin : state_register
        if (rst) begin
            curr_state <= ST_IDLE;
        end else begin
            if (curr_state_ce) begin
                curr_state <= next_state;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Round counter and selector counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin : rounters
        if (rst) begin
            sel_cnt_q <= '0;
            round_cnt_q <= '0;
        end else begin

            if (sel_cnt_ce) begin
                sel_cnt_q <= sel_cnt_d;
            end

            if (round_cnt_ce) begin
                round_cnt_q <= round_cnt_d;
            end

        end
    end

    assign sel_cnt_zero = (sel_cnt_q == 7'b0000000) ? 1'b1 : 1'b0;
    assign round_cnt_zero = (round_cnt_q == '0) ? 1'b1 : 1'b0;

    assign sel_cnt = sel_cnt_q;
    assign round_nr = round_cnt_q;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Busy flag
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign busy_set = init_enc |
                      init_mac |
                      compute_share_c |
                      compute_enc_permutation |
                      compute_mac_permutation |
                      finish_mac;

    always_ff @(posedge rst or posedge clk)
    begin
        if (rst) begin
            busy <= 1'b0;
        end else begin
            if (busy_set) begin
                busy <= 1'b1;
            end else if (busy_clr) begin
                busy <= 1'b0;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Ungating of sponge parts for tag
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge rst or posedge clk)
    begin
        if (rst) begin
            ungate_tag <= 1'b0;
        end else begin
            ungate_tag <= ungate_tag_d;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registered bit_flip_error
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            bit_flip_err_q <= 1'b0;
        end else begin
            if (bit_flip_err_set) begin
                bit_flip_err_q <= 1'b1;
            end
        end
    end

    assign bit_flip_err = bit_flip_err_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Helper signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign loading_share_a      = data_in_valid_q & (data_in_type_q == C_ISAP_DIN_SHARE_A);
    assign loading_share_b      = data_in_valid_q & (data_in_type_q == C_ISAP_DIN_SHARE_B);
    assign loading_message      = data_in_valid_q & (data_in_type_q == C_ISAP_DIN_MESSAGE);
    assign loading_ass_data     = data_in_valid_q & (data_in_type_q == C_ISAP_DIN_ASS_DATA);
    assign loading_ciphertext   = data_in_valid_q & (data_in_type_q == C_ISAP_DIN_CIPHERTEXT);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Datapath control signals
    // Merge FSM outputs and control from outside of ISAP core
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign sel_r_tail_a_b_c     = loading_message;

    assign sel_r_data_in_a      = loading_ass_data |
                                  loading_ciphertext;

    assign sel_c_data_in_a      = loading_share_a |
                                  fsm_sel_c_data_in_a;

    assign sel_c_data_in_b      = loading_share_b;

    assign sel_c_data_in_c      = fsm_sel_c_data_in_c;

    assign xor_c_head_a         = finish_ass_data_q;

    assign sel_xor_mask         = loading_ass_data |
                                  loading_ciphertext |
                                  fsm_sel_xor_mask;

    assign state_a_rate_ce      = loading_share_a |
                                  loading_message |
                                  loading_ass_data |
                                  loading_ciphertext |
                                  keccak_states_ce;

    assign state_a_capacity_ce  = loading_share_a |
                                  keccak_states_ce;

    assign state_b_rate_ce      = loading_share_b |
                                  loading_message |
                                  keccak_states_ce;

    assign state_b_capacity_ce  = loading_share_b |
                                  keccak_states_ce;

    assign state_c_rate_ce      = loading_message | keccak_states_ce;

    assign state_c_capacity_ce  = keccak_states_ce;

    assign guards_pload         = (data_in_valid_q && (data_in_type_q == C_ISAP_DIN_GUARD));

    assign guards_ce            = guards_pload |
                                  keccak_states_ce;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on

endmodule
