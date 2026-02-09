/**************************************************************************************************
* TASSIC - OTP macro model for FPGA
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module omm_behav_model (
    // OTP macro interface
    input  logic   	          	SIG13,
    input  logic   	          	SIG12,
    input  logic   	    [10:0]	SIG1,
    input  logic   	     [5:0]	SIG2,
    input  logic   	          	SIG3,
    input  logic   	          	SIG10,
    input  logic   	          	SIG9,
    input  logic   	    [31:0]	SIG4,
    output logic   	    [31:0]	SIG5,
    input  logic   	          	SIG8,
    input  logic   	     [3:0]	SIG6,
    input  logic   	          	SIG11,
    input  logic   	          	SIG7,
    // additional signals for FPGA model
    input  logic                clk_fpga,
    input  logic                reset_fpga

);

    /* signal declarations */
    /**********************************************************************************************/

    /* OTP and ECC signals */
    logic [38:0] ecc_encoder_out, ecc_decoder_in;
    logic [37:0] otp_word_encoded;
    logic [31:0] otp_word_decoded, ecc_encoder_in, ecc_decoder_out, ecc_decoder_out_dff;
    logic [1:0] otp_read;
    logic otp_word_decoded_loaded, prepare_otp_read, otp_program_bit;
    logic ptm_read;

    /* XPM signals */
    logic [37:0] xpm_din, xpm_dout;
    logic [1:0] read_xpm;
    logic xpm_we, prepare_read_xpm;
    /**********************************************************************************************/

    /* signal assignments */
    /**********************************************************************************************/
    // OTP - values according to the Operation Mode Truth Table
    assign ptm_read = (SIG6 == 4'h0)     // USER_READ
                   || (SIG6 == 4'h1)     // INIT_MARGIN_READ
                   || (SIG6 == 4'h4)     // PGM_MARGIN_READ
                   || (SIG6 == 4'h9)     // HT_INIT_MARGIN_READ
                   || (SIG6 == 4'hC);    // HT_PGM_MARGIN_READ

    assign prepare_otp_read = (SIG9 && ptm_read && SIG10 && ! SIG7 && ! SIG8 && SIG12);
    assign otp_program_bit  = (SIG7 && SIG6 == 4'b0010 && SIG10 && SIG8 && SIG12 && (SIG2 < 6'd32));

    // XPM
    assign xpm_we           = (SIG7 && SIG6 == 4'b0010 && SIG10 && SIG8 && SIG12 && (SIG2 == 6'd37));
    assign prepare_read_xpm = (! otp_word_decoded_loaded && SIG10 && SIG8 && ! SIG7 && SIG2 == 6'b0);
    /**********************************************************************************************/

    always_ff @(posedge clk_fpga or posedge reset_fpga) begin : read_access
        if (reset_fpga) begin
            otp_read <= 2'b00;
        end else begin
            if (prepare_otp_read) begin // data from XPM is ready
                otp_read <= 2'b01;
            end
            if (otp_read == 2'b01) begin // data from XPM is decoded
                otp_read <= 2'b10;
            end
            if (otp_read == 2'b10) begin // decoded data from XPM is ready
                SIG5    <= ~ecc_decoder_out_dff;
                otp_read <= 2'b00;
            end
        end
    end

    always_ff @(posedge clk_fpga or posedge reset_fpga) begin : program_access
        if (reset_fpga) begin
            otp_word_decoded        <= 38'b0;
            otp_word_decoded_loaded <= 0;
            read_xpm                <= 2'b00;
        end else begin
            if (prepare_read_xpm) begin
                read_xpm <= 2'b01;
            end
            if (read_xpm == 2'b01) begin // data from XPM is ready
                read_xpm <= 2'b10;
            end
            if (read_xpm == 2'b10) begin // data from XPM is decoded
                read_xpm <= 2'b11;
            end
            /* read word from memory */
            if (read_xpm == 2'b11) begin // decoded data from XPM is ready
                otp_word_decoded        <= ~ecc_decoder_out_dff;
                otp_word_decoded_loaded <= 1;
                read_xpm                <= 2'b00;
            end
            /* program bits in the loaded word from memory */
            if (otp_program_bit) begin
                if (otp_word_decoded[SIG2[4:0]]) begin
                    otp_word_decoded[SIG2[4:0]] <= SIG4[SIG2[4:0]];
                end
            end
            /* get ready for future read from memory */
            if (SIG2 == 6'd33) begin
                otp_word_decoded_loaded <= 0;
            end
        end
    end

    always_ff @(posedge clk_fpga) begin : ecc_flip_flops
        // encoder
        ecc_encoder_in <= otp_word_decoded;
        xpm_din        <= ~ecc_encoder_out[38:1];
        // decoder
        ecc_decoder_in      <= { ~xpm_dout, 1'b0 };
        ecc_decoder_out_dff <= ecc_decoder_out;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RAM Memory emulating OTP
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ram_sp #(
        .G_DATA_WIDTH  (39),
        .G_DEPTH       (256),
        .G_ADDR_WIDTH  (11),
        .G_INIT        (39'h7F_FFFF_FFFF)
    ) i_ram_sp (
        .clk            (clk_fpga),
        .data_in        (xpm_din),
        .address        (SIG1),
        .write          (xpm_we),
        .data_out       (xpm_dout)
    );


    /* ECC module */
    ecc i_ecc (
        ///////////////////////////////////////////////////////////////////////////////////////////////
        // Encoder interface:
        ///////////////////////////////////////////////////////////////////////////////////////////////
        .encoder_data_i(~ecc_encoder_in),
        .encoder_data_o(ecc_encoder_out),
        ///////////////////////////////////////////////////////////////////////////////////////////////
        // Decoder interface:
        ///////////////////////////////////////////////////////////////////////////////////////////////
        .decoder_data_i(ecc_decoder_in),
        .decoder_data_o(ecc_decoder_out)
    );
    /* End of ECC module instantiation */

endmodule