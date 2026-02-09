/**************************************************************************************************
* ISAP-K-128 Data multiplexor
*
* Multiplexes data to be loaded to pipeline A and B.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_isap_k_128_data_mux import ts_isap_k_128_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////

        // Initialization vector type:
        //      0 - IVKE - Encryption Key (for encryption / decryption)
        //      1 - IVKA - Authentication Key (For last round of bhentication and tag
        //                                      computation)
        input  logic                        iv_sel,

        // String (Y) selector:
        //      0 - ISAP nonce (input to the algorithm)
        //      1 - Bottom K bits of previous sponge state
        input  logic                        string_sel,

        // Data input selector for sponge A
        input  logic [2:0]                  data_in_sel,

        // Selector counter
        input  logic [6:0]                  sel_cnt,

        // Save sponge A state for ISAP_RK during ISAP_MAC
        input  logic                        state_cache_ce,

        ///////////////////////////////////////////////////////////////////////////////////////
        // Datapath
        ///////////////////////////////////////////////////////////////////////////////////////

        // Inputs from out of the core
        input  logic [15:0]                 data_in,
        input  logic [127:0]                nonce_in,
        input  logic [127:0]                key_in,

        // Inputs from bottom of sponge A and B
        input  logic [15:0]                 r_tail_state_a,
        input  logic [15:0]                 r_tail_state_b,
        input  logic [15:0]                 r_tail_state_c,

        // Data input for Sponges A/B
        output logic [15:0]                 data_in_a_b,

        // Data input for Sponge C
        output logic [15:0]                 data_in_c,

        // Single bit of nonce for absorbtion - Encrypt/Decrypt pipeline
        output logic                        string_bit_a,

        // Next output data
        output  logic [15:0]                data_out_d
    );

    logic [399:0]   init_val_enc;
    logic [399:0]   init_val_mac;

    logic [127:0]   string_a_muxed;
    logic [127:0]   nonce_in_reordered;

    logic [399:0]   state_cache;
    logic [271:0]   state_head_in_cache;

    logic [127:0]   mac_string;
    logic [127:0]   mac_string_reordered;

    logic [15:0]    r_tail;

    logic [15:0]    data_in_q;


    ///////////////////////////////////////////////////////////////////////////////////////
    // Registering input data signals
    ///////////////////////////////////////////////////////////////////////////////////////

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            data_in_q <= '0;
        end else begin
            data_in_q <= data_in;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////
    // Merge tail of share A,B,C to get actual output of the state
    ///////////////////////////////////////////////////////////////////////////////////////
    assign r_tail = r_tail_state_a ^ r_tail_state_b ^ r_tail_state_c;


    ///////////////////////////////////////////////////////////////////////////////////////
    // Ciphertext produced by XORing Plaintext with state tail
    ///////////////////////////////////////////////////////////////////////////////////////
    assign data_out_d = data_in_q ^ r_tail;


    ///////////////////////////////////////////////////////////////////////////////////////
    // String (Y) for ISAP_RK during ISAP_MAC
    // Need to buffer it since we have only single sponge
    ///////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            state_cache <= '0;
        end else begin
            if (state_cache_ce) begin
                state_cache <= {r_tail, state_cache[399:16]};
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////
    // Values for ISAP_RK and final pH of ISAP_MAC
    ///////////////////////////////////////////////////////////////////////////////////////
    assign mac_string = state_cache[127:0];
    assign state_head_in_cache = state_cache[399:128];


    ///////////////////////////////////////////////////////////////////////////////////////
    // Initialization vectors
    ///////////////////////////////////////////////////////////////////////////////////////

    // ISAP_ENC: state initialization data input for IsapRk
    always_comb
    begin
        init_val_enc[127:0] = key_in;

        if (iv_sel) begin
            init_val_enc[135 : 128] = P_IV_KA;
        end else begin
            init_val_enc[135 : 128] = P_IV_KE;
        end

        for (int i=0; i < 7; i++) begin
            init_val_enc[136 + i * 8 +: 8] = P_IV_FIXED[i];
        end

        init_val_enc[399 : 191] = '0;
    end

    // ISAP_MAC: state initialization data input for IsapRk
    always_comb
    begin
        init_val_mac[127 : 0] = nonce_in;
        init_val_mac[135 : 128] = P_IV_A;

        for (int i=0; i < 7; i++) begin
            init_val_mac[136 + i * 8 +: 8] = P_IV_FIXED[i];
        end

        init_val_mac[399 : 191] = '0;
    end

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Sponge data inputs
    //////////////////////////////////////////////////////////////////////////////////////////////
    assign data_in_a_b =

        // Initialization value of Sponge for encryption
        (data_in_sel == 3'b001) ?
            init_val_enc[(P_NUM_TO_LOAD_SPONGE - sel_cnt) * 16 +: 16] :

        // Need to get out the original rubbish data from head of the state and put in the nonce.
        //   Head of the state contains: D ^ A , We need to achieve N ^ A.
        //   Since D = A ^ B ^ C, We do:
        //      (D^A) ^ N ^ D = D ^ A ^ B ^ C ^ N ^ A = N ^ A
        (data_in_sel == 3'b010) ?
            (nonce_in[(P_NUM_TO_LOAD_NONCE - sel_cnt) * 16 +: 16] ^ r_tail):

        // Initialization value for ISAP_MAC operation
        (data_in_sel == 3'b011) ?
            init_val_mac[(P_NUM_TO_LOAD_SPONGE - sel_cnt) * 16 +: 16] :

        // A cached previous value of the Sponge A before last pH of ISAP_MAC operation
        // Head of the state contains: rubbish(R) ^ A , We need to achieve state_head_in_cache ^ A.
        //  Thus we need to XOR by R (R = A ^ B ^ C) and by state_head_in_cache
        (data_in_sel == 3'b100) ?
            (state_head_in_cache[(P_NUM_TO_ROTATE_SESSION_KEY - sel_cnt) * 16 +: 16] ^ r_tail) :

        // Data from outside of the core to load Share A, Associated Data, Plaintext or Ciphertext
        data_in_q;

    // XOR between 16 LSB bits of Sponge A and B to compute Share C
    assign data_in_c = r_tail_state_a ^ r_tail_state_b;

    // Re-order nonces. Bit-by-bit absorbtion takes MSB bit within a byte first!
    always_comb
    begin
        for (int i = 0; i < 128; i++) begin
            nonce_in_reordered[i] = nonce_in[(i / 8) * 8 + (7 - (i % 8))];
            mac_string_reordered[i] = mac_string[(i / 8) * 8 + (7 - (i % 8))];
        end
    end

    // String(Y) input for IsapRk
    assign string_a_muxed = (string_sel) ? mac_string_reordered : nonce_in_reordered;
    assign string_bit_a = string_a_muxed[P_NUM_NONCE_BITS - sel_cnt];

endmodule