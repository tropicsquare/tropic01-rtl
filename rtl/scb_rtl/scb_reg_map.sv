/**************************************************************************************************
* Secure Channel Block - Register map wrapper
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module scb_reg_map import scb_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys,
        input  logic            clk_sys_stealed,
        input  logic            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            ahb_hsel,
        input  logic            ahb_hwrite,
        input  logic [15:0]     ahb_haddr,
        input  logic [2:0]      ahb_hsize,
        input  logic [31:0]     ahb_hwdata,
        input  logic [1:0]      ahb_htrans,
        input  logic            ahb_hready,
        output logic            ahb_hready_out,
        output logic [31:0]     ahb_hrdata,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // To register map
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [3:0]      rev_code,

        input  logic            status_opd_set,
        input  logic            status_kberr_hwset,

        output logic [31:0]     nonce,
        input  logic [255:0]    comp_data_out,
        input  logic [255:0]    hsk_hash,
        input  logic [127:0]    tag,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // From register map
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [3:0]      mode_op,
        output logic [3:0]      mode_src,
        output logic [3:0]      mode_dst,
        output logic            mode_cidr,
        output logic            mode_shin,
        output logic            mode_aeiv,
        output logic            mode_aesl,
        output logic            mode_aedr,
        output logic            mode_aeksz,
        output logic            mode_aealg,
        output logic            mode_xval,
        output logic [4:0]      mode_data_size,
        output logic            mode_force_aes_mask,

        output logic [1:0]      command_opexec,

        output logic [7:0]      kbus_params_kslot,
        output logic [7:0]      kbus_params_ktype,
        output logic [7:0]      kbus_params_koff,

        output logic [255:0]    comp_data_in,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interrupt output
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            int_scb,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Other signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            scan_mode,
        output logic            bit_flip_err
    );


    // Command Register
    logic           command_opexec_rst;

    logic [1:0]     h2l_r_command_f_opexec_w;
    logic [1:0]     h2l_r_command_f_noninc_w;
    logic [1:0]     h2l_r_command_f_nonclr_w;

    logic [1:0]     l2h_r_command_f_opexec_r;
    logic [1:0]     l2h_r_command_f_noninc_r;
    logic [1:0]     l2h_r_command_f_nonclr_r;

    logic           status_opd;
    logic           int_en_opden;

    logic           reg_map_clk_en;
    logic           clk_sys_reg_map;
    logic           gclk_en;

    logic           status_opd_set_q;
    logic           status_kberr_hwset_q;

    logic           status_opd_edge;
    logic           status_kberr_hwset_edge;

    logic           nonce_rst;
    logic           nonce_ce;
    logic [31:0]    nonce_d;
    logic [31:0]    nonce_q;
    logic           bit_flip_nonce_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Instance of generated register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    scb_pio scb_pio_inst (
        .uclk                                       (clk_sys),
        .gclk                                       (clk_sys_reg_map),
        .reset                                      (rst),

        .h2l_r_block_id_f_id_code_w                 (P_SCB_REV_CODE),
        .h2l_r_block_id_f_rev_code_w                (rev_code),
        .h2l_r_command_f_opexec_w                   (h2l_r_command_f_opexec_w),
        .h2l_r_command_f_noninc_w                   (h2l_r_command_f_noninc_w),
        .h2l_r_command_f_nonclr_w                   (h2l_r_command_f_nonclr_w),
        .h2l_r_status_f_opd_hwset                   (status_opd_edge),
        .h2l_r_status_f_kberr_hwset                 (status_kberr_hwset_edge),
        .h2l_r_nonce_f_nonce_w                      (nonce),

        .ahb_hwdata                                 (ahb_hwdata),
        .ahb_hsel                                   (ahb_hsel),
        .ahb_hwrite                                 (ahb_hwrite),
        .ahb_haddr                                  (ahb_haddr[7:2]),
        .ahb_hsize                                  (ahb_hsize),
        .ahb_htrans                                 (ahb_htrans),
        .ahb_hready_in                              (ahb_hready),

        .gclk_en                                    (gclk_en),

        .l2h_r_mode_f_op_r                          (mode_op),
        .l2h_r_mode_f_src_r                         (mode_src),
        .l2h_r_mode_f_dst_r                         (mode_dst),
        .l2h_r_mode_f_cidr_r                        (mode_cidr),
        .l2h_r_mode_f_shin_r                        (mode_shin),
        .l2h_r_mode_f_aeiv_r                        (mode_aeiv),
        .l2h_r_mode_f_aesl_r                        (mode_aesl),
        .l2h_r_mode_f_aedr_r                        (mode_aedr),
        .l2h_r_mode_f_aeksz_r                       (mode_aeksz),
        .l2h_r_mode_f_aealg_r                       (mode_aealg),
        .l2h_r_mode_f_xval_r                        (mode_xval),
        .l2h_r_mode_f_data_size_r                   (mode_data_size),
        .l2h_r_mode_f_force_aes_mask_r              (mode_force_aes_mask),
        .l2h_r_command_f_opexec_r                   (l2h_r_command_f_opexec_r),
        .l2h_r_command_f_noninc_r                   (l2h_r_command_f_noninc_r),
        .l2h_r_command_f_nonclr_r                   (l2h_r_command_f_nonclr_r),
        .l2h_r_status_f_opd_r                       (status_opd),
        .l2h_r_status_f_kberr_r                     (),
        .l2h_r_int_en_f_opden_r                     (int_en_opden),
        .l2h_r_kbus_params_f_kslot_r                (kbus_params_kslot),
        .l2h_r_kbus_params_f_ktype_r                (kbus_params_ktype),
        .l2h_r_kbus_params_f_koff_r                 (kbus_params_koff),

        .l2h_r_comp_data_in_0_f_comp_data_in_0_r    (comp_data_in[31:0]),
        .l2h_r_comp_data_in_1_f_comp_data_in_1_r    (comp_data_in[63:32]),
        .l2h_r_comp_data_in_2_f_comp_data_in_2_r    (comp_data_in[95:64]),
        .l2h_r_comp_data_in_3_f_comp_data_in_3_r    (comp_data_in[127:96]),
        .l2h_r_comp_data_in_4_f_comp_data_in_4_r    (comp_data_in[159:128]),
        .l2h_r_comp_data_in_5_f_comp_data_in_5_r    (comp_data_in[191:160]),
        .l2h_r_comp_data_in_6_f_comp_data_in_6_r    (comp_data_in[223:192]),
        .l2h_r_comp_data_in_7_f_comp_data_in_7_r    (comp_data_in[255:224]),

        .h2l_r_comp_data_out_0_f_comp_data_out_0_w  (comp_data_out[31:0]),
        .h2l_r_comp_data_out_1_f_comp_data_out_1_w  (comp_data_out[63:32]),
        .h2l_r_comp_data_out_2_f_comp_data_out_2_w  (comp_data_out[95:64]),
        .h2l_r_comp_data_out_3_f_comp_data_out_3_w  (comp_data_out[127:96]),
        .h2l_r_comp_data_out_4_f_comp_data_out_4_w  (comp_data_out[159:128]),
        .h2l_r_comp_data_out_5_f_comp_data_out_5_w  (comp_data_out[191:160]),
        .h2l_r_comp_data_out_6_f_comp_data_out_6_w  (comp_data_out[223:192]),
        .h2l_r_comp_data_out_7_f_comp_data_out_7_w  (comp_data_out[255:224]),

        .h2l_r_hsk_hash_0_f_hsk_hash_0_w            (hsk_hash[31:0]),
        .h2l_r_hsk_hash_1_f_hsk_hash_1_w            (hsk_hash[63:32]),
        .h2l_r_hsk_hash_2_f_hsk_hash_2_w            (hsk_hash[95:64]),
        .h2l_r_hsk_hash_3_f_hsk_hash_3_w            (hsk_hash[127:96]),
        .h2l_r_hsk_hash_4_f_hsk_hash_4_w            (hsk_hash[159:128]),
        .h2l_r_hsk_hash_5_f_hsk_hash_5_w            (hsk_hash[191:160]),
        .h2l_r_hsk_hash_6_f_hsk_hash_6_w            (hsk_hash[223:192]),
        .h2l_r_hsk_hash_7_f_hsk_hash_7_w            (hsk_hash[255:224]),

        .h2l_r_tag_0_f_tag_0_w                      (tag[31:0]),
        .h2l_r_tag_1_f_tag_1_w                      (tag[63:32]),
        .h2l_r_tag_2_f_tag_2_w                      (tag[95:64]),
        .h2l_r_tag_3_f_tag_3_w                      (tag[127:96]),

        .ahb_hready                                 (ahb_hready_out),
        .ahb_hrdata                                 (ahb_hrdata)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register map clock-gate
    ///////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_inst (
        .clk_in         (clk_sys),
        .clk_en         (reg_map_clk_en),
        .tst_en         (scan_mode),

        .clk_out        (clk_sys_reg_map)
    );

    // Register map generator does not handle R/W registers from HW side. It does not enable
    // clock when "register_r" != "register_w" (auto-gate). Thus clock must be enabled by hand
    // upon change of R/W register from HW side.
    assign reg_map_clk_en = gclk_en |
                            (l2h_r_command_f_noninc_r == P_COMPL_ACTIVE) |
                            (l2h_r_command_f_nonclr_r == P_COMPL_ACTIVE) |
                            command_opexec_rst;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Edge detection on status_opd_set. status_opd_set is driven by FSM on stealed clock.
    // Due to this, it might be active for many cycles. When it sets STATUS[OPD], EAHBM may
    // read and clear the STATUS[OPD] in between. SCB shall not duplicitly set the STATUS[OPD]!
    // To satisfy this requirement, edge detection is implemented on status_opd_set.
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            status_opd_set_q <= '0;
            status_kberr_hwset_q <= '0;
        end else begin
            status_opd_set_q <= status_opd_set;
            status_kberr_hwset_q <= status_kberr_hwset;
        end
    end

    // Use neg-edge to be sure that clock steal elapses and DST register is updated!
    assign status_opd_edge = (!status_opd_set) & (status_opd_set_q);
    assign status_kberr_hwset_edge = (!status_kberr_hwset) & (status_kberr_hwset_q);


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // COMMAND[OPEXEC] clearing
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // COMMAND[OPEXEC] needs crossing to stealed clock domain

    // Reset the value written to COMMAND[OPEXEC] field when the command is taken
    // over by the stealed domain.
    assign h2l_r_command_f_opexec_w =
            (command_opexec_rst) ? P_COMPL_INACTIVE : l2h_r_command_f_opexec_r;

    // Reset the COMMAND register once the command is taken over to stealed domain
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            command_opexec_rst <= 1'b0;
        end else begin
            if (l2h_r_command_f_opexec_r == P_COMPL_ACTIVE) begin
                command_opexec_rst <= 1'b1;
            end else begin
                command_opexec_rst <= 1'b0;
            end
        end;
    end

    assign command_opexec = l2h_r_command_f_opexec_r;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // COMMAND[NONINC] and COMMAND[NONCLR] handling
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign h2l_r_command_f_noninc_w =
        (l2h_r_command_f_noninc_r == P_COMPL_ACTIVE) ? P_COMPL_INACTIVE : l2h_r_command_f_noninc_r;

    assign h2l_r_command_f_nonclr_w =
        (l2h_r_command_f_nonclr_r == P_COMPL_ACTIVE) ? P_COMPL_INACTIVE : l2h_r_command_f_nonclr_r;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bit flip error detection
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign bit_flip_err = (l2h_r_command_f_noninc_r == 2'b11) |
                          (l2h_r_command_f_noninc_r == 2'b00) |
                          (l2h_r_command_f_nonclr_r == 2'b11) |
                          (l2h_r_command_f_nonclr_r == 2'b00) |
                          (l2h_r_command_f_opexec_r == 2'b11) |
                          (l2h_r_command_f_opexec_r == 2'b00) |
                          bit_flip_nonce_q;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Secure Channel Session Nonce
    ///////////////////////////////////////////////////////////////////////////////////////////////

    rst_reg #(
        .G_RST_VALUE    (1'b1)
    ) rst_reg_inst (
        .rst            (rst),
        .clk            (clk_sys),

        .tst_en         (scan_mode),

        .d              (l2h_r_command_f_nonclr_r == P_COMPL_ACTIVE),
        .q              (nonce_rst)
    );

    tr_maj_edet_reg_ce_vect #(
        .G_RESET_VALUE  (32'h0),
        .G_WIDTH        (32)
    ) tr_maj_edet_reg_ce_vect_nonce_inst (
        .clk            (clk_sys),
        .rst            (nonce_rst),
        .clk_en         (nonce_ce),

        .data_in        (nonce_d),
        .data_out       (nonce),
        .err_out        (bit_flip_nonce_q)
    );

    assign nonce_ce = (l2h_r_command_f_noninc_r == P_COMPL_ACTIVE) ? 1'b1 : 1'b0;

    assign nonce_d = nonce + 1;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt generation
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign int_scb = int_en_opden & status_opd;

endmodule

