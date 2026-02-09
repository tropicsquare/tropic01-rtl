/**************************************************************************************************
* SHA256 datapath
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_sha_256_datapath import ts_sha_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                clk,
        input  logic                rst_hash_reg,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Clock enable for datapath pipeline
        input  logic [7:0]          hash_ce,
        input  logic                abcdefgh_ce,
        input  logic                w_ce,
        input  logic                w_i_ce,
        input  logic                w_plus_k_ce,
        input  logic                t1_ce,

        // Selector for state variable next state
        //  0 - Choose initial value (previous H0 - H7)
        //  1 - Choose new value (calculation step)
        input  logic                abcdefgh_init,

        // Round counter and multiplexor counter
        input  logic [5:0]          rnd_cnt,
        input  logic [2:0]          mux_cnt,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Next block of input message. Must be already padded by integrating system.
        //  511 / 480 / M0  / First 32/bit block of message
        //      ...
        //   31 /  0  / M15 / Last 32/bit block of message
        input  logic [511:0]       message,

        // Current hash value / valid when hash_gnt is 1
        output logic [255:0]        hash_val
    );

    // Current HASH state register
    logic [31:0]            hash_q[8];
    logic [31:0]            hash_q_muxed;
    logic [31:0]            hash_q_added;

    // Register with working variables (a-g)
    logic [31:0]            a_d;
    logic [31:0]            b_d;
    logic [31:0]            c_d;
    logic [31:0]            d_d;
    logic [31:0]            e_d;
    logic [31:0]            f_d;
    logic [31:0]            g_d;
    logic [31:0]            h_d;

    logic [31:0]            a_q;
    logic [31:0]            b_q;
    logic [31:0]            c_q;
    logic [31:0]            d_q;
    logic [31:0]            e_q;
    logic [31:0]            f_q;
    logic [31:0]            g_q;
    logic [31:0]            h_q;

    // Final state var value after 80 rounds muxed for addition to current hash value!
    logic [31:0]            state_var_muxed;

    // Message schedule (Wi) - Whole memory
    logic [31:0]            w_q_1;
    logic [31:0]            w_q_6;
    logic [31:0]            w_q_14;
    logic [31:0]            w_q_15;

    // Muxed message input has the same dimension as schedule memory
    logic [31:0]            msg_input[16];

    // Calculated Message schedule for i-th calculation step
    logic [31:0]            w_i_d;
    logic [31:0]            w_i_q;

    // I-th message schedule muxed with input message!
    logic [31:0]            w_i_q_muxed;

    // Muxed round constant
    logic [31:0]            k_i;

    // Intermediate calculation signals
    logic [31:0]            w_plus_k_d;
    logic [31:0]            w_plus_k_q;

    // Summation in each next step
    logic [31:0]            t_1_q;
    logic [31:0]            t_1_d;
    logic [31:0]            t_2;
    logic [31:0]            t_1_plus_t_2;
    logic [31:0]            d_plus_t_1;

    // Intermediate result
    logic [31:0]            sigma_0_256_out;
    logic [31:0]            sigma_1_256_out;
    logic [31:0]            ch_out;
    logic [31:0]            epsilon_1_256_out;
    logic [31:0]            epsilon_0_256_out;
    logic [31:0]            maj_out;

    genvar i;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Hash register
    //
    // It is reset to Hash init value! It is loaded one 32/bit word at a time at the end of
    // calculation for whole block M!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (i=0; i<8; i++) begin
            always_ff @(posedge clk or posedge rst_hash_reg)
            begin
                if (rst_hash_reg) begin
                    hash_q[i] <= C_SHA_256_INIT_VALUE[i];
                end else begin
                    if (hash_ce[i]) begin
                        hash_q[i] <= hash_q_added;
                    end
                end
            end
        end
    endgenerate

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Muxing state variable and current hash value for addition with current hash register!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (mux_cnt)
        3'b000: state_var_muxed = a_q;
        3'b001: state_var_muxed = b_q;
        3'b010: state_var_muxed = c_q;
        3'b011: state_var_muxed = d_q;
        3'b100: state_var_muxed = e_q;
        3'b101: state_var_muxed = f_q;
        3'b110: state_var_muxed = g_q;
        default:
            state_var_muxed = h_q;
        endcase;
    end

    assign hash_q_muxed = hash_q[mux_cnt];

    // Adding muxed state variable to muxed Hash value
    assign hash_q_added = hash_q_muxed + state_var_muxed;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registers with working variables a,b,c,d,e,f,g,h
    //
    // This is datapath register only, not reset to save area!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk)
    begin
        if (abcdefgh_ce) begin
            a_q <= a_d;
            b_q <= b_d;
            c_q <= c_d;
            d_q <= d_d;
            e_q <= e_d;
            f_q <= f_d;
            g_q <= g_d;
            h_q <= h_d;
        end;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Message schedule memory
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_sha_message_schedule #(
        .P_WIDTH        (32)
    ) ts_sha_message_schedule_inst (
        // Clock
        .clk            (clk),

        // Control signals
        .w_ce           (w_ce),

        // Datapath connections
        .w_i_q_muxed    (w_i_q_muxed),
        .w_q_1          (w_q_1),
        .w_q_6          (w_q_6),
        .w_q_14         (w_q_14),
        .w_q_15         (w_q_15)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Calculation of next value of state variables a/g
    //
    // This is datapath register only, not reset to save area!
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Muxing round constant from constants ROM. Constants ROM could be realized as hard/macro,
    // but for simplicity we define it as array of constants and rely on optimizations to provide
    // good result!
    assign k_i = C_SHA256_ROUND_CONSTANTS[rnd_cnt];


    // Calculating Wi round constant
    //
    // Note: This lacks muxing with message input during first 16 rounds! To shorten long path in
    //       this stage, we mux with input data after registering Wi when adding with Ki! Sort/of
    //       manual retiming!

    ts_sha_sigma_0_256 ts_sha_sigma_0_256_inst(
        .x      (w_q_14),

        .o      (sigma_0_256_out)
    );

    ts_sha_sigma_1_256 ts_sha_sigma_1_256_inst(
        .x      (w_q_1),

        .o      (sigma_1_256_out)
    );

    assign w_i_d = sigma_1_256_out + w_q_6 + sigma_0_256_out + w_q_15;

    always_ff @(posedge clk)
    begin
        if (w_i_ce) begin
            w_i_q <= w_i_d;
        end;
    end

    // Muxing message input with Wi calculation.
    generate
        for (i=0; i<16; i++) begin
            assign msg_input[i] = message[(511 - (i * 32)) -: 32];
        end
    endgenerate;

    always_comb
    begin
        if (rnd_cnt < 16) begin
            w_i_q_muxed = msg_input[rnd_cnt];
        end else begin
            w_i_q_muxed = w_i_q;
        end
    end

    // Calculating Wi + ki. Note that muxed value must be taken to have correct Wi!
    assign w_plus_k_d = w_i_q_muxed + k_i;

    always_ff @(posedge clk)
    begin
        if (w_plus_k_ce) begin
            w_plus_k_q <= w_plus_k_d;
        end
    end

    // Calculation of T1
    ts_sha_ch #(
        .P_WIDTH        (32)
    ) ts_sha_ch_inst (
        .x              (e_q),
        .y              (f_q),
        .z              (g_q),

        .o              (ch_out)
    );

    ts_sha_epsilon_1_256 ts_sha_epsilon_1_256_inst (
        .x              (e_q),

        .o              (epsilon_1_256_out)
    );

    assign t_1_d = w_plus_k_q + ch_out + epsilon_1_256_out + h_q;

    always_ff @(posedge clk)
    begin
        if (t1_ce) begin
            t_1_q <= t_1_d;
        end
    end


    // Calculation of T2 (registering not needed, goes directly to a_d)
    ts_sha_epsilon_0_256 ts_sha_epsilon_0_256_inst (
        .x              (a_q),

        .o              (epsilon_0_256_out)
    );

    ts_sha_maj #(
        .P_WIDTH        (32)
    ) ts_sha_maj_inst (
        .x              (a_q),
        .y              (b_q),
        .z              (c_q),

        .o              (maj_out)
    );

    assign t_2 = epsilon_0_256_out + maj_out;

    assign t_1_plus_t_2 = t_1_q + t_2;
    assign d_plus_t_1 = d_q + t_1_q;

    // Calculation of next value of state variables a-g
    always_comb
    begin
        if (abcdefgh_init) begin
            a_d = hash_q[0];
            b_d = hash_q[1];
            c_d = hash_q[2];
            d_d = hash_q[3];
            e_d = hash_q[4];
            f_d = hash_q[5];
            g_d = hash_q[6];
            h_d = hash_q[7];
        end else begin
            a_d = t_1_plus_t_2;
            b_d = a_q;
            c_d = b_q;
            d_d = c_q;
            e_d = d_plus_t_1;
            f_d = e_q;
            g_d = f_q;
            h_d = g_q;
        end
    end

    assign hash_val = {hash_q[0], hash_q[1], hash_q[2], hash_q[3],
                       hash_q[4], hash_q[5], hash_q[6], hash_q[7]};

endmodule