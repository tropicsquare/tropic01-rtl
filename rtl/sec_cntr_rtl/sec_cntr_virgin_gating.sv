/**************************************************************************************************
* Security Center - Gating of signals chaning between Virgin/Provisioned
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_virgin_gating import sec_cntr_pkg::*; #(
        parameter logic [31:0]  G_LOCK_KEY
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys,
        input  logic                            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // EFuse readout interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            efuse_rdata_bit[3],
        input  logic [2:0]                      efuse_rdata_addr[3],
        input  logic                            efuse_rdata_valid[3],

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Life-cycle controller interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // OTP readout interfaces
        input  logic [31:0]                     otp_rdata,
        input  logic                            otp_rdata_low_valid,
        input  logic                            otp_rdata_high_valid,

        // Efuse output status signals
        output logic                            efuse_rdata_is_virgin[3],
        output logic                            efuse_rdata_is_consistent[3],

        // OTP status signals
        output logic                            otp_high_low_is_consistent,
        output logic                            otp_high_is_virgin,

        // Config
        input  logic [31:0]                     provision_val,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Lock bus driving
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]                     lock_bus,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Inputs from pads
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            scan_mode_from_pad,
        input  logic                            flash_test_mode,
        input  logic                            test_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Lock signals for the system
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Scan mode for internal system
        output logic                            scan_mode,

        // Scan mode for scan chain inputs/outputs
        output logic                            scan_mode_scan_en,
        output logic                            scan_mode_scan_clk_slow,
        output logic                            scan_mode_scan_clk_fast,
        output logic                            scan_mode_scan_rst,
        output logic                            scan_mode_scan_spc,
        output logic                            scan_mode_scan_edt,

        output logic                            scan_mode_scan_in_0,
        output logic                            scan_mode_scan_out_0,

        output logic                            scan_mode_scan_in_1,
        output logic                            scan_mode_scan_out_1,

        output logic                            scan_mode_scan_in_2,
        output logic                            scan_mode_scan_out_2,

        output logic                            scan_mode_scan_in_3,
        output logic                            scan_mode_scan_out_3,

        output logic                            scan_mode_scan_in_4,
        output logic                            scan_mode_scan_out_4,

        output logic                            scan_mode_scan_in_5,
        output logic                            scan_mode_scan_out_5,

        // Locking of GPO observation
        output logic                            gpo_0_en,
        output logic                            gpo_1_en,
        output logic                            gpo_2_en,
        output logic                            gpo_3_en,

        // Locking of PUF test features.
        output logic [3:0]                      puf_secure_dft,

        // TPDI bus
        input  logic                            tpdi_lsu_req,
        input  logic [31:0]                     tpdi_lsu_addr,
        input  logic                            tpdi_lsu_we,
        input  logic [31:0]                     tpdi_lsu_wdata,
        input  logic [3:0]                      tpdi_lsu_be,
        output logic                            tpdi_lsu_gnt,
        output logic                            tpdi_lsu_rvalid,
        output logic [31:0]                     tpdi_lsu_rdata,

        output logic                            tpdi_lsu_gated_req,
        output logic [31:0]                     tpdi_lsu_gated_addr,
        output logic                            tpdi_lsu_gated_we,
        output logic [31:0]                     tpdi_lsu_gated_wdata,
        output logic [3:0]                      tpdi_lsu_gated_be,
        input  logic                            tpdi_lsu_gated_gnt,
        input  logic                            tpdi_lsu_gated_rvalid,
        input  logic [31:0]                     tpdi_lsu_gated_rdata,

        // Flash Test mode signals
        input  logic                            fss_spi_ungated_clk,
        input  logic                            fss_spi_ungated_cs,
        input  logic                            fss_spi_ungated_sdi,
        output logic                            fss_spi_ungated_sdo,
        output logic                            fss_spi_ungated_sdo_flag,

        output logic                            fss_spi_clk,
        output logic                            fss_spi_cs,
        output logic                            fss_spi_sdi,
        input  logic                            fss_spi_sdo,
        input  logic                            fss_spi_sdo_flag,

        // Ext clock gating
        input  logic                            sel_ext_clk,
        output logic                            sel_ext_clk_gated,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            bit_flip_err
    );

    // eFuse outputs
    logic [7:0] efuse_out[3];
    logic [7:0] efuse_rdata_d[3];
    logic [7:0] efuse_rdata_q[3];

    localparam logic [7:0] C_EFUSE_XOR_VAL [3] = {
        ~G_LOCK_KEY [31  :  24],
        ~G_LOCK_KEY [23  :  16],
        ~G_LOCK_KEY [15  :  8]
    };

    localparam logic [7:0] C_EFUSE_RST_VAL [3] = {
        G_LOCK_KEY [31  :  24],
        G_LOCK_KEY [23  :  16],
        G_LOCK_KEY [15  :  8]
    };

    logic [31:0] efuse_rdata_concat;

    // OTP outputs
    logic [31:0] otp_rdata_low_d;
    logic [31:0] otp_rdata_low_q;

    logic [31:0] otp_rdata_high_d;
    logic [31:0] otp_rdata_high_q;

    // Lock bus register
    logic [31:0] otp_and_fuse_data_merged;
    logic [31:0] lock_bus_d;
    logic        lock_bus_parity_d;
    logic        lock_bus_parity_q;

    // Local enables for TPDI
    logic        en_tpdi_lsu_req;
    logic [31:0] en_tpdi_lsu_addr;
    logic        en_tpdi_lsu_we;
    logic [31:0] en_tpdi_lsu_wdata;
    logic [3:0]  en_tpdi_lsu_be;
    logic        en_tpdi_lsu_gnt;
    logic        en_tpdi_lsu_rvalid;
    logic [31:0] en_tpdi_lsu_rdata;

    // Local enables for PUF Secure DFT mode
    logic [3:0] puf_secure_dft_en;

    // Local enables for Flash Test mode
    logic       fss_spi_clk_en;
    logic       fss_spi_cs_en;
    logic       fss_spi_sdi_en;
    logic       fss_spi_sdo_en;
    logic       fss_spi_sdo_flag_en;

    // Select external clock
    logic       sel_ext_clk_en;

    logic       tpdi_lsu_req_q;

    genvar      i;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Buffer eFuse outputs
    ///////////////////////////////////////////////////////////////////////////////////////////
    generate
        for (i = 0; i < 3; i++) begin

            always_comb
            begin
                efuse_rdata_d[i] = efuse_rdata_q[i];

                // XOR in the G_LOCK_KEY so that the register holding the eFuse value
                // does not hold 0 in "virgin".
                efuse_rdata_d[i][efuse_rdata_addr[i]] =
                    efuse_rdata_bit[i] ^ C_EFUSE_XOR_VAL[i][efuse_rdata_addr[i]];
            end

            always_ff @(posedge clk_sys or posedge rst)
            begin
                if (rst) begin
                    efuse_rdata_q[i] <= C_EFUSE_RST_VAL[i];
                end else begin
                    if (efuse_rdata_valid[i]) begin
                        efuse_rdata_q[i] <= efuse_rdata_d[i];
                    end
                end
            end

            // Virgin state is if:
            //  Efuse has zeroes, thus eFuse Q has ~G_LOCK_KEY.
            assign efuse_rdata_is_virgin[i]      =
                    (efuse_rdata_q[i] == C_EFUSE_XOR_VAL[i]) ? 1'b1 : 1'b0;

        end
    endgenerate


    // Provisioned state is if:
    //   Efuse has PROVISION_VAL, thus efuse Q has PROVISION_VAL ^ (~G_LOCK_KEY)

    assign efuse_rdata_is_consistent[0] =
            (efuse_rdata_q[0] ==
            (C_EFUSE_XOR_VAL[0] ^ otp_rdata_high_q[31:24])) ? 1'b1 : 1'b0;

    assign efuse_rdata_is_consistent[1] =
            (efuse_rdata_q[1] ==
            (C_EFUSE_XOR_VAL[1] ^ otp_rdata_high_q[23:16])) ? 1'b1 : 1'b0;

    assign efuse_rdata_is_consistent[2] =
            (efuse_rdata_q[2] ==
            (C_EFUSE_XOR_VAL[2] ^ otp_rdata_high_q[15:8])) ? 1'b1 : 1'b0;


    assign efuse_rdata_concat = {efuse_rdata_q[0], efuse_rdata_q[1], efuse_rdata_q[2], 8'h00};


    ///////////////////////////////////////////////////////////////////////////////////////////
    // OTP output buffering
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign otp_rdata_low_d[7:0]  = (~G_LOCK_KEY[7:0]) ^ otp_rdata[7:0];
    assign otp_rdata_low_d[31:8] = otp_rdata[31:8];

    assign otp_rdata_high_d = otp_rdata;

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            otp_rdata_low_q[7:0]   <= (G_LOCK_KEY[7:0] ^ 8'hFF);
            otp_rdata_low_q[31:8]  <= '1;
            otp_rdata_high_q       <= '1;
        end else begin
            if (otp_rdata_low_valid) begin
               otp_rdata_low_q      <= otp_rdata_low_d;
            end

            if (otp_rdata_high_valid) begin
               otp_rdata_high_q     <= otp_rdata_high_d;
            end
        end
    end

    assign otp_high_low_is_consistent =
        (otp_rdata_low_q == {otp_rdata_high_q[31:8], otp_rdata_high_q[7:0] ^ (~G_LOCK_KEY[7:0])});

    assign otp_high_is_virgin =
        (otp_rdata_high_q == 32'hFFFF_FFFF);


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Lock bus driving
    ///////////////////////////////////////////////////////////////////////////////////////////

    for (i = 0; i < 32; i++) begin
        gate_xor_2 gate_xor_2_inst (
            .a  (efuse_rdata_concat[i]),
            .b  (otp_rdata_low_q[i]),

            .y  (otp_and_fuse_data_merged[i])
        );
    end

    assign lock_bus_d = otp_and_fuse_data_merged;
    assign lock_bus_parity_d = ^(lock_bus_d);

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            lock_bus <= ~(G_LOCK_KEY);
            lock_bus_parity_q <= ^(~(G_LOCK_KEY));
        end else begin
            lock_bus <= lock_bus_d;
            lock_bus_parity_q <= lock_bus_parity_d;
        end
    end

    assign bit_flip_err = 1'b1 ? (lock_bus_parity_q != ^(lock_bus)) : 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Locks of test features by life-cycle state
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Scan chains
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Global scan_mode signal
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_mode (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_en
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_en (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_en),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_clk_slow
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_clk_slow (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_clk_slow),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_clk_fast
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_clk_fast (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_clk_fast),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_rst
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_rst (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_rst),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_spc
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_spc (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_spc),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_edt
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_edt (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_edt),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_in_0
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_in_0 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_in_0),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_out_0
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_out_0 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_out_0),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_in_1
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_in_1 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_in_1),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_out_1
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_out_1 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_out_1),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_in_2
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_in_2 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_in_2),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_out_2
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_out_2 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_out_2),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_in_3
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_in_3 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_in_3),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_out_3
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_out_3 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_out_3),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_in_4
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_in_4 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_in_4),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_out_4
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_out_4 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_out_4),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_in_5
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_in_5 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_in_5),
        .lock_bus               (lock_bus)
    );

    // scan_mode_scan_out_5
    sec_cntr_scan_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_scan_lock___no_scan___scan_out_5 (
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .test_mode              (test_mode),
        .signal_from_pad        (scan_mode_from_pad),
        .signal_gated           (scan_mode_scan_out_5),
        .lock_bus               (lock_bus)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // GPO observation
    ///////////////////////////////////////////////////////////////////////////////////////////

    // gpo_0_en
    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__gpo_0_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (gpo_0_en)
    );

    // gpo_1_en
    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__gpo_1_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (gpo_1_en)
    );

    // gpo_2_en
    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__gpo_2_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (gpo_2_en)
    );

    // gpo_3_en
    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__gpo_3_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (gpo_3_en)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // PUF Secure Alarm mode
    ///////////////////////////////////////////////////////////////////////////////////////////

    sec_cntr_simple_lock_vect #(
        .G_LOCK_KEY             (G_LOCK_KEY),
        .G_WIDTH                (4)
    ) sec_cntr_simple_lock_vect__puf_secure_dft_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (puf_secure_dft_en)
    );

    generate
        for (i = 0; i < 4; i++) begin
            assign puf_secure_dft[i] = (puf_secure_dft_en[i]) ? C_PUF_LOCK[i] : ~C_PUF_LOCK[i];
        end
    endgenerate


    ///////////////////////////////////////////////////////////////////////////////////////////
    // TPDI bus
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Request
    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__tpdi_lsu_req_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (en_tpdi_lsu_req)
    );

    assign tpdi_lsu_gated_req = (en_tpdi_lsu_req) ? tpdi_lsu_req : 1'b0;

    // Write enable
    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__tpdi_lsu_we_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (en_tpdi_lsu_we)
    );

    assign tpdi_lsu_gated_we = (en_tpdi_lsu_we) ? tpdi_lsu_we : 1'b0;

    // Grant
    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__tpdi_lsu_gnt_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (en_tpdi_lsu_gnt)
    );

    // When we are locked, automatically give grant by the outgoing transfer itself!
    assign tpdi_lsu_gnt = (en_tpdi_lsu_gnt) ? tpdi_lsu_gated_gnt : tpdi_lsu_req;

    // Read valid
    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__tpdi_lsu_rvalid_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (en_tpdi_lsu_rvalid)
    );

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            tpdi_lsu_req_q <= 1'b0;
        end else begin
            tpdi_lsu_req_q <= tpdi_lsu_req;
        end
    end

    // Local loopback by request delayed by a request.
    assign tpdi_lsu_rvalid = (en_tpdi_lsu_rvalid) ? tpdi_lsu_gated_rvalid : tpdi_lsu_req_q;

    // Write data, Address and Rdata
    sec_cntr_simple_lock_vect #(
        .G_LOCK_KEY             (G_LOCK_KEY),
        .G_WIDTH                (32)
    ) sec_cntr_simple_lock_vect__tpdi_lsu_addr_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (en_tpdi_lsu_addr)
    );

    sec_cntr_simple_lock_vect #(
        .G_LOCK_KEY             (G_LOCK_KEY),
        .G_WIDTH                (32)
    ) sec_cntr_simple_lock_vect__tpdi_lsu_rdata_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (en_tpdi_lsu_rdata)
    );

    sec_cntr_simple_lock_vect #(
        .G_LOCK_KEY             (G_LOCK_KEY),
        .G_WIDTH                (32)
    ) sec_cntr_simple_lock_vect__tpdi_lsu_wdata_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (en_tpdi_lsu_wdata)
    );

    generate
        for (i = 0 ; i < 32; i++) begin
            assign tpdi_lsu_gated_addr[i]   = (en_tpdi_lsu_addr[i])  ? tpdi_lsu_addr[i]        : 1'b0;
            assign tpdi_lsu_gated_wdata[i]  = (en_tpdi_lsu_wdata[i]) ? tpdi_lsu_wdata[i]       : 1'b0;
            assign tpdi_lsu_rdata[i]        = (en_tpdi_lsu_rdata[i]) ? tpdi_lsu_gated_rdata[i] : 1'b0;
        end
    endgenerate

    // Byte enable
    sec_cntr_simple_lock_vect #(
        .G_LOCK_KEY             (G_LOCK_KEY),
        .G_WIDTH                (4)
    ) sec_cntr_simple_lock_vect__tpdi_lsu_be_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (en_tpdi_lsu_be)
    );

    generate
        for (i = 0; i < 4; i++) begin
            assign tpdi_lsu_gated_be[i] = (en_tpdi_lsu_be[i]) ? tpdi_lsu_be[i] : 1'b0;
        end
    endgenerate


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Flash test mode signals to Flash macro
    ///////////////////////////////////////////////////////////////////////////////////////////

    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__fss_spi_clk_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (fss_spi_clk_en)
    );

    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__fss_spi_cs_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (fss_spi_cs_en)
    );

    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__fss_spi_sdi_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (fss_spi_sdi_en)
    );

    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__fss_spi_sdo_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (fss_spi_sdo_en)
    );

    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__fss_spi_sdo_flag_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (fss_spi_sdo_flag_en)
    );

    assign fss_spi_clk              = (fss_spi_clk_en)      ? fss_spi_ungated_clk   : 1'b0;
    assign fss_spi_cs               = (fss_spi_cs_en)       ? fss_spi_ungated_cs    : 1'b0;
    assign fss_spi_sdi              = (fss_spi_sdi_en)      ? fss_spi_ungated_sdi   : 1'b0;

    assign fss_spi_ungated_sdo      = (fss_spi_sdo_en)      ? fss_spi_sdo           : 1'b0;
    assign fss_spi_ungated_sdo_flag = (fss_spi_sdo_flag_en) ? fss_spi_sdo_flag      : 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // EXT_CLK gating
    ///////////////////////////////////////////////////////////////////////////////////////////
    sec_cntr_simple_lock #(
        .G_LOCK_KEY             (G_LOCK_KEY)
    ) sec_cntr_simple_lock__ext_clk_en (
        .test_mode              (test_mode),
        .lock_bus               (lock_bus),
        .signal_gated           (sel_ext_clk_en)
    );

    assign sel_ext_clk_gated = (sel_ext_clk_en) ? sel_ext_clk : 1'b0;

endmodule