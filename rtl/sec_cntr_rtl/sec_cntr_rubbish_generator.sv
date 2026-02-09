/**************************************************************************************************
* Security Center - Rubbish generator
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_rubbish_generator (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys,
        input  logic                    rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map configuration
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [1:0]              config_pes,
        input  logic                    config_gpen,

        input  logic                    precharge_en_scb,
        input  logic                    precharge_en_cpb,
        input  logic                    precharge_en_macandd,
        input  logic                    precharge_en_spect,
        input  logic                    precharge_en_kdb,
        input  logic                    precharge_en_fss,
        input  logic                    precharge_en_otp,
        input  logic                    precharge_en_mbist,

        input  logic [15:0]             precharge_prescaler,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Analog arbiter outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    bd_rng_arbiter_out_1,
        input  logic                    bd_rng_arbiter_out_2,

        input  logic                    ptrng0_dns_output,
        input  logic                    ptrng1_dns_output,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Remaining parts of precharge
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    puf_rnd,
        output logic                    sc_alea,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Analog arbiter outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]             rubbish_scb,
        output logic [31:0]             rubbish_cpb,
        output logic [31:0]             rubbish_macandd,
        output logic [31:0]             rubbish_spect,
        output logic [31:0]             rubbish_kdb,
        output logic [31:0]             rubbish_fss,
        output logic [31:0]             rubbish_otp,
        output logic [7:0]              rubbish_mbist
    );

    // Entropy from analog
    logic           entropy_source;
    logic           entropy_source_sync;

    // Entropy sampling counter
    logic [15:0]    sample_cnt_d;
    logic [15:0]    sample_cnt_q;
    logic           sample_cnt_expired;

    // Entropy LFSR
    logic [127:0]   entropy_sr_d;
    logic [127:0]   entropy_sr_q;
    logic           lfsr_input;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Select DNS or arbiter out. Both asynchronous
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (config_pes)
        2'b00: entropy_source = bd_rng_arbiter_out_1;
        2'b01: entropy_source = ptrng0_dns_output;
        2'b10: entropy_source = bd_rng_arbiter_out_2;
        2'b11: entropy_source = ptrng1_dns_output;
        endcase;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Input to this synchronizer is not registered. This is OK and intended by design!
    // Random information in case of glitch does not functionally mind here. The synchronizer
    // here is purely to get rid of metastability on "entropy_async" signal.
    ///////////////////////////////////////////////////////////////////////////////////////////
    sig_sync sig_sync_entropy_inst(
        .clk        (clk_sys),
        .rst        (rst),
        .data_in    (entropy_source),

        .data_out   (entropy_source_sync)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Sampling counter
    ///////////////////////////////////////////////////////////////////////////////////////////

    assign sample_cnt_expired   = (sample_cnt_q >= precharge_prescaler) ? 1'b1 : 1'b0;
    assign sample_cnt_d         = (sample_cnt_expired) ? 16'h0 : sample_cnt_q + 1;

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            sample_cnt_q <= '0;
        end else begin
            if (config_gpen) begin
                sample_cnt_q <= sample_cnt_d;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // 128 bit LFSR seeded by entropy
    //  - When sampling value from analog, shift in the entropy
    //  - Otherwise compute LFSR
    //
    // Polynomial: X^128 + X^127 + X^126 + X^121 + X^1
    //
    ///////////////////////////////////////////////////////////////////////////////////////////

    assign lfsr_input = entropy_sr_q[127] ^
                        entropy_sr_q[126] ^
                        entropy_sr_q[125] ^
                        entropy_sr_q[120];

    assign entropy_sr_d[127:1] = entropy_sr_q[126:0];
    assign entropy_sr_d[0]     = (sample_cnt_expired) ? {entropy_source_sync} : lfsr_input;

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            entropy_sr_q <= 128'h55AA55AA55AA55AA55AA55AA55AA55AA;
        end else begin
            if (config_gpen) begin
                entropy_sr_q <= entropy_sr_d;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Sampling counter
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign puf_rnd = entropy_source_sync;
    assign sc_alea = entropy_source_sync;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Gating precharge output outputs for peripherals.
    ///////////////////////////////////////////////////////////////////////////////////////////
    genvar i;
    for (i=0; i<32; i++) begin

        gate_and_2 gate_and_2_scb_inst(
            .a  (entropy_sr_q[i]),
            .b  (precharge_en_scb),

            .y  (rubbish_scb[i])
        );

        gate_and_2 gate_and_2_cpb_inst(
            .a  (entropy_sr_q[i+32]),
            .b  (precharge_en_cpb),

            .y  (rubbish_cpb[i])
        );

        gate_and_2 gate_and_2_macandd_inst(
            .a  (entropy_sr_q[i+64]),
            .b  (precharge_en_macandd),

            .y  (rubbish_macandd[i])
        );

        gate_and_2 gate_and_2_spect_inst(
            .a  (entropy_sr_q[i+96]),
            .b  (precharge_en_spect),

            .y  (rubbish_spect[i])
        );

        gate_and_2 gate_and_2_kdb_inst(
            .a  (entropy_sr_q[i+32]),
            .b  (precharge_en_kdb),

            .y  (rubbish_kdb[i])
        );

        gate_and_2 gate_and_2_fss_inst(
            .a  (entropy_sr_q[i+64]),
            .b  (precharge_en_fss),

            .y  (rubbish_fss[i])
        );

        gate_and_2 gate_and_2_otp_inst(
            .a  (entropy_sr_q[i+96]),
            .b  (precharge_en_otp),

            .y  (rubbish_otp[i])
        );
    end

    genvar j;
    for (j=0; j<8; j++) begin
        gate_and_2 gate_and_2_mbist_inst(
            .a  (entropy_sr_q[j]),
            .b  (precharge_en_mbist),

            .y  (rubbish_mbist[j])
        );
    end

endmodule