/**************************************************************************************************
* KMAC - Tropic Square implementation
*
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_kmac_data_mux import ts_keccak_pkg::*; #(
        // Width of input/output data [bits],
        parameter int P_DATA_WIDTH          = 32,

        // Width of the key [bits]
        parameter int P_KEY_WIDTH           = 256,

        // Rate of underlying Keccak permutation [bytes].
        parameter int P_RATE                = 136,

        // LENGTH of customization string
        parameter int P_S_SIZE              = 2,

        // Customization string (S)
        parameter logic [7:0] P_S[P_S_SIZE] = {8'h00, 8'h01},

        // Width of counter
        parameter int P_CNT_WIDTH           = 6
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Select "T" as input to Keccak
        input  logic                        sel_t,

        // Select "key" as input to Keccak
        input  logic                        sel_padded_key,

        // Index selector
        input  logic [P_CNT_WIDTH-1:0]      data_index,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath inputs/outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Key from outside
        input  logic [P_KEY_WIDTH-1:0]      key_in,

        // Data input from outside
        input  logic [P_DATA_WIDTH-1:0]     data_in,

        // Data output to Keccak
        output logic [P_DATA_WIDTH-1:0]     kck_data
    );

    // Number of bytes of S and Key to encode bit length
    localparam int P_S_LEN = ($floor((log2(P_S_SIZE * 8)) / 8)) + 1;
    localparam int P_K_LEN = ($floor((log2(P_KEY_WIDTH)) / 8)) + 1;

    genvar i;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // T as defined in NIST SP 800-185
    // Key (K) Concatenated with its encoding
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [7:0] t[P_RATE];
    logic [7:0] padded_key[P_RATE];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Forms following in P_RATE bytes:
    //    bytepad(encode_string(“KMAC”) || encode_string(P_S), P_RATE).
    //
    //  This whole block is elaboration time constant!
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign t[0] = 8'h01;                                            // left_encode(P_RATE)
    assign t[1] = P_RATE;                                           // Fits in a single byte

    assign t[2] = 8'h01;                                            // first byte of left_encode
    assign t[3] = 8'h20;                                            // bit_length("KMAC") = 32 = 0x20
    assign t[4] = 8'h4B;                                            // K
    assign t[5] = 8'h4D;                                            // M
    assign t[6] = 8'h41;                                            // A
    assign t[7] = 8'h43;                                            // C

    assign t[8] = P_S_LEN;                                          // first byte of left_encode(P_S)
    generate

    for (i = 0; i < P_S_LEN; i++) begin
        assign t[i + 9] =                                           // remaining bytes of left_encode(P_S)
            unsigned'(32'(P_S_SIZE * 8) >> ((P_S_LEN - i - 1) * 8)) & 8'hFF;
    end

    for (i = 0; i < P_S_SIZE; i++) begin                            // P_S
        assign t[i + 9 + P_S_LEN] = P_S[i];
    end

    for (i = 9 + P_S_LEN + P_S_SIZE; i < P_RATE; i++) begin         // Bytepad by zeroes
        assign t[i] = 8'h00;
    end

    endgenerate


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Forms following in P_RATE bytes:
    //      bytepad(encode_string(K), 136)
    //
    //  This whole block is elaboration time constant!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // always_comb
    // begin
    //     padded_key = '{default:8'h00};

    assign padded_key[0] = 8'h01;                                           // left_encode(P_RATE)
    assign padded_key[1] = P_RATE;                                          // Fits in a single byte

    assign padded_key[2] = P_K_LEN;                                         // first byte of left_encode(key_in)
    generate

    for (i = 0; i < P_K_LEN; i++) begin
        assign padded_key[i + 3] =                                          // remaining bytes of left_encode(key_in)
            unsigned'(32'(P_KEY_WIDTH) >> ((P_K_LEN - i - 1) * 8)) & 8'hFF;
    end

    for (i = 0; i < (P_KEY_WIDTH / 8); i++) begin
        assign padded_key[i + 3 + P_K_LEN] = (key_in >> (i * 8)) & 8'hFF;   // Key itself
    end

    for (i = 3 + P_K_LEN + (P_KEY_WIDTH / 8); i < P_RATE; i++) begin
        assign padded_key[i] = 8'h00;                                       // Padding by zeroes
    end

    endgenerate


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Multiplex inputs to Keccak:
    //      1. T - String K (KMAC) and S
    //      2. Key (with padding)
    //      3. Feed data from input
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (i = 0; i < P_DATA_WIDTH / 8; i++) begin
            assign kck_data[(i * 8) +: 8] =
                (sel_t)             ? t[data_index * unsigned'(P_DATA_WIDTH / 8) + i] :
                (sel_padded_key)    ? padded_key[data_index * unsigned'(P_DATA_WIDTH / 8) + i] :
                                      data_in[(i * 8) +: 8];
        end
    endgenerate;

endmodule