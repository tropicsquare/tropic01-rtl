/**************************************************************************************************
***************************************************************************************************
*  AES-GCM Core
*
*  Inputs:
*   - Plaintext (for encryption) or Ciphertext (for decryption)
*   - Key
*
*  Outputs:
*   - Ciphertext
*   - Authentication tag
*
***************************************************************************************************
***************************************************************************************************
***************************************************************************************************
* Control procedure
***************************************************************************************************
***************************************************************************************************
***************************************************************************************************
*
* There are two modes of AES-GCM core operation:
*   1. AES-GCM operation
*   2. Plain AES round operation
*
***************************************************************************************************
***************************************************************************************************
* AES-GCM operation
***************************************************************************************************
***************************************************************************************************
*
* AES GCM core control procedure consists of following steps:
*   1. Initialization
*   2. Load associated data
*   3. Load text
*   4. Finish tag
*
* The following inputs need to be stable during all steps of operation:
*   1. iv       - Initialization vector
*   2. key_in   - Encryption/Decryption key
*
***************************************************************************************************
* Initialization
***************************************************************************************************
* Initialization consists of following steps:
*   1. Set alg_type to 0 - For AES GCM, 1 - For plain AES round
*   2. Set init_computation=1 for single clock cycle.
*   3. AES GCM core sets busy=1 in the next cycle.
*   4. AES GCM core reads masks via 4 phase handshake protocol like so:
*       4.1 AES-GCM core sets rbus_req=1
*       4.2 Set rbus_gnt=1 together with rbus_data containing random data.
*       4.3 AES-GCM core sets rbus_req=0.
*       4.4 Set rbus_gnt=0.
*
*       AES GCM requests random data for following masks:
*           - 4 x 32 bit Input data mask for internal AES core.
*           - 4 x 32 bit of mask for GCM tag computation
*           - 1 x 32 bit for PRNG inside AES core (entropy reseed)
*
*       AES GCM core asks for fresh entropy (rbus_fres=1) during first rbus transfer and during
*       last rbus transfer from the listed transfers.
*
*   5. Wait until busy=0.
*
* Initialization clears context of AES-GCM unit. It shall be performed each time when
* encryption/decryption of a new message starts.
*
***************************************************************************************************
* Load associated data
***************************************************************************************************
* Loading associated data consists of following steps:
*   1. Set gcm_text_length to number of bytes of associated data, and text_in to next chunk of
*      associated data (up to 16 bytes).
*   2. Set gcm_load_ass_data=1 for single clock cycle.
*   3. AES-GCM core sets busy=1 in the next clock cycle.
*   4. AES-GCM core absorbs the associated data.
*   5. Wait until busy=0.
*   6. If there is more associated data to load, return to step 1 and continue with next chunk.
*      Otherwise associated data are finished.
*
*   The gcm_text_length and text_in need to be stable during whole time when busy=1.
*
***************************************************************************************************
* Load text
***************************************************************************************************
* Loading text (plaintext or ciphertext) consists of following steps:
*   1. Set gcm_text_length to number of bytes of associated data, and text_in to next chunk of
*      plaintext/ciphertext (up to 16 bytes).
*   2. Set op_type=0 when encrypting (text is plaintext), or op_type=1 when decrypting (text is
*      a ciphertext).
*   3. Set gcm_load_text=1 for single clock cycle.
*   4. AES-GCM core sets busy=1 in the next clock cycle.
*   5. Wait until busy=0.
*   6. text_out now contains gcm_text_length of ciphertext (encryption), or plaintext (decryption).
*   7. If there is more text to process, go to step 1 and proceed with next chunk. Otherwise
*      text loading is finished.
*
*   The gcm_text_length, op_type and text_in need to be stable during whole time when busy=1.
*
***************************************************************************************************
* Finish tag
***************************************************************************************************
* Finish tag consists of following steps:
*   1. Set gcm_finish_tag=1 for single clock cycle.
*   2. AES-GCM core sets busy=1 in the next cycle.
*   3. AES-GCM core finalizes the tag and sets busy=0.
*   4. AES-GCM core now contains valid AES-GCM tag on "tag".
*
***************************************************************************************************
***************************************************************************************************
* Plain AES round operation
***************************************************************************************************
***************************************************************************************************
*
* The plain AES round operation is like so:
*   1. Initialization
*   2. Encryption / Decryption
*
***************************************************************************************************
* Initialization
***************************************************************************************************
*   The initialization for plain AES operation is similar to initialization for AES-GCM operation
*   with the difference of setting alg_type to 1.
*
***************************************************************************************************
* Encrypt / Decrypt
***************************************************************************************************
*   1. Set op_type=0 when encrypting (text is plaintext), or op_type=1 when decrypting (text is
*      a ciphertext).
*   2. Set:
*       - "key_len" to the target key length (0 - 256 bits, 1 - 128 bits).
*       - "text_in" to single AES-block (16 bytes) of plaintext / ciphertext.
*       - "key_in" to AES encrypt / decrypt key.
*   3. Set "enc_dec_block=1" for single cycle.
*   4. AES-GCM core sets "busy=1" in the next cycle.
*   5. Wait until busy is low.
*   6. "text_out" now contains a single encrypted/decrypted block of AES data.
*
***************************************************************************************************
***************************************************************************************************
***************************************************************************************************
* Input data format
***************************************************************************************************
***************************************************************************************************
***************************************************************************************************
*
*  Associated data and text size must be multiple of bytes. The AES-GCM core does not allow
*  processing of unit smaller than byte.
*
*  If associated data is a cryptographic string of 16 bytes (B0-B15), then the cryptographic
*  string is mapped to text_in and text_out ports like so:
*       text_*[0][0]  - B0
*       text_*[0][1]  - B1
*       text_*[0][2]  - B2
*       text_*[0][3]  - B3
*       text_*[1][0]  - B4
*       text_*[1][1]  - B5
*       text_*[1][2]  - B6
*       text_*[1][3]  - B7
*       text_*[2][0]  - B8
*       text_*[2][1]  - B9
*       text_*[2][2]  - B10
*       text_*[2][3]  - B11
*       text_*[3][0]  - B12
*       text_*[3][1]  - B13
*       text_*[3][2]  - B14
*       text_*[3][3]  - B15
*
*  A 256-bit key for encryption/decryption that is a cryptographic string of 32 bytes (B0-B31)
*  has following format:
*       key_in[x][0]     - [    B3,     B2,     B1,     B0]
*       key_in[x][1]     - [    B7,     B6,     B5,     B4]
*       key_in[x][2]     - [   B11,    B10,     B9,     B8]
*       key_in[x][3]     - [   B15,    B14,    B13,    B12]
*       key_in[x][4]     - [   B19,    B18,    B17,    B16]
*       key_in[x][5]     - [   B23,    B22,    B21,    B20]
*       key_in[x][6]     - [   B29,    B26,    B25,    B24]
*       key_in[x][7]     - [   B31,    B30,    B29,    B28]
*
*  Where [x] is the outer-most index of an array. Each bit fo a key consists of two bits:
*   -   key[0][i] (masked key)
*   -   key[1][i] (key mask)
*
*  At any instant in time when AES-GCM core is computing, following shall be valid:
*   -  key[0] ^ key[1] == Key value as shall be used for encryption/decryption.
*
***************************************************************************************************
***************************************************************************************************
* Security considerations:
***************************************************************************************************
***************************************************************************************************
*
*  The AES-GCM core has following security protections:
*   - First order domain oriented masking of underlying AES core. For details, see
*           Rivain et al., "Provably secure higher-order masking of AES" available at:
*               https://eprint.iacr.org/2010/441.pdf
*   - The GF(2^128) multiplier is masked as described in:
*       H. Oshida, R. Ueno, N. Homma, and T. Aoki, ‘‘On masked galois-field multiplication for
*       authenticated encryption resistant to side channel analysis.
*
*     Note: The GCM masking is according to first example in H. Oshida. The article claims to break
*           it with higher-order attack. Since AES core is masked only with first order masking,
*           simpler GCM masking was chosen. The rationale is following: It does not make sense
*           to mask GCM multiplier against higher order attacks when AES core is masked only
*           against first order attacks.
*
***************************************************************************************************
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_aes_gcm_top import ts_aes_gcm_pkg::*; import aes_pkg::*; #(
        // Number of bits of GCM counter
        parameter int G_GCM_CNT_WIDTH       = 32
    )(

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control/Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Initialize computation (clear AES-GCM context, load AES data masks)
        input  logic                        init_computation,

        // Type of the operation (0 - Encryption, 1 - Decryption)
        input  logic                        op_type,

        // Algorithm type (0 - AES-GCM, 1 - Plain AES)
        input  logic                        alg_type,

        // Key length
        input  logic                        key_len,

        // Load associated data
        input  logic                        gcm_load_ass_data,

        // Process plaintext or ciphertext
        input  logic                        gcm_load_text,
        input  logic [4:0]                  gcm_text_length,

        // Finalize tag computation
        input  logic                        gcm_finish_tag,

        // Execute single block calculation (plain AES)
        input  logic                        enc_dec_block,

        // Unit is executing calculation
        output logic                        busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Initialization vector
        input  logic [95:0]                 iv,

        // Plaintext, ciphertext or associated data (unmasked)
        input  logic [3:0][3:0][7:0]        text_in,

        // AES Key (masked key + mask)
        input  logic [7:0][31:0]            key_in[2],

        // Ciphertext or plaintext
        output logic [3:0][3:0][7:0]        text_out,

        // Random data for masks
        output logic                        rbus_req,
        input  logic                        rbus_gnt,
        output logic                        rbus_fresh,
        input  logic [31:0]                 rbus_data,

        // Authentication tag
        output logic [127:0]                tag,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Other signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                 rubbish,
        input  logic                        scan_mode,
        input  logic                        aes_force_masks,
        output logic                        aes_alert_o,
        output logic                        bit_flip_err
    );

    logic                           rst_n;
    logic                           clk_aes_core;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AES Core <-> RBUS Handler
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic                           aes_entropy_req;
    logic                           aes_entropy_ack;
    logic [31:0]                    aes_entropy;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AES Core <-> GCM pipeline
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic [3:0][3:0][7:0]           aes_state_out[2];
    logic [3:0][3:0][7:0]           aes_state_in[2];

    // AES output mask
    logic [3:0][3:0][7:0]           aes_data_in_mask_o;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AES Core <-> Controller
    ///////////////////////////////////////////////////////////////////////////////////////////
    sp2v_e                          aes_in_valid_i;
    sp2v_e                          aes_in_ready_o;

    sp2v_e                          aes_out_valid_o;
    sp2v_e                          aes_out_ready_i;

    sp2v_e                          aes_crypt_i;
    sp2v_e                          aes_crypt_o;

    logic                           aes_prng_reseed_i;
    logic                           aes_prng_reseed_o;

    logic                           aes_key_clear_i;
    logic                           aes_key_clear_o;

    logic                           aes_data_out_clear_i;
    logic                           aes_data_out_clear_o;

    sp2v_e                          aes_dec_key_gen_i;
    sp2v_e                          aes_dec_key_gen_o;

    key_len_e                       aes_key_len;
    ciph_op_e                       aes_op_i;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Controller <-> GCM pipeline
    ///////////////////////////////////////////////////////////////////////////////////////////

    logic                           tag_pipeline_rst;
    logic                           aes_state_ungate;
    logic                           compute_mult;
    logic                           load_tag_mask_word;
    logic                           load_hash_key;

    logic [5:0]                     sel_x_xor_src;
    logic                           sel_x_d_xored;
    logic                           sel_u_d;
    logic                           sel_aes_in_reg_iv;
    logic                           sel_aes_gcm_next;
    logic                           sel_output_aes_mask;
    logic                           sel_aes_text_in;
    logic                           sel_raw_text_out;

    logic                           aes_state_in_lsb_32_ce;
    logic                           aes_state_in_msb_96_ce;
    logic                           aes_state_in_mask_ce;
    logic                           len_c_ce;
    logic                           len_a_ce;
    logic                           u_ce;
    logic                           x_ce;
    logic                           text_out_ce;
    logic                           aes_core_ce;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Controller <-> RBUS Handler
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic                           rbh_start;
    logic                           rbh_fresh;
    logic                           rbh_sample;
    logic                           rbh_done;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Others
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic [63:0]                    prd_clearing[2];
    logic                           busy_pipeline;
    logic                           busy_ctrl;
    logic                           bit_flip_err_rbh;
    logic                           bit_flip_err_pipeline;

    assign rst_n = !rst;


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Controller
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    ts_aes_gcm_controller ts_aes_gcm_controller_inst (

        // Clock and synchronized reset
        .clk                    (clk),
        .rst                    (rst),

        // Control signals from outside
        .init_computation       (init_computation),
        .op_type                (op_type),
        .alg_type               (alg_type),
        .gcm_load_ass_data      (gcm_load_ass_data),
        .gcm_load_text          (gcm_load_text),
        .gcm_finish_tag         (gcm_finish_tag),
        .enc_dec_block          (enc_dec_block),
        .busy                   (busy_ctrl),

        // Control signals for AES core
        .aes_in_valid_i         (aes_in_valid_i),
        .aes_in_ready_o         (aes_in_ready_o),

        .aes_out_valid_o        (aes_out_valid_o),
        .aes_out_ready_i        (aes_out_ready_i),

        .aes_crypt_i            (aes_crypt_i),
        .aes_crypt_o            (aes_crypt_o),

        .aes_prng_reseed_i      (aes_prng_reseed_i),
        .aes_prng_reseed_o      (aes_prng_reseed_o),

        .aes_key_clear_i        (aes_key_clear_i),
        .aes_key_clear_o        (aes_key_clear_o),

        .aes_data_out_clear_i   (aes_data_out_clear_i),
        .aes_data_out_clear_o   (aes_data_out_clear_o),

        .aes_dec_key_gen_i      (aes_dec_key_gen_i),
        .aes_dec_key_gen_o      (aes_dec_key_gen_o),

        .aes_op_i               (aes_op_i),

        // Control/Status signals to/from RBUS Handler
        .rbh_start              (rbh_start),
        .rbh_fresh              (rbh_fresh),
        .rbh_sample             (rbh_sample),
        .rbh_done               (rbh_done),

        // Control signals for GCM pipeline
        .tag_pipeline_rst       (tag_pipeline_rst),
        .aes_state_ungate       (aes_state_ungate),
        .compute_mult           (compute_mult),
        .load_tag_mask_word     (load_tag_mask_word),
        .load_hash_key          (load_hash_key),

        .sel_x_xor_src          (sel_x_xor_src),
        .sel_x_d_xored          (sel_x_d_xored),
        .sel_u_d                (sel_u_d),
        .sel_aes_in_reg_iv      (sel_aes_in_reg_iv),
        .sel_aes_gcm_next       (sel_aes_gcm_next),
        .sel_output_aes_mask    (sel_output_aes_mask),
        .sel_aes_text_in        (sel_aes_text_in),
        .sel_raw_text_out       (sel_raw_text_out),

        .aes_state_in_lsb_32_ce (aes_state_in_lsb_32_ce),
        .aes_state_in_msb_96_ce (aes_state_in_msb_96_ce),
        .aes_state_in_mask_ce   (aes_state_in_mask_ce),
        .len_c_ce               (len_c_ce),
        .len_a_ce               (len_a_ce),
        .u_ce                   (u_ce),
        .x_ce                   (x_ce),
        .text_out_ce            (text_out_ce),
        .aes_core_ce            (aes_core_ce),

        // Status signals from pipeline
        .busy_pipeline          (busy_pipeline)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // RBUS Handler
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    ts_aes_gcm_rbus_handler ts_aes_gcm_rbus_handler_inst (

        // Clock and synchronized reset
        .clk                    (clk),
        .rst                    (rst),

        // AES Core interface
        .aes_entropy_req        (aes_entropy_req),
        .aes_entropy_ack        (aes_entropy_ack),
        .aes_entropy            (aes_entropy),

        // Control / status interface
        .rbh_start              (rbh_start),
        .rbh_fresh              (rbh_fresh),
        .rbh_sample             (rbh_sample),
        .rbh_done               (rbh_done),

        // RBUS interface
        .rbus_req               (rbus_req),
        .rbus_gnt               (rbus_gnt),
        .rbus_fresh             (rbus_fresh),
        .rbus_data              (rbus_data),

        // Error statuses
        .bit_flip_err           (bit_flip_err_rbh)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // OT - AES cipher core
    // Computes AES
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    aes_cipher_core #(
        .AES192Enable           (0),
        .SecMasking             (1),
        .SecSBoxImpl            (SBoxImplDom),
        .SecAllowForcingMasks   (1),
        .SecSkipPRNGReseeding   (0),
        .EntropyWidth           (32)
    ) aes_cipher_core_inst (
        .clk_i                  (clk_aes_core),
        .rst_ni                 (rst_n),

        // Input handshake signals
        .in_valid_i             (aes_in_valid_i),
        .in_ready_o             (aes_in_ready_o),

        // Output handshake signals
        .out_valid_o            (aes_out_valid_o),
        .out_ready_i            (aes_out_ready_i),

        // Control and sync signals
        .cfg_valid_i            (1'b0), // Used for gating assertions only.
        .op_i                   (aes_op_i),
        .key_len_i              (aes_key_len),
        .crypt_i                (aes_crypt_i),
        .crypt_o                (aes_crypt_o),
        .dec_key_gen_i          (aes_dec_key_gen_i),
        .dec_key_gen_o          (aes_dec_key_gen_o),
        .prng_reseed_i          (aes_prng_reseed_i),
        .prng_reseed_o          (aes_prng_reseed_o),
        .key_clear_i            (aes_key_clear_i),
        .key_clear_o            (aes_key_clear_o),
        .data_out_clear_i       (aes_data_out_clear_i), // Re-use the cipher core muxes.
        .data_out_clear_o       (aes_data_out_clear_o),
        .alert_fatal_i          (1'b0),
        .alert_o                (aes_alert_o),

        // Pseudo-random data for register clearing
        .prd_clearing_i         (prd_clearing),

        // Masking PRNG
        .force_masks_i          (aes_force_masks), // Useful for SCA only.
        .data_in_mask_o         (aes_data_in_mask_o),
        .entropy_req_o          (aes_entropy_req),
        .entropy_ack_i          (aes_entropy_ack),
        .entropy_i              (aes_entropy),

        // I/O data & initial key
        .state_init_i           (aes_state_in),
        .key_init_i             (key_in),
        .state_o                (aes_state_out)
    );

    // Encode key length
    always_comb
    begin
        if (key_len) begin
            aes_key_len = AES_128;
        end else begin
            aes_key_len = AES_256;
        end
    end

    // Pseudo-random data for clearing OT AES core states can be given by rubbish
    assign prd_clearing[0] = {rubbish, ~rubbish};
    assign prd_clearing[1] = {~rubbish, rubbish};

    // Clock gater for AES-Core
    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_aes_core_inst (
        .clk_in     (clk),
        .clk_en     (aes_core_ce),
        .tst_en     (scan_mode),

        .clk_out    (clk_aes_core)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // GCM pipeline
    // Computs GCM tag, XOR of CT/PT, Input counter for AES
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_aes_gcm_pipeline #(
        .G_GCM_CNT_WIDTH                (32),
        .G_CTEXT_CNT_WIDTH              (96),
        .G_ADATA_CNT_WIDTH              (16)
    ) ts_aes_gcm_pipeline_inst (

        // Clock and synchronized reset
        .clk                            (clk),
        .rst                            (rst),

        // Control signals
        .tag_pipeline_rst               (tag_pipeline_rst),
        .aes_state_ungate               (aes_state_ungate),
        .compute_mult                   (compute_mult),
        .load_tag_mask_word             (load_tag_mask_word),
        .load_hash_key                  (load_hash_key),
        .sel_x_xor_src                  (sel_x_xor_src),
        .sel_x_d_xored                  (sel_x_d_xored),
        .sel_u_d                        (sel_u_d),
        .sel_aes_in_reg_iv              (sel_aes_in_reg_iv),
        .sel_aes_gcm_next               (sel_aes_gcm_next),
        .sel_output_aes_mask            (sel_output_aes_mask),
        .sel_aes_text_in                (sel_aes_text_in),
        .sel_raw_text_out               (sel_raw_text_out),

        // Clock enables
        .aes_state_in_lsb_32_ce         (aes_state_in_lsb_32_ce),
        .aes_state_in_msb_96_ce         (aes_state_in_msb_96_ce),
        .aes_state_in_mask_ce           (aes_state_in_mask_ce),
        .len_c_ce                       (len_c_ce),
        .len_a_ce                       (len_a_ce),
        .u_ce                           (u_ce),
        .x_ce                           (x_ce),
        .text_out_ce                    (text_out_ce),

        // Datapath connection from/to outside of AES-GCM core
        .text_in                        (text_in),
        .text_out                       (text_out),
        .gcm_text_length                (gcm_text_length),
        .iv                             (iv),
        // Directly sample data from RBUS. Controller makes sure "random_data" is used when
        //
        .random_data                    (rbus_data),
        .tag                            (tag),

        // Datapath connections from/to AES Core
        .aes_state_out                  (aes_state_out),
        .aes_state_in                   (aes_state_in),
        .aes_data_in_mask_o             (aes_data_in_mask_o),

        // Other signals
        .busy                           (busy_pipeline),
        .rubbish                        (rubbish),
        .scan_mode                      (scan_mode),
        .bit_flip_err                   (bit_flip_err_pipeline)
    );


    assign busy = busy_ctrl | busy_pipeline;
    assign bit_flip_err = bit_flip_err_pipeline | bit_flip_err_rbh;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on

endmodule