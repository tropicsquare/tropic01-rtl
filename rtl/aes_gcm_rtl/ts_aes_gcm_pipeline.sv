/**************************************************************************************************
***************************************************************************************************
*
*  AES-GCM computation pipeline
*
***************************************************************************************************
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_aes_gcm_pipeline import ts_aes_gcm_pkg::*; import aes_pkg::*; #(
        // Number of bits of GCM counter
        parameter int G_GCM_CNT_WIDTH       = 32,

        // Number of bits for counter of ciphetext length and associated data length
        parameter int G_CTEXT_CNT_WIDTH     = 16,
        parameter int G_ADATA_CNT_WIDTH     = 16
    )(

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Reset the pipeline
        input  logic                        tag_pipeline_rst,

        // Un-gate output of AES-GCM
        input  logic                        aes_state_ungate,

        // Compute multiplication
        input  logic                        compute_mult,

        // Preload 32-bits of tag mask M
        input  logic                        load_tag_mask_word,

        // Preload Hash Key H
        input  logic                        load_hash_key,

        // Pipeline selectors
        input  logic [5:0]                  sel_x_xor_src,
        input  logic                        sel_x_d_xored,
        input  logic                        sel_u_d,
        input  logic                        sel_aes_in_reg_iv,
        input  logic                        sel_aes_gcm_next,
        input  logic                        sel_output_aes_mask,
        input  logic                        sel_aes_text_in,
        input  logic                        sel_raw_text_out,

        // Clock enables
        input  logic                        aes_state_in_lsb_32_ce,
        input  logic                        aes_state_in_msb_96_ce,
        input  logic                        aes_state_in_mask_ce,
        input  logic                        len_c_ce,
        input  logic                        len_a_ce,
        input  logic                        u_ce,
        input  logic                        x_ce,
        input  logic                        text_out_ce,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connection from/to outside of AES-GCM core
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Plaintext / Ciphertext or Associated data
        input  logic [3:0][3:0][7:0]        text_in,

        // AES-GCM calculation result
        output logic [3:0][3:0][7:0]        text_out,

        // Length of plaintext / ciphertext / associated data currently processed (in bytes)
        input  logic [4:0]                  gcm_text_length,

        // Initialization vector
        input  logic [95:0]                 iv,

        // Random data for masks
        input  logic [31:0]                 random_data,

        // Authentication tag
        output logic [0:127]                tag,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections from/to AES Core
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Output of AES cipher core (masked + mask)
        input  logic [3:0][3:0][7:0]        aes_state_out[2],

        // Input to next AES state (initial state)
        output logic [3:0][3:0][7:0]        aes_state_in[2],

        // Output mask for next round of masking
        input  logic [3:0][3:0][7:0]        aes_data_in_mask_o,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Other signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        busy,
        input  logic [31:0]                 rubbish,
        input  logic                        scan_mode,
        output logic                        bit_flip_err
    );


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Internal registers
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Multiplication coefficient H
    logic [127:0]                   h_q;

    // Multiplication Mask
    logic [127:0]                   m_q;

    // Current tag computation state (masked)
    logic [127:0]                   x_q;

    // Current tag unmask value computation state
    logic [127:0]                   u_q;

    // AES Core input register. Needs to hold 128 bits (to apply masks)
    logic [127:0]                   aes_state_in_q;
    logic [127:0]                   aes_state_in_mask_q;

    // Length registers holding number of ciphertext / plaintext / associated data bytes loaded
    logic [G_CTEXT_CNT_WIDTH-1:0]   len_c_q;
    logic [G_ADATA_CNT_WIDTH-1:0]   len_a_q;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Other datapath signals
    ///////////////////////////////////////////////////////////////////////////////////////////

    // AES core state gated by "aes_state_ungate"
    logic [3:0][3:0][7:0]           aes_state_out_gated[2];

    // AES core state unmasked
    logic [3:0][3:0][7:0]           aes_state_out_unmasked;

    // AES state input register next value (data + mask)
    logic [127:0]                   aes_state_in_next;
    logic [127:0]                   aes_state_in_d;
    logic [127:0]                   aes_state_in_mask_d;
    logic [127:0]                   text_in_linear;

    // GCM plaintext / ciphertext output
    logic [3:0][3:0][7:0]           text_out_d;
    logic [3:0][3:0][7:0]           text_out_gated;
    logic [3:0][3:0][7:0]           aes_state_out_transposed;

    // GCM counter
    logic [G_GCM_CNT_WIDTH-1:0]     gcm_cnt;
    logic [G_GCM_CNT_WIDTH-1:0]     gcm_cnt_next;

    // Encoding length (len(A) || len(C))
    logic [127:0]                   len_encoding_block;

    // Multiplier A muxes
    logic [127:0]                   mult_a_result;

    // Multiplier B muxes
    logic [127:0]                   mult_b_result;

    // Others
    logic [127:0]                   x_xor_src;
    logic [127:0]                   x_q_xored;
    logic [127:0]                   x_d;
    logic [127:0]                   u_d;
    logic [95:0]                    iv_eswap;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Other control / status signals
    ///////////////////////////////////////////////////////////////////////////////////////////

    logic                           mult_a_busy;
    logic                           mult_b_busy;

    logic                           tag_pipeline_rst_q;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Fault injection detections
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic                           bit_flip_err_mult_a;
    logic                           bit_flip_err_mult_b;
    logic                           bit_flip_x_xor_src;


    genvar i,j,k;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Tag pipeline reset register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    rst_reg #(
        .G_RST_VALUE    (1'b1)
    ) rst_reg_tag_pipeline_reg_inst (
        .rst            (rst),
        .clk            (clk),

        .tst_en         (scan_mode),

        .d              (tag_pipeline_rst),
        .q              (tag_pipeline_rst_q)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Input data register for AES Core
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Data
    always_ff @(posedge clk or posedge tag_pipeline_rst_q)
    begin
        if (tag_pipeline_rst_q) begin
            aes_state_in_q <= '0;
        end else begin
            if (aes_state_in_lsb_32_ce)
                aes_state_in_q[31:0] <= aes_state_in_d[31:0];
            if (aes_state_in_msb_96_ce)
                aes_state_in_q[127:32] <= aes_state_in_d[127:32];
        end
    end

    // Mask
    always_ff @(posedge clk or posedge tag_pipeline_rst_q)
    begin
        if (tag_pipeline_rst_q) begin
            aes_state_in_mask_q <= '0;
        end else begin
            if (aes_state_in_mask_ce)
                aes_state_in_mask_q <= aes_state_in_mask_d;
        end
    end

    assign iv_eswap = {<<8{iv}};
    assign text_in_linear = aes_ot_cube_to_linear(aes_transpose(text_in));

    always_comb
    begin
        if (sel_aes_in_reg_iv) begin
            aes_state_in_next[31:0] = {31'b0, 1'b1};
        end else if (sel_aes_gcm_next) begin
            aes_state_in_next[31:0] = gcm_cnt_next;
        end else if (sel_aes_text_in) begin
            aes_state_in_next[31:0] = text_in_linear[31:0];
        end else begin
            aes_state_in_next[31:0] = aes_state_in_q[31:0];
        end

        if (sel_aes_in_reg_iv) begin
            // Swap endian so that IV is also little endian for programmer!
            aes_state_in_next[127:32] = iv_eswap;
        end else if (sel_aes_text_in) begin
            aes_state_in_next[127:32] = text_in_linear[127:32];
        end else begin
            aes_state_in_next[127:32] = aes_state_in_q[127:32];
        end
    end

    // Mask the data
    assign aes_state_in_d = aes_state_in_next ^ aes_state_in_mask_q;

    // Mask for input data:
    //  - Initial mask shifted in from RBUS
    //  - Next round mask after calculation of previous round finished
    assign aes_state_in_mask_d = (sel_output_aes_mask) ? aes_data_in_mask_o :
                                                        {random_data, aes_state_in_mask_q[127:32]};

    assign aes_state_in[0] = aes_linear_to_ot_cube(aes_state_in_q);
    assign aes_state_in[1] = aes_linear_to_ot_cube(aes_state_in_mask_q);


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // GCM counter (only combo logic, counter is held in aes_state_in_q)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign gcm_cnt = aes_state_in_q[G_GCM_CNT_WIDTH-1:0] ^ aes_state_in_mask_q[G_GCM_CNT_WIDTH-1:0];

    assign gcm_cnt_next = gcm_cnt + 1;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Counters holding length of ciphertext and associated data
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge tag_pipeline_rst_q)
    begin
        if (tag_pipeline_rst_q) begin
            len_c_q <= '0;
            len_a_q <= '0;
        end else begin
            if (len_c_ce)
                len_c_q <= len_c_q + gcm_text_length;

            if (len_a_ce)
                len_a_q <= len_a_q + gcm_text_length;
        end
    end

    // Form length encoding at the end of tag computation, convert "len_c_q" and "len_a_q" to
    // bits
    always_comb
    begin
        len_encoding_block = '0;
        len_encoding_block[G_CTEXT_CNT_WIDTH + 2 : 3] = len_c_q;
        len_encoding_block[66 + G_ADATA_CNT_WIDTH : 67] = len_a_q;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AES core outputs gating. Un-gate only when outputs shall be unmasked
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (i = 0; i < 4; i++) begin
            for (j = 0; j < 4; j++) begin

                ///////////////////////////////////////////////////////////////////////////////////
                // Gating of AES output so that we don't XOR masked output with mask permanently
                ///////////////////////////////////////////////////////////////////////////////////
                for (k = 0; k < 8; k++) begin

                    gate_and_2 gate_and_2_ungate_text_inst (
                        .a      (aes_state_out[0][i][j][k]),
                        .b      (aes_state_ungate),

                        .y      (aes_state_out_gated[0][i][j][k])
                    );

                    gate_and_2 gate_and_2_ungate_mask_inst (
                        .a      (aes_state_out[1][i][j][k]),
                        .b      (aes_state_ungate),

                        .y      (aes_state_out_gated[1][i][j][k])
                    );

                end

                ///////////////////////////////////////////////////////////////////////////////////
                // Compute AES cipher core output
                ///////////////////////////////////////////////////////////////////////////////////
                assign aes_state_out_unmasked[i][j] = aes_state_out_gated[0][i][j] ^ aes_state_out_gated[1][i][j];

                ///////////////////////////////////////////////////////////////////////////////////
                // Compute plaintext / ciphertext

                assign text_out_gated[i][j] = text_in[i][j] ^ aes_state_out_transposed[i][j];

            end
        end
    endgenerate


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // text_in and text_out must be transposed to achieve "column first" format
    // (single element of text_out corresponds to 4 consecutive bytes of text)
    //////////////////////////////////////////////////////////////////////////////////////////////
    assign aes_state_out_transposed = aes_transpose(aes_state_out_unmasked);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // gate unused bytes if input size is not multiple of block size
    //////////////////////////////////////////////////////////////////////////////////////////////
    assign text_out_d = (sel_raw_text_out) ? aes_state_out_transposed :
                                             gate_block(text_out_gated, gcm_text_length);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register output data
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge tag_pipeline_rst_q)
    begin
        if (tag_pipeline_rst_q) begin
            text_out <= '{default: '0};
        end else begin
            if (text_out_ce) begin
                text_out <= text_out_d;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Multiplier A pipeline - Computes unmask value: M x H^(m+n-1)
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign u_d = (sel_u_d) ? m_q : mult_a_result;

    ts_gf_2_mult #(
        .P_WIDTH        (128),
        .P_POLYNOMIAL   (P_GCM_POLYNOMIAL)
    ) ts_gf_2_mult_a_inst (

        // Clock and synchronized reset
        .clk            (clk),
        .rst            (tag_pipeline_rst_q),

        // Control / Status signals
        .compute_mult   (compute_mult),
        .busy           (mult_a_busy),

        // Datapath input / output
        .operand_x      (u_q),
        .operand_y      (h_q),

        .result         (mult_a_result),

        .bit_flip_err   (bit_flip_err_mult_a),
        .rubbish        (rubbish)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Multiplier B pipeline - Computes Masked result
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    always_comb
    begin
        x_xor_src = '0;
        bit_flip_x_xor_src = '0;

        case (sel_x_xor_src)
        P_SEL_X_TEXT_IN:    x_xor_src = aes_ot_cube_to_linear(aes_transpose(gate_block(text_in, gcm_text_length)));
        P_SEL_X_TEXT_OUT:   x_xor_src = aes_ot_cube_to_linear(aes_transpose(text_out));

        P_SEL_X_M:          x_xor_src = m_q;
        P_SEL_X_U:          x_xor_src = u_q;
        P_SEL_X_LEN_ENCODE: x_xor_src = len_encoding_block;
        P_SEL_X_AES_OUT:    x_xor_src = aes_ot_cube_to_linear(aes_state_out_unmasked);
        default:
            bit_flip_x_xor_src = 1'b1;
        endcase
    end

    assign x_q_xored = x_q ^ x_xor_src;

    assign x_d = (sel_x_d_xored) ? x_q_xored : mult_b_result;

    ts_gf_2_mult #(
        .P_WIDTH        (128),
        .P_POLYNOMIAL   (P_GCM_POLYNOMIAL)
    ) ts_gf_2_mult_b_inst (

        // Clock and synchronized reset
        .clk            (clk),
        .rst            (tag_pipeline_rst_q),

        // Control / Status signals
        .compute_mult   (compute_mult),
        .busy           (mult_b_busy),

        // Datapath input / output
        .operand_x      (h_q),
        .operand_y      (x_q),

        .result         (mult_b_result),

        .bit_flip_err   (bit_flip_err_mult_b),
        .rubbish        (rubbish)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registers
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // U - Unmask value
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge tag_pipeline_rst_q)
    begin
        if (tag_pipeline_rst_q) begin
           u_q <= '0;
        end else begin
            if (u_ce) begin
                u_q <= u_d;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // X - Masked tag computation state
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge tag_pipeline_rst_q)
    begin
        if (tag_pipeline_rst_q) begin
           x_q <= '0;
        end else begin
            if (x_ce) begin
                x_q <= x_d;
            end
        end
    end

    // Swap endianity so that output tag is also Little endian!
    assign tag = {<<8{x_q}};

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Mask M
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge tag_pipeline_rst_q)
    begin
        if (tag_pipeline_rst_q) begin
            m_q <= '0;
        end else begin
            if (load_tag_mask_word) begin
                m_q <= {m_q[95:0], random_data};
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Hash Key H
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge tag_pipeline_rst_q)
    begin
        if (tag_pipeline_rst_q) begin
            h_q <= '0;
        end else begin
            if (load_hash_key) begin
                h_q <= aes_ot_cube_to_linear(aes_state_out_unmasked);
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Other signals
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign busy = mult_a_busy | mult_b_busy;

    assign bit_flip_err = bit_flip_err_mult_a |
                          bit_flip_err_mult_b |
                          bit_flip_x_xor_src;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on

endmodule

