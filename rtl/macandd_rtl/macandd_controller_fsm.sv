/**************************************************************************************************
* MAC and destroy - Controller FSM
*
*   Description:
*       Implements MAC and Destroy sequence (Steps 1-6), controls Handshake handler, and registers
*       on Handshake interfaces.
*
*       Currently, controller is designed as one big nearly linear automata, however most of its
*       states are very common and it could be re-written as micro-coded automata, where each state
*       would be one instruction. The whole MAC-and-Detroy sequence would be then sequence
*       of instructions.
*
*       This is planned in future, and automata solution was chosen in the first run to reduce
*       implementation time (critical compared to previous attempt to implement MAC-and-Destroy).
*
*       All critical automata outputs are registered, and macandd_top outputs are registered to
*       avoid critical timing paths.
*
*       It is assumed that despite the automata is big, parallel logic (case of state decoder) will
*       allow good optimization by synthesis engine.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module macandd_controller_fsm import macandd_pkg::*; (

        // Reset and clock
        input   logic                           clk_sys_stealed,
        input   logic                           rst,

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
        // Handshake handler interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Start / Done indication (pulse signalization)
        output  logic                           hsh_start,
        input   logic                           hsh_done,

        // Signals for control of signals coupled with handshake interface
        input   logic                           hsh_req_set,
        input   logic                           hsh_req_clr,
        input   logic                           hsh_read_sample,

        // Handshake interface type
        output  t_hs_ifc_type                   hs_ifc_type,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Counter interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Control signals
        output logic                            counter_ce,
        output logic                            counter_clr,
        output logic [5:0]                      counter_threshold,

        // Status signals
        input  logic                            counter_expired,
        input  logic [5:0]                      counter_val,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control/status signals from/to register map
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Configuration registers (persistent R/W registers)
        input  logic                            mode_debug,
        input  logic                            mode_kkp,

        // Commands to controller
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

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Signals from/to top
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Compute req/gnt handshake
        input  logic                            macandd_compute_req,
        output logic                            macandd_compute_gnt,

        // CPB handshake
        output logic [7:0]                      macandd_data_address,
        output logic                            macandd_data_write,

        // Key handshake
        output logic [2:0]                      macandd_key_index,
        output logic                            macandd_key_id,

        // Random Number Generator
        output logic                            macandd_rng_first,

        // Flash interface
        output logic [3:0]                      macandd_flash_opcode,
        output logic [6:0]                      macandd_flash_address,
        input  logic                            macandd_flash_err,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            rubbish_lsb,
        output logic                            fsm_bit_flip_err
    );

    // Encoding generated with:
    // $ ./util/design/sparse-fsm-encode.py -d 4 -m 41 -n 11 \
    //      -s 2141338335 --language=sv
    //
    // Hamming distance histogram:
    //
    //  0: --
    //  1: --
    //  2: --
    //  3: --
    //  4: |||||||||||||||||||| (37.44%)
    //  5: || (5.37%)
    //  6: ||||||||||||||||||| (36.46%)
    //  7: | (3.54%)
    //  8: |||||||| (15.98%)
    //  9:  (0.61%)
    // 10:  (0.61%)
    // 11: --
    //
    // Minimum Hamming distance: 4
    // Maximum Hamming distance: 10
    // Minimum Hamming weight: 2
    // Maximum Hamming weight: 10
    //
    typedef enum logic [10:0] {
        S_MADC_IDLE                             = 11'b01100010010,

        // Step 1
        S_MADC_S1_LOAD_SLOT_REG                 = 11'b10000101100,
        S_MADC_S1_LOAD_RANDOM_1                 = 11'b10010101011,
        S_MADC_S1_LOAD_F2_SHARES                = 11'b10101001001,
        S_MADC_S1_LOAD_F2_GUARD                 = 11'b00110000000,
        S_MADC_S1_COMPUTE_F2_SHARE_C            = 11'b01111100001,
        S_MADC_S1_LOAD_F2_KEY                   = 11'b10011110111,
        S_MADC_S1_ABSORB_F2_KEY                 = 11'b10111011010,
        S_MADC_S1_COMPUTE_F2_PERMUTATION        = 11'b11001111110,
        S_MADC_S1_END                           = 11'b11000011011,

        // Step 2
        S_MADC_S2_LOAD_F2_DATA                  = 11'b00110100111,
        S_MADC_S2_ERASE_SLOT                    = 11'b01010011101,
        S_MADC_S2_VERIFY_ERASE                  = 11'b01001001111,
        S_MADC_S2_END                           = 11'b11010100110,

        // Step 3
        S_MADC_S3_LOAD_F1_SHARES                = 11'b11010010000,
        S_MADC_S3_LOAD_F1_GUARD                 = 11'b11001100011,
        S_MADC_S3_COMPUTE_F1_SHARE_C            = 11'b00100101010,
        S_MADC_S3_LOAD_F1_KEY                   = 11'b01000000001,
        S_MADC_S3_ABSORB_F1_KEY                 = 11'b11111010101,
        S_MADC_S3_COMPUTE_F1_PERMUTATION        = 11'b01001111001,
        S_MADC_S3_END                           = 11'b01000110100,

        // Step 4
        S_MADC_S4_LOAD_F1_DATA_IN               = 11'b10010000101,
        S_MADC_S4_LOAD_F1_OUTPUT_LENGTH         = 11'b00100110001,
        S_MADC_S4_LOAD_F1_PADDING               = 11'b01111111111,
        S_MADC_S4_COMPUTE_F1_PERMUTATION        = 11'b01110101100,
        S_MADC_S4_READ_F1_RESULT                = 11'b00011111100,
        S_MADC_S4_WRITE_SLOT_TO_FLASH           = 11'b10100010100,
        S_MADC_S4_GET_NEW_RANDOM_1              = 11'b00000111111,
        S_MADC_S4_WRITE_RANDOMS_TO_FLASH        = 11'b01010001010,
        S_MADC_S4_PROGRAM_SLOT                  = 11'b00001100110,
        S_MADC_S4_END                           = 11'b00010010110,

        // Step 5
        S_MADC_S5_LOAD_F2_DATA                  = 11'b00000011000,
        S_MADC_S5_LOAD_F2_OUTPUT_LENGTH         = 11'b10001110000,
        S_MADC_S5_LOAD_PADDING                  = 11'b11101100100,
        S_MADC_S5_CHECK_SLOT_NUMBER             = 11'b01011010011,
        S_MADC_S5_CHECK_PREV_RANDOM_NUMBER      = 11'b10110111101,
        S_MADC_S5_END                           = 11'b01111000110,

        // Step 6
        S_MADC_S6_COMPUTE_F2_PERMUTATION        = 11'b11100000111,
        S_MADC_S6_READ_F2_RESULT                = 11'b00101010111,
        S_MADC_S6_STORE_RESULT_BYTE             = 11'b10000000010,

        S_MADC_DONE                             = 11'b11100111000
    } t_macandd_controller_fsm;

    // Automata
    t_macandd_controller_fsm    curr_state;
    t_macandd_controller_fsm    next_state;
    logic                       state_reg_ce;

    // Type of handshake serviced by handshake unit
    t_hs_ifc_type               hs_ifc_type_d;

    // Next value of counter threshold
    logic [5:0]                 counter_threshold_d;

    // Compute grant handling
    logic                       compute_gnt_set;
    logic                       compute_gnt_clr;

    // CPB Interface output handling
    logic [7:0]                 macandd_data_address_d;
    logic                       macandd_data_write_set;
    logic                       macandd_data_write_clr;

    // Flash Interface output handling
    logic [6:0]                 macandd_flash_address_d;
    logic [2:0]                 macandd_flash_opcode_d;

    // RNG Interface output handling
    logic                       macandd_rng_first_set;
    logic                       macandd_rng_first_clr;

    // Flags
    logic                       share_flag_q;
    logic                       share_flag_set;
    logic                       share_flag_clr;

    // Share_priority 0 -> Load first Share A
    // Share_priority 1 -> Load first Share B
    logic                       share_priority_q;
    logic                       share_priority_sample;

    logic                       first_cycle_flag_q;
    logic                       first_cycle_flag_set;
    logic                       first_cycle_flag_clr;

    logic [2:0]                 macandd_key_index_d;
    logic                       macandd_key_id_d;

    logic                       move_to_next_step;

    logic                       status_step_done_set_raw;

    logic                       fail_condition;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin

        case (curr_state)

            //////////////////////////////////////////////////////////////////////////////////////
            // FSM is idle, waiting for macandd_compute_req or COMMAND[START]=1 write.
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_IDLE:
                next_state = S_MADC_S1_LOAD_SLOT_REG;

            //////////////////////////////////////////////////////////////////////////////////////
            // Execute handshake on Flash interface (read) and loads slot register.
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_SLOT_REG:
                next_state = S_MADC_S1_LOAD_RANDOM_1;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load RANDOM1 and store it to 'prev_random_number'
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_RANDOM_1:
                next_state = S_MADC_S1_LOAD_F2_SHARES;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load 50*2 random numbers to KMAC F2 as Share A/B
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_F2_SHARES:
                next_state = S_MADC_S1_LOAD_F2_GUARD;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load Mask for changing a guard into KMAC F2
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_F2_GUARD:
                next_state = S_MADC_S1_COMPUTE_F2_SHARE_C;

            //////////////////////////////////////////////////////////////////////////////////////
            // Compute Share C
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_COMPUTE_F2_SHARE_C:
                if (status_kvld_f2 == 1'b0 | mode_kkp == 1'b0) begin
                    next_state = S_MADC_S1_LOAD_F2_KEY;
                end else begin
                    next_state = S_MADC_S1_ABSORB_F2_KEY;
                end

            //////////////////////////////////////////////////////////////////////////////////////
            // Load F2 Key
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_F2_KEY:
                next_state = S_MADC_S1_ABSORB_F2_KEY;

            //////////////////////////////////////////////////////////////////////////////////////
            // Absorb F2 Key
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_ABSORB_F2_KEY:
                next_state = S_MADC_S1_COMPUTE_F2_PERMUTATION;

            //////////////////////////////////////////////////////////////////////////////////////
            // Compute single permutation of F2 KMAC
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_COMPUTE_F2_PERMUTATION:
                next_state = S_MADC_S1_END;

            //////////////////////////////////////////////////////////////////////////////////////
            // End of Step 1
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_END:
                next_state = S_MADC_S2_LOAD_F2_DATA;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load F2 Data (first 32 bytes)
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S2_LOAD_F2_DATA:
                next_state = S_MADC_S2_ERASE_SLOT;

            //////////////////////////////////////////////////////////////////////////////////////
            // Erase slot
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S2_ERASE_SLOT:
                next_state = S_MADC_S2_VERIFY_ERASE;

            //////////////////////////////////////////////////////////////////////////////////////
            // Verify slot was erased
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S2_VERIFY_ERASE:
                next_state = S_MADC_S2_END;

            //////////////////////////////////////////////////////////////////////////////////////
            // End of Step 2
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S2_END:
                next_state = S_MADC_S3_LOAD_F1_SHARES;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load Share A/B to F1
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_LOAD_F1_SHARES:
                next_state = S_MADC_S3_LOAD_F1_GUARD;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load Mask for changing a guard to F1
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_LOAD_F1_GUARD:
                next_state = S_MADC_S3_COMPUTE_F1_SHARE_C;

            //////////////////////////////////////////////////////////////////////////////////////
            // Compute Share C in F1
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_COMPUTE_F1_SHARE_C:
                if (status_kvld_f1 == 1'b0 | mode_kkp == 1'b0) begin
                    next_state = S_MADC_S3_LOAD_F1_KEY;
                end else begin
                    next_state = S_MADC_S3_ABSORB_F1_KEY;
                end

            //////////////////////////////////////////////////////////////////////////////////////
            // Load Key to F1 Key register
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_LOAD_F1_KEY:
                next_state = S_MADC_S3_ABSORB_F1_KEY;

            //////////////////////////////////////////////////////////////////////////////////////
            // Absorb key to F1
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_ABSORB_F1_KEY:
                next_state = S_MADC_S3_COMPUTE_F1_PERMUTATION;

            //////////////////////////////////////////////////////////////////////////////////////
            // Compute permutation in F1
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_COMPUTE_F1_PERMUTATION:
                next_state = S_MADC_S3_END;

            //////////////////////////////////////////////////////////////////////////////////////
            // End of Step 3
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_END:
                next_state = S_MADC_S4_LOAD_F1_DATA_IN;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load input data to to KMAC1
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_LOAD_F1_DATA_IN:
                next_state = S_MADC_S4_LOAD_F1_OUTPUT_LENGTH;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load output length to KMAC1
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_LOAD_F1_OUTPUT_LENGTH:
                next_state = S_MADC_S4_LOAD_F1_PADDING;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load Padding word to KMAC1
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_LOAD_F1_PADDING:
                next_state = S_MADC_S4_COMPUTE_F1_PERMUTATION;

            //////////////////////////////////////////////////////////////////////////////////////
            // Compute KMAC F1 result
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_COMPUTE_F1_PERMUTATION:
                next_state = S_MADC_S4_READ_F1_RESULT;

            //////////////////////////////////////////////////////////////////////////////////////
            // Compute KMAC F1 result
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_READ_F1_RESULT:
                next_state = S_MADC_S4_WRITE_SLOT_TO_FLASH;

            //////////////////////////////////////////////////////////////////////////////////////
            // Write Slot to Number to Flash Memory
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_WRITE_SLOT_TO_FLASH:
                next_state = S_MADC_S4_GET_NEW_RANDOM_1;

            //////////////////////////////////////////////////////////////////////////////////////
            // Request new random number and buffer it to Random 1 in datapath
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_GET_NEW_RANDOM_1:
                next_state = S_MADC_S4_WRITE_RANDOMS_TO_FLASH;

            //////////////////////////////////////////////////////////////////////////////////////
            // Write Random1, Random2 to Flash Memory
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_WRITE_RANDOMS_TO_FLASH:
                next_state = S_MADC_S4_PROGRAM_SLOT;

            //////////////////////////////////////////////////////////////////////////////////////
            // Program Memory Slot
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_PROGRAM_SLOT:
                next_state = S_MADC_S4_END;

            //////////////////////////////////////////////////////////////////////////////////////
            // End of Step 4
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_END:
                next_state = S_MADC_S5_LOAD_F2_DATA;

            //////////////////////////////////////////////////////////////////////////////////////
            // Read second half of F2 data from flash interface and load it to F2.
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_LOAD_F2_DATA:
                next_state = S_MADC_S5_LOAD_F2_OUTPUT_LENGTH;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load C_OUTPUT_LENGTH + Slot to KMAC FC2
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_LOAD_F2_OUTPUT_LENGTH:
                next_state = S_MADC_S5_LOAD_PADDING;

            //////////////////////////////////////////////////////////////////////////////////////
            // Load padding to F2.
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_LOAD_PADDING:
                next_state = S_MADC_S5_CHECK_SLOT_NUMBER;

            //////////////////////////////////////////////////////////////////////////////////////
            // Read Slot number from Flash slot and Check it matches slot register
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_CHECK_SLOT_NUMBER:
                next_state = S_MADC_S5_CHECK_PREV_RANDOM_NUMBER;

            //////////////////////////////////////////////////////////////////////////////////////
            // Read RANDOM1 and RANDOM2 and check RANDOM2 matches prev_random_value
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_CHECK_PREV_RANDOM_NUMBER:
                next_state = S_MADC_S5_END;

            //////////////////////////////////////////////////////////////////////////////////////
            // End of Step 5
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_END:
                next_state = S_MADC_S6_COMPUTE_F2_PERMUTATION;

            //////////////////////////////////////////////////////////////////////////////////////
            // Compute F2 permutation
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S6_COMPUTE_F2_PERMUTATION:
                next_state = S_MADC_S6_READ_F2_RESULT;

            //////////////////////////////////////////////////////////////////////////////////////
            // Compute F2 permutation
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S6_READ_F2_RESULT:
                next_state = S_MADC_S6_STORE_RESULT_BYTE;

            //////////////////////////////////////////////////////////////////////////////////////
            // Store Result byte
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S6_STORE_RESULT_BYTE:
                next_state = S_MADC_DONE;

            //////////////////////////////////////////////////////////////////////////////////////
            // End of sequence
            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_DONE:
                next_state = S_MADC_IDLE;

            //////////////////////////////////////////////////////////////////////////////////////
            // If we encode the FSM with protection, this code becomes reachable!
            //////////////////////////////////////////////////////////////////////////////////////
            default:
                next_state = S_MADC_IDLE;

        endcase;

    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Current state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        state_reg_ce            = 1'b0;

        compute_gnt_set         = 1'b0;
        compute_gnt_clr         = 1'b0;

        status_kvld_f1_set      = 1'b0;
        status_kvld_f1_clear    = 1'b0;
        status_kvld_f2_set      = 1'b0;
        status_kvld_f2_clear    = 1'b0;
        status_done_set         = 1'b0;
        status_step_done_set_raw= 1'b0;

        status_fread_err_set    = 1'b0;
        status_fwrite_err_set   = 1'b0;
        status_fprogram_err_set = 1'b0;
        status_ferase_err_set   = 1'b0;
        status_fvrfers_err_set  = 1'b0;
        status_atomicity_err_set= 1'b0;

        counter_ce              = 1'b0;
        counter_clr             = 1'b0;
        counter_threshold_d     = counter_threshold;

        share_flag_set          = 1'b0;
        share_flag_clr          = 1'b0;

        first_cycle_flag_set    = 1'b0;
        first_cycle_flag_clr    = 1'b0;

        // Hanshake unit communication
        hsh_start               = 1'b0;
        hs_ifc_type_d           = C_HSK_CPB;

        // Key register is controlled combinatorially since we set its 'ce' signals in the
        // same cycle as valid data are present on handshake interface!
        f1_key_reg_cmd.ce           = 1'b0;
        f1_key_reg_cmd.erase        = 1'b0;
        f1_key_reg_cmd.word_index   = counter_val;

        f2_key_reg_cmd.ce           = 1'b0;
        f2_key_reg_cmd.erase        = 1'b0;
        f2_key_reg_cmd.word_index   = counter_val;

        // KMAC core control
        // Can be combinatorial since all KMAC core inputs are registered right on input
        // of KMAC core!
        f1_kmac_cmd.reset                   = 1'b0;
        f1_kmac_cmd.din_valid               = 1'b0;
        f1_kmac_cmd.din_type                = C_MAD_KMAC_DATA_SRC_NONE;
        f1_kmac_cmd.compute_permutation     = 1'b0;
        f1_kmac_cmd.compute_share_c         = 1'b0;
        f1_kmac_cmd.absorb_key              = 1'b0;
        f1_kmac_cmd.get_output              = 1'b0;

        f2_kmac_cmd.reset                   = 1'b0;
        f2_kmac_cmd.din_valid               = 1'b0;
        f2_kmac_cmd.din_type                = C_MAD_KMAC_DATA_SRC_NONE;
        f2_kmac_cmd.compute_permutation     = 1'b0;
        f2_kmac_cmd.compute_share_c         = 1'b0;
        f2_kmac_cmd.absorb_key              = 1'b0;
        f2_kmac_cmd.get_output              = 1'b0;

        kmac_data_in_sel                    = C_KMAC_SRC_CPB_DATA;

        // CPB Data input selection
        cpb_data_sel                        = C_CPB_SRC_ZEROES;
        cpb_data_ce                         = 1'b0;

        // Result Register control
        result_set_fail                     = 1'b0;
        result_set_ok                       = 1'b0;

        // CPB Handshake interface addressing
        macandd_data_address_d              = macandd_data_address;
        macandd_data_write_set              = 1'b0;
        macandd_data_write_clr              = 1'b0;

        // Flash interface addressing
        macandd_flash_address_d             = macandd_flash_address;
        macandd_flash_opcode_d              = macandd_flash_opcode;
        flash_write_data_sel                = C_FWR_SRC_F1_OUTPUT;
        flash_write_data_ce                 = 1'b0;
        flash_write_data_clr                = 1'b0;

        // RNG first set
        macandd_rng_first_set               = 1'b0;
        macandd_rng_first_clr               = 1'b0;

        // KHU interface
        macandd_key_index_d                 = macandd_key_index;
        macandd_key_id_d                    = macandd_key_id;

        // Clock enables for various registers in datapath
        prev_random_number_ce               = 1'b0;
        slot_register_ce                    = 1'b0;
        flash_sector_clr                    = 1'b0;
        flash_sector_ce                     = 1'b0;
        random_1_val_ce                     = 1'b0;

        data_out_buffer_clr                 = 1'b0;

        fsm_bit_flip_err                    = 1'b0;

        share_priority_sample               = 1'b0;

        case (curr_state)

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_IDLE:
                begin
                    if (command_start | macandd_compute_req) begin
                        state_reg_ce = 1'b1;

                        // Reset result register to OK
                        result_set_ok = 1'b1;

                        // Sample random order of share loading
                        share_priority_sample = 1'b1;
                    end

                    if (macandd_compute_req) begin
                        compute_gnt_set = 1'b1;
                    end

                    // When in Idle, hold KMACs in reset since they don't contain any persistent
                    // state, thus there is not need for them to contain sensitive data after
                    // the operation! Only thing which contains data which may persist accross
                    // executions of MAC and Destroy sequence, are Key registers!
                    f1_kmac_cmd.reset = 1'b1;
                    f2_kmac_cmd.reset = 1'b1;
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_SLOT_REG:
                begin
                    hs_ifc_type_d = C_HSK_CPB;
                    hsh_start = 1'b1;
                    data_out_buffer_clr = 1'b1;

                    if (hsh_req_set) begin
                        macandd_data_address_d = C_MAD_CPB_SLOT_ADDR;
                    end

                    if (hsh_req_clr) begin
                        macandd_data_address_d = '0;
                    end

                    if (hsh_read_sample) begin
                        slot_register_ce = 1'b1;

                        // When reading Slot register, the same word contains CMD_ID, so we
                        // drop result register into failed!
                        if (!config_id_is_ok) begin
                            result_set_fail = 1'b1;
                        end
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_RANDOM_1:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_flash_address_d = C_MAD_FLASH_RANDOM_1_ADDR;
                        macandd_flash_opcode_d = C_FLASH_OPCODE_READ;
                        flash_sector_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_address_d = '0;
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                    end

                    if (hsh_read_sample) begin
                        prev_random_number_ce = 1'b1;

                        if (macandd_flash_err) begin
                            status_fread_err_set = 1'b1;
                        end
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                        counter_clr = 1'b1;
                        counter_ce = 1'b1;
                        counter_threshold_d = C_MAD_TH_SHARE_COUNT;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_F2_SHARES:
                begin
                    hs_ifc_type_d = C_HSK_RNG;
                    hsh_start = 1'b1;
                    kmac_data_in_sel = C_KMAC_SRC_RND_VAL;

                    // Sample random share first
                    if (share_flag_q ^ share_priority_q) begin
                        f2_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_SHARE_B;
                    end else begin
                        f2_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_SHARE_A;
                    end

                    if (hsh_req_set) begin
                        if (!first_cycle_flag_q) begin
                            macandd_rng_first_set = 1'b1;
                            first_cycle_flag_set = 1'b1;
                        end
                    end

                    if (hsh_req_clr) begin
                        macandd_rng_first_clr = 1'b1;
                    end

                    if (hsh_read_sample) begin
                        f2_kmac_cmd.din_valid = 1'b1;
                    end

                    // When share_flag_q is not set, reload the counter, and go again
                    // Flag is used to determine between Share A and Share B!
                    // When flag is set and counter expires, Share B is finished -> we move
                    // to next state!
                    if (hsh_done) begin
                        counter_ce = 1'b1;
                        if (counter_expired) begin
                            if (share_flag_q) begin
                                state_reg_ce = 1'b1;
                                share_flag_clr = 1'b1;
                                first_cycle_flag_clr = 1'b1;
                            end else begin
                                counter_clr = 1'b1;
                                share_flag_set = 1'b1;
                            end
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_F2_GUARD:
                begin
                    hs_ifc_type_d = C_HSK_RNG;
                    hsh_start = 1'b1;
                    kmac_data_in_sel = C_KMAC_SRC_RND_VAL;
                    f2_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_GUARDS;

                    if (hsh_read_sample) begin
                        f2_kmac_cmd.din_valid = 1'b1;
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                        counter_ce = 1'b1;
                        counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                        counter_clr = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_COMPUTE_F2_SHARE_C:
                begin
                    if (!first_cycle_flag_q) begin
                        first_cycle_flag_set = 1'b1;
                        f2_kmac_cmd.compute_share_c = 1'b1;
                    end

                    if (counter_expired) begin
                        if (f2_kmac_busy == 1'b0) begin
                            first_cycle_flag_clr = 1'b1;
                            state_reg_ce = 1'b1;
                            counter_ce = 1'b1;
                            counter_clr = 1'b1;
                            if (status_kvld_f2 & mode_kkp) begin
                                counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                            end else begin
                                counter_threshold_d = C_MAD_TH_KEY_COUNT;
                            end
                        end
                    end else begin
                        counter_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_LOAD_F2_KEY:
                begin
                    hs_ifc_type_d = C_HSK_KEY;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_key_index_d = counter_val;
                        macandd_key_id_d = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_key_id_d = 1'b0;
                        macandd_key_index_d = 3'b000;
                    end

                    if (hsh_read_sample) begin
                        f2_key_reg_cmd.ce = 1'b1;
                    end

                    if (hsh_done) begin
                        counter_ce = 1'b1;
                        if (counter_expired) begin
                            state_reg_ce = 1'b1;
                            counter_clr = 1'b1;
                            counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                            if (mode_kkp) begin
                                status_kvld_f2_set = 1'b1;
                            end
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_ABSORB_F2_KEY:
                begin
                    counter_ce = 1'b1;

                    if (!first_cycle_flag_q) begin
                        f2_kmac_cmd.absorb_key = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (counter_expired & !f2_kmac_busy) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;
                        counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                        counter_clr = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_COMPUTE_F2_PERMUTATION:
                begin
                    if (!first_cycle_flag_q) begin
                        f2_kmac_cmd.compute_permutation = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (counter_expired & !f2_kmac_busy) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;

                        if (!mode_kkp) begin
                            f2_key_reg_cmd.erase = 1'b1;
                            status_kvld_f2_clear = 1'b1;
                        end

                    end else begin
                        counter_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S1_END:
                begin
                    if (!first_cycle_flag_q) begin
                        status_step_done_set_raw = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (move_to_next_step) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;
                        counter_ce = 1'b1;
                        counter_clr = 1'b1;
                        counter_threshold_d = C_MAD_TH_F2_DATA_COUNT;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S2_LOAD_F2_DATA:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;
                    f2_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_DIN;
                    kmac_data_in_sel = C_KMAC_SRC_FLASH_DATA;

                    if (hsh_req_set) begin
                        macandd_flash_address_d = {counter_val[4:0], 2'b00};
                        macandd_flash_opcode_d = C_FLASH_OPCODE_READ;
                        flash_sector_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_address_d = '0;
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                    end

                    if (hsh_read_sample) begin
                        f2_kmac_cmd.din_valid = 1'b1;

                        if (macandd_flash_err) begin
                            status_fread_err_set = 1'b1;
                        end
                    end

                    if (hsh_done) begin
                        if (counter_expired) begin
                            state_reg_ce = 1'b1;
                        end else begin
                            counter_ce = 1'b1;
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S2_ERASE_SLOT:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_flash_opcode_d = C_FLASH_OPCODE_ERASE;
                        flash_sector_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                    end

                    if (hsh_read_sample & macandd_flash_err) begin
                        status_ferase_err_set = 1'b1;
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S2_VERIFY_ERASE:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_flash_opcode_d = C_FLASH_OPCODE_VERIFY;
                        flash_sector_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                    end

                    if (hsh_read_sample) begin
                        if (macandd_flash_err) begin
                            status_fvrfers_err_set = 1'b1;
                        end
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S2_END:
                begin
                    if (!first_cycle_flag_q) begin
                        status_step_done_set_raw = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (move_to_next_step) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;
                        counter_ce = 1'b1;
                        counter_clr = 1'b1;
                        counter_threshold_d = C_MAD_TH_SHARE_COUNT;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_LOAD_F1_SHARES:
                begin
                    hs_ifc_type_d = C_HSK_RNG;
                    hsh_start = 1'b1;
                    kmac_data_in_sel = C_KMAC_SRC_RND_VAL;

                    if (share_flag_q ^ share_priority_q) begin
                        f1_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_SHARE_B;
                    end else begin
                        f1_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_SHARE_A;
                    end

                    if (hsh_read_sample) begin
                        f1_kmac_cmd.din_valid = 1'b1;
                    end

                    // When share_flag_q is not set, reload the counter, and go again
                    // Flag is used to determine between Share A and Share B!
                    // When flag is set and counter expires, Share B is finished -> we move
                    // to next state!
                    if (hsh_done) begin
                        counter_ce = 1'b1;
                        if (counter_expired) begin
                            if (share_flag_q) begin
                                state_reg_ce = 1'b1;
                                share_flag_clr = 1'b1;
                            end else begin
                                counter_clr = 1'b1;
                                share_flag_set = 1'b1;
                            end
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_LOAD_F1_GUARD:
                begin
                    hs_ifc_type_d = C_HSK_RNG;
                    hsh_start = 1'b1;
                    kmac_data_in_sel = C_KMAC_SRC_RND_VAL;
                    f1_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_GUARDS;

                    if (hsh_read_sample) begin
                        f1_kmac_cmd.din_valid = 1'b1;
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                        counter_ce = 1'b1;
                        counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                        counter_clr = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_COMPUTE_F1_SHARE_C:
                begin
                    if (!first_cycle_flag_q) begin
                        first_cycle_flag_set = 1'b1;
                        f1_kmac_cmd.compute_share_c = 1'b1;
                    end

                    if (counter_expired) begin
                        if (f1_kmac_busy == 1'b0) begin
                            first_cycle_flag_clr = 1'b1;
                            state_reg_ce = 1'b1;
                            counter_ce = 1'b1;
                            counter_clr = 1'b1;
                            if (status_kvld_f1 & mode_kkp) begin
                                counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                            end else begin
                                counter_threshold_d = C_MAD_TH_KEY_COUNT;
                            end
                        end
                    end else begin
                        counter_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_LOAD_F1_KEY:
                begin
                    hs_ifc_type_d = C_HSK_KEY;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_key_index_d = counter_val;
                    end

                    if (hsh_req_clr) begin
                        macandd_key_index_d = 3'b000;
                    end

                    if (hsh_read_sample) begin
                        f1_key_reg_cmd.ce = 1'b1;
                    end

                    if (hsh_done) begin
                        counter_ce = 1'b1;
                        if (counter_expired) begin
                            state_reg_ce = 1'b1;
                            counter_clr = 1'b1;
                            counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                            if (mode_kkp) begin
                                status_kvld_f1_set = 1'b1;
                            end
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_ABSORB_F1_KEY:
                begin
                    counter_ce = 1'b1;

                    if (!first_cycle_flag_q) begin
                        f1_kmac_cmd.absorb_key = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (counter_expired & !f1_kmac_busy) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;
                        counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                        counter_clr = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_COMPUTE_F1_PERMUTATION:
                begin
                    if (!first_cycle_flag_q) begin
                        f1_kmac_cmd.compute_permutation = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (counter_expired & !f1_kmac_busy) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;

                        if (!mode_kkp) begin
                            f1_key_reg_cmd.erase = 1'b1;
                            status_kvld_f1_clear = 1'b1;
                        end

                    end else begin
                        counter_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S3_END:
                begin
                    if (!first_cycle_flag_q) begin
                        status_step_done_set_raw = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (move_to_next_step) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;
                        counter_ce = 1'b1;
                        counter_clr = 1'b1;
                        counter_threshold_d = C_MAD_TH_F1_DATA_COUNT;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_LOAD_F1_DATA_IN:
                begin
                    hs_ifc_type_d = C_HSK_CPB;
                    f1_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_DIN;
                    kmac_data_in_sel = C_KMAC_SRC_CPB_DATA;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_data_address_d = {counter_val[5:0] + 1, 2'b0};
                    end

                    if (hsh_req_clr) begin
                        macandd_data_address_d = '0;
                    end

                    if (hsh_read_sample) begin
                        f1_kmac_cmd.din_valid = 1'b1;
                    end

                    if (hsh_done) begin
                        counter_ce = 1'b1;
                        if (counter_expired) begin
                            state_reg_ce = 1'b1;
                            counter_clr = 1'b1;
                            counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_LOAD_F1_OUTPUT_LENGTH:
                begin
                    f1_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_DIN;
                    f1_kmac_cmd.din_valid = 1'b1;
                    kmac_data_in_sel = C_KMAC_SRC_SLOT_AND_LENGTH;
                    state_reg_ce = 1'b1;
                    counter_clr = 1'b1;
                    counter_ce = 1'b1;
                    counter_threshold_d = C_MAD_TH_F1_PADDING_COUNT;
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_LOAD_F1_PADDING:
                begin
                    counter_ce = 1'b1;
                    f1_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_DIN;
                    f1_kmac_cmd.din_valid = 1'b1;

                    // First padding word (first cycle)
                    if (!first_cycle_flag_q) begin
                        first_cycle_flag_set = 1'b1;
                        kmac_data_in_sel = C_KMAC_SRC_PAD_BEG;
                    // Last padding word
                    end else if (counter_expired) begin
                        kmac_data_in_sel = C_KMAC_SRC_PAD_END;
                        first_cycle_flag_clr = 1'b1;
                        state_reg_ce = 1'b1;
                        counter_ce = 1'b1;
                        counter_clr = 1'b1;
                        counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                    // Zero padding between
                    end else begin
                        kmac_data_in_sel = C_KMAC_SRC_PAD_MID;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_COMPUTE_F1_PERMUTATION:
                begin
                    if (!first_cycle_flag_q) begin
                        first_cycle_flag_set = 1'b1;
                        f1_kmac_cmd.compute_permutation = 1'b1;
                    end

                    if (counter_expired) begin
                        if (!f1_kmac_busy) begin
                            state_reg_ce = 1'b1;
                            counter_ce = 1'b1;
                            counter_clr = 1'b1;
                            counter_threshold_d = C_MAD_TH_KMAC_OUTPUT_COUNT;
                            first_cycle_flag_clr = 1'b1;
                            // We must read first data from KMAC F1 in advance here!
                            f1_kmac_cmd.get_output = 1'b1;
                        end
                    end else begin
                        counter_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_READ_F1_RESULT:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;
                    flash_write_data_sel = C_FWR_SRC_F1_OUTPUT;

                    if (hsh_req_set) begin
                        macandd_flash_address_d = {counter_val[4:0], 2'b00};
                        macandd_flash_opcode_d = C_FLASH_OPCODE_WRITE;
                        flash_sector_ce = 1'b1;
                        flash_write_data_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_address_d = '0;
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                        flash_write_data_ce = 1'b1;
                        flash_write_data_clr = 1'b1;
                    end

                    if (hsh_read_sample) begin
                        f2_kmac_cmd.din_valid = 1'b1;
                        if (macandd_flash_err) begin
                            status_fwrite_err_set = 1'b1;
                        end
                    end

                    if (hsh_done) begin
                        if (counter_expired) begin
                            state_reg_ce = 1'b1;
                        end else begin
                            counter_ce = 1'b1;
                            // Read output from KMAC in advance for next handshake iteration.
                            f1_kmac_cmd.get_output = 1'b1;
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_WRITE_SLOT_TO_FLASH:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;
                    flash_write_data_sel = C_FWR_SRC_SLOT;

                    if (hsh_req_set) begin
                        macandd_flash_address_d = C_MAD_FLASH_SLOT_ADDR;
                        macandd_flash_opcode_d = C_FLASH_OPCODE_WRITE;
                        flash_sector_ce = 1'b1;
                        flash_write_data_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_address_d = '0;
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                        flash_write_data_ce = 1'b1;
                        flash_write_data_clr = 1'b1;
                    end

                    if (hsh_read_sample & macandd_flash_err) begin
                        status_fwrite_err_set = 1'b1;
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_GET_NEW_RANDOM_1:
                begin
                    hs_ifc_type_d = C_HSK_RNG;
                    hsh_start = 1'b1;

                    if (hsh_read_sample) begin
                        random_1_val_ce = 1'b1;
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                        counter_ce = 1'b1;
                        counter_threshold_d = C_MAD_TH_RANDOM_WRD_COUNT;
                        counter_clr = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_WRITE_RANDOMS_TO_FLASH:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;
                    flash_write_data_sel = C_FWR_SRC_SLOT;

                    if (hsh_req_set) begin
                        if (counter_expired) begin
                            macandd_flash_address_d = C_MAD_FLASH_RANDOM_2_ADDR;
                            flash_write_data_sel = C_FWR_SRC_PREV_RANDOM_NUMBER;
                        end else begin
                            macandd_flash_address_d = C_MAD_FLASH_RANDOM_1_ADDR;
                            flash_write_data_sel = C_FWR_SRC_RANDOM_1;
                        end
                        macandd_flash_opcode_d = C_FLASH_OPCODE_WRITE;
                        flash_sector_ce = 1'b1;
                        flash_write_data_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_address_d = '0;
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                        flash_write_data_ce = 1'b1;
                        flash_write_data_clr = 1'b1;
                    end

                    if (hsh_read_sample & macandd_flash_err) begin
                        status_fwrite_err_set = 1'b1;
                    end

                    if (hsh_done) begin
                        if (counter_expired) begin
                            state_reg_ce = 1'b1;
                        end else begin
                            counter_ce = 1'b1;
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_PROGRAM_SLOT:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_flash_opcode_d = C_FLASH_OPCODE_PROGRAM;
                        flash_sector_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_address_d = '0;
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                    end

                    if (hsh_read_sample & macandd_flash_err) begin
                        status_fprogram_err_set = 1'b1;
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S4_END:
                begin
                    if (!first_cycle_flag_q) begin
                        status_step_done_set_raw = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (move_to_next_step) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;
                        f1_kmac_cmd.reset = 1'b1;
                        counter_ce = 1'b1;
                        counter_clr = 1'b1;
                        counter_threshold_d = C_MAD_TH_F2_DATA_COUNT;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_LOAD_F2_DATA:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;
                    f2_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_DIN;
                    kmac_data_in_sel = C_KMAC_SRC_FLASH_DATA;

                    if (hsh_req_set) begin
                        macandd_flash_address_d = {counter_val[4:0], 2'b00};
                        macandd_flash_opcode_d = C_FLASH_OPCODE_READ;
                        flash_sector_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_address_d = '0;
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                    end

                    if (hsh_read_sample) begin
                        f2_kmac_cmd.din_valid = 1'b1;
                        if (macandd_flash_err) begin
                            status_fread_err_set = 1'b1;
                        end
                    end

                    if (hsh_done) begin
                        counter_ce = 1'b1;
                        if (counter_expired) begin
                            state_reg_ce = 1'b1;
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_LOAD_F2_OUTPUT_LENGTH:
                begin
                    f2_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_DIN;
                    f2_kmac_cmd.din_valid = 1'b1;
                    kmac_data_in_sel = C_KMAC_SRC_SLOT_AND_LENGTH;
                    state_reg_ce = 1'b1;
                    counter_clr = 1'b1;
                    counter_ce = 1'b1;
                    counter_threshold_d = C_MAD_TH_F2_PADDING_COUNT;
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_LOAD_PADDING:
                begin
                    counter_ce = 1'b1;
                    f2_kmac_cmd.din_type = C_MAD_KMAC_DATA_SRC_DIN;
                    f2_kmac_cmd.din_valid = 1'b1;

                    // First padding word (first cycle)
                    if (!first_cycle_flag_q) begin
                        first_cycle_flag_set = 1'b1;
                        kmac_data_in_sel = C_KMAC_SRC_PAD_BEG;
                    // Last padding word
                    end else if (counter_expired) begin
                        kmac_data_in_sel = C_KMAC_SRC_PAD_END;
                        first_cycle_flag_clr = 1'b1;
                        state_reg_ce = 1'b1;
                    // Zero padding between
                    end else begin
                        kmac_data_in_sel = C_KMAC_SRC_PAD_MID;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_CHECK_SLOT_NUMBER:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_flash_address_d = C_MAD_FLASH_SLOT_ADDR;
                        macandd_flash_opcode_d = C_FLASH_OPCODE_READ;
                        flash_sector_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_address_d = '0;
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                    end

                    if (hsh_read_sample) begin
                        if (mismatch_slot_register) begin
                            status_atomicity_err_set = 1'b1;
                        end

                        if (macandd_flash_err) begin
                            status_fread_err_set = 1'b1;
                        end
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                        counter_ce = 1'b1;
                        counter_clr = 1'b1;
                        counter_threshold_d = C_MAD_TH_RANDOM_WRD_COUNT;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_CHECK_PREV_RANDOM_NUMBER:
                begin
                    hs_ifc_type_d = C_HSK_FLASH;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        if (counter_expired) begin
                            macandd_flash_address_d = C_MAD_FLASH_RANDOM_2_ADDR;
                        end else begin
                            macandd_flash_address_d = C_MAD_FLASH_RANDOM_1_ADDR;
                        end
                        macandd_flash_opcode_d = C_FLASH_OPCODE_READ;
                        flash_sector_ce = 1'b1;
                    end

                    if (hsh_req_clr) begin
                        macandd_flash_address_d = '0;
                        macandd_flash_opcode_d = '0;
                        flash_sector_ce = 1'b1;
                        flash_sector_clr = 1'b1;
                    end

                    if (hsh_read_sample) begin
                        if (counter_expired & mismatch_prev_random_number) begin
                            status_atomicity_err_set = 1'b1;
                        end

                        if (macandd_flash_err) begin
                            status_fread_err_set = 1'b1;
                        end
                    end

                    if (hsh_done) begin
                        if (counter_expired) begin
                            state_reg_ce = 1'b1;
                        end else begin
                            counter_ce = 1'b1;
                        end
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S5_END:
                begin
                    if (!first_cycle_flag_q) begin
                        status_step_done_set_raw = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (move_to_next_step) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;
                        counter_ce = 1'b1;
                        counter_clr = 1'b1;
                        counter_threshold_d = C_MAD_TH_KMAC_DELAY;
                    end
                end

            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S6_COMPUTE_F2_PERMUTATION:
                begin
                    if (!first_cycle_flag_q) begin
                        f2_kmac_cmd.compute_permutation = 1'b1;
                        first_cycle_flag_set = 1'b1;
                    end

                    if (counter_expired & !f2_kmac_busy) begin
                        state_reg_ce = 1'b1;
                        first_cycle_flag_clr = 1'b1;
                        // We read single word of output data from F2 KMAC in advance!
                        f2_kmac_cmd.get_output = 1'b1;
                        counter_clr = 1'b1;
                        counter_ce = 1'b1;
                        counter_threshold_d = C_MAD_TH_F2_DATA_OUT_COUNT;
                    end else begin
                        counter_ce = 1'b1;
                    end
                end

            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S6_READ_F2_RESULT:
                begin
                    hs_ifc_type_d = C_HSK_CPB;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_data_address_d = {counter_val[5:0] + 1, 2'b0};
                        macandd_data_write_set = 1'b1;
                        cpb_data_ce = 1'b1;
                        cpb_data_sel = C_CPB_SRC_F2_OUTPUT;
                    end

                    if (hsh_req_clr) begin
                        macandd_data_address_d = '0;
                        macandd_data_write_clr = 1'b1;
                        cpb_data_ce = 1'b1;
                    end

                    if (hsh_done) begin
                        counter_ce = 1'b1;
                        f2_kmac_cmd.get_output = 1'b1;
                        if (counter_expired) begin
                            state_reg_ce = 1'b1;

                            // Put FAIL into the result byte if something went wrong
                            if (fail_condition) begin
                                result_set_fail = 1'b1;
                            end
                        end
                    end
                end

            //////////////////////////////////////////////////////////////////////////////////////
            S_MADC_S6_STORE_RESULT_BYTE:
                begin
                    hs_ifc_type_d = C_HSK_CPB;
                    hsh_start = 1'b1;

                    if (hsh_req_set) begin
                        macandd_data_address_d = C_MAD_CPB_RESULT_ADDR;
                        macandd_data_write_set = 1'b1;
                        cpb_data_ce = 1'b1;
                        cpb_data_sel = C_CPB_SRC_RES_BYTE;
                    end

                    if (hsh_req_clr) begin
                        macandd_data_address_d = '0;
                        macandd_data_write_clr = 1'b1;
                        cpb_data_ce = 1'b1;
                    end

                    if (hsh_done) begin
                        state_reg_ce = 1'b1;
                        status_step_done_set_raw = 1'b1;
                    end
                end

            ///////////////////////////////////////////////////////////////////////////////////////
            S_MADC_DONE:
                begin
                    if (!macandd_compute_req) begin
                        compute_gnt_clr = 1'b1;
                        if (!macandd_compute_gnt) begin
                            state_reg_ce = 1'b1;
                            status_done_set = 1'b1;
                        end
                    end
                end

            default:
            begin
                fsm_bit_flip_err = 1'b1;
                state_reg_ce = 1'b1;
            end

        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            curr_state <= S_MADC_IDLE;
        end else begin
            if (state_reg_ce) begin
                curr_state <= next_state;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Fail condition
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign fail_condition = status_ferase_err       |
                            status_fread_err        |
                            status_fprogram_err     |
                            status_fwrite_err       |
                            status_fvrfers_err      |
                            status_atomicity_err    |
                            status_bit_flip_err;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flag registers
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            share_flag_q <= 1'b0;
            first_cycle_flag_q <= 1'b0;
            share_priority_q <= 1'b0;
        end else begin

            if (share_flag_set) begin
                share_flag_q <= 1'b1;
            end else if (share_flag_clr) begin
                share_flag_q <= 1'b0;
            end

            if (share_priority_sample) begin
                share_priority_q <= rubbish_lsb;
            end

            // Clear must have priority, since we might attempt to set and clear simultaneously.
            // In such case, we want to clear, not set!
            if (first_cycle_flag_clr) begin
                first_cycle_flag_q <= 1'b0;
            end else if (first_cycle_flag_set) begin
                first_cycle_flag_q <= 1'b1;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Common Combo logic decoded
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign move_to_next_step = (!mode_debug) | (mode_debug & command_next_step);


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Set Step done only in debug mode
    assign status_step_done_set = status_step_done_set_raw & mode_debug;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Counter threshold must be registered to avoid combo loops from FSM -> Counter -> FSM!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
       if (rst) begin
           counter_threshold <= 8'hFF;
       end else begin
           if (counter_threshold_d != counter_threshold) begin
               counter_threshold <= counter_threshold_d;
           end
       end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Handshake type for handshake handler.
    // Can be registered since handshake handler uses it only in its second state (S_HSKH_REQ_SET).
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
       if (rst) begin
           hs_ifc_type <= C_HSK_CPB;
       end else begin
           hs_ifc_type <= hs_ifc_type_d;
       end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Compute grant
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            macandd_compute_gnt <= 1'b0;
        end else begin
            if (compute_gnt_set) begin
                macandd_compute_gnt <= 1'b1;
            end else if (compute_gnt_clr) begin
                macandd_compute_gnt <= 1'b0;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // CPB Handshake interface outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            macandd_data_address <= '0;
            macandd_data_write <= 1'b0;
        end else begin
            if (macandd_data_write_set) begin
                macandd_data_write <= 1'b1;
            end else if (macandd_data_write_clr) begin
                macandd_data_write <= 1'b0;
            end

            macandd_data_address <= macandd_data_address_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flash Handshake interface outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            macandd_flash_address <= '0;
            macandd_flash_opcode <= '0;
        end else begin
            macandd_flash_address <= macandd_flash_address_d;
            macandd_flash_opcode <= macandd_flash_opcode_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Random Number Generator interface outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            macandd_rng_first <= 1'b0;
        end else begin
            if (macandd_rng_first_set) begin
                macandd_rng_first <= 1'b1;
            end else if (macandd_rng_first_clr) begin
                macandd_rng_first <= 1'b0;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Key Handling Unit interface outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            macandd_key_index <= 3'b000;
            macandd_key_id <= 1'b0;
        end else begin
            macandd_key_index <= macandd_key_index_d;
            macandd_key_id <= macandd_key_id_d;
        end
    end

endmodule