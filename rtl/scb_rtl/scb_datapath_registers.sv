/**************************************************************************************************
* Secure Channel Block - Datapath regsiters
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module scb_datapath_registers import scb_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys_stealed,
        input  logic                    rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        // From Memory registers
        input  logic                    mode_aesl,
        input  logic                    mode_aeiv,
        input  logic [31:0]             nonce,

        // From controller
        input  logic [2:0]              sel_src,
        input  logic                    sel_xor,
        input  logic                    sel_xor_val,
        input  logic                    sel_ra_shift_ci,
        input  logic                    sel_rb_kbus,
        input  logic [2:0]              sel_rc_in,
        input  logic                    sel_key_src,

        input  logic                    hsk_hash_ce,
        input  logic                    k_mask_ce,
        input  logic                    k_cmd_ce,
        input  logic                    k_res_ce,
        input  logic                    ra_ce,
        input  logic                    rb_ce,
        input  logic                    rc_ce,
        input  logic                    rd_ce,
        input  logic                    re_ce,
        input  logic                    comp_data_out_ce,
        input  logic                    aes_gcm_iv_ce,

        input  logic                    ci_wdata_set,
        input  logic                    ci_wdata_clr,

        input  logic [3:0]              cnt,

        input  logic                    aes_gcm_op_type,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        ///////////////////////////////////////////////////////////////////////////////////////////
        // From/to register map
        input  logic [255:0]            comp_data_in,
        output logic [255:0]            comp_data_out,
        output logic [255:0]            hsk_hash,

        // From/to outside buses
        input  logic [31:0]             rbus_data,
        input  logic [31:0]             kbus_rdata,
        output logic [31:0]             kbus_wdata,
        input  logic [31:0]             ci_rdata,
        output logic [31:0]             ci_wdata,

        // From/to crypto cores
        input  logic [255:0]            sha_256_hash_val,
        input  logic [3:0][3:0][7:0]    aes_gcm_text_out,

        // To crypto-cores
        output logic [3:0][3:0][7:0]    aes_gcm_text_in,
        output logic [95:0]             aes_gcm_iv,
        output logic [7:0][31:0]        aes_gcm_key[2],
        output logic [511:0]            sha_256_message,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Remaining signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    scan_mode,
        output logic                    bit_flip_err,
        input  logic [31:0]             rubbish
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registers
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // AES Keys
    logic [255:0]       k_cmd_q;
    logic [255:0]       k_res_q;
    logic [255:0]       k_mask_q;
    logic [255:0]       aes_gcm_key_selected;
    logic [127:0]       aes_gcm_text_in_bigend;
    logic [127:0]       aes_gcm_text_out_bigend;

    // Registers
    // 255:248 - Byte 0
    // ...
    // 7:0     - Byte 31
    logic [255:0]       ra_q;
    logic [255:0]       rb_q;
    logic [255:0]       rc_q;
    logic [255:0]       rd_q;
    logic [255:0]       re_q;

    logic [255:0]       ra_d;
    logic [255:0]       rb_d;
    logic [255:0]       rc_d;
    logic [255:0]       rd_d;
    logic [255:0]       re_d;

    // Handshake Hash
    logic [255:0]       hsk_hash_q;

    // Computation output
    logic [255:0]       comp_data_out_q;

    logic [31:0]        ci_wdata_d;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Intermediate data signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [255:0]       src_selected;
    logic [255:0]       src_xored;
    logic [255:0]       xor_data;

    logic [255:0]       comp_data_in_bigend;
    logic [31:0]        ci_data_bigend;
    logic [31:0]        kbus_data_bigend;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Other control/status signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic               bit_flip_sel_rc_in;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Implementation
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////



    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Source selector
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (sel_src)
        P_SRC_RA:           src_selected = ra_q;
        P_SRC_RB:           src_selected = rb_q;
        P_SRC_RC:           src_selected = rc_q;
        P_SRC_RD:           src_selected = rd_q;
        P_SRC_RE:           src_selected = re_q;
        P_SRC_HSK_HASH:     src_selected = hsk_hash_q;
        // Nonce is LSB first ordered!
        P_SRC_NONCE:        src_selected = {nonce[7:0],
                                            nonce[15:8],
                                            nonce[23:16],
                                            nonce[31:24],
                                            224'h0};
        //P_SRC_COMP_DATA_IN:
        default:            src_selected = comp_data_in_bigend;

        endcase;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Select XOR data source
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign xor_data = (sel_xor_val) ? k_mask_q : comp_data_in_bigend;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // XOR source with COMP_DATA_IN
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        if (sel_xor) begin
            src_xored = src_selected ^ xor_data;
        end else begin
            src_xored = src_selected;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Handshake Hash
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            hsk_hash_q <= '0;
        end else begin
            if (hsk_hash_ce)
                hsk_hash_q <= src_xored;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keys for AES-GCM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            k_cmd_q <= '0;
            k_res_q <= '0;
            k_mask_q <= '0;
        end else begin

            if (k_mask_ce) begin
                // Shift in Random data from RBUS
                k_mask_q <= {k_mask_q[223:0], rbus_data[7:0],   rbus_data[15:8],
                                              rbus_data[23:16], rbus_data[31:24] };
            end

            if (k_cmd_ce) begin
                k_cmd_q <= src_xored;
            end

            if (k_res_ce) begin
                k_res_q <= src_xored;
            end

        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Temporary registers
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // First 16 bytes of RA can be destination of data from Command Interface
    // Shift in from mid of RA, assumes always multiple of 4 CI transfers!
    // Last 16 bytes of RA stay intact in such case
    assign ra_d = (sel_ra_shift_ci) ? {ra_q[223:128], ci_data_bigend, ra_q[127:0]} : src_xored;

    // RB can be destination of key read from KBUSs
    // Shift in from bottom, assumes always multiple of 8 CI transfers!
    assign rb_d = (sel_rb_kbus) ? {rb_q[223:0], kbus_data_bigend} : src_xored;

    // RC can be result of SHA or AES-GCM
    always_comb
    begin
        bit_flip_sel_rc_in = 1'b0;

        case (sel_rc_in)
        P_RC_D_SEL_SHA_OUT:     rc_d = sha_256_hash_val;
        P_RC_D_SEL_AES_GCM_OUT: rc_d = {aes_gcm_text_out_bigend, rc_q[127:0]};
        P_RC_D_SEL_SRC:         rc_d = src_xored;
        default:
        begin
            bit_flip_sel_rc_in = 1'b1;
            rc_d = 'X;
        end
        endcase;
    end

    // RD and RE have no special functionality
    assign rd_d = src_xored;
    assign re_d = src_xored;

    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            ra_q <= '0;
            rb_q <= '0;
            rc_q <= '0;
            rd_q <= '0;
            re_q <= '0;
        end else begin
            if (ra_ce)
                ra_q <= ra_d;
            if (rb_ce)
                rb_q <= rb_d;
            if (rc_ce)
                rc_q <= rc_d;
            if (rd_ce)
                rd_q <= rd_d;
            if (re_ce)
                re_q <= re_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Computation output
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            comp_data_out_q <= '0;
        end else begin
            if (comp_data_out_ce)
                comp_data_out_q <= src_xored;
        end
    end


    assign bit_flip_err = bit_flip_sel_rc_in;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // KBUS and CI
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Write on KBUS not supported by SCB
    assign kbus_wdata = '0;

    // RC is converted to little endian here!
    assign ci_wdata_d = {rc_q[224 - cnt * 32 +: 8],
                         rc_q[232 - cnt * 32 +: 8],
                         rc_q[240 - cnt * 32 +: 8],
                         rc_q[248 - cnt * 32 +: 8]};

    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            ci_wdata <= '0;
        end else begin
            if (ci_wdata_set) begin
                ci_wdata <= ci_wdata_d;
            end else if (ci_wdata_clr) begin
                ci_wdata <= rubbish;
            end
        end
    end;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AES-GCM Key and data selection
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // aes_gcm_op_type == 0 -> MODE[AEDR] == 1 -> Encrypt L3 Result
    // aes_gcm_op_type == 1 -> MODE[AEDR] == 0 -> Decrypt L3 Command
    // The value is cached upon invocation of OP_AES_AI
    assign aes_gcm_key_selected = (sel_key_src) ? rd_q :
                                  (aes_gcm_op_type) ? k_cmd_q : k_res_q;

    // MODE[AESL] == 1 -> AES-GCM gets RA[16:31]
    // MODE[AESL] == 0 -> AES-GCM gets RA[0:15]
    assign aes_gcm_text_in_bigend = (mode_aesl) ? ra_q[127:0] : ra_q[255:128];


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AES-GCM Initialization vector
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Double buffer loaded upon AES-GCM init. AES-GCM core needs to have the IV stable
    // permantently!

    // MODE[AEIV] == 1  -> Select Nonce.
    // MODE[AEIV] == 0  -> Select RA[0:11] bytes
    // RA has first byte of string on 255:248. AES-GCM has IV input little endian
    // (first byte is on 7:0 -> Swap needed)

    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            aes_gcm_iv <= '0;
        end else begin
            if (aes_gcm_iv_ce) begin
                aes_gcm_iv <= (mode_aeiv) ? {64'h0, nonce} : {<<8{ra_q[255:160]}};
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // IO connections / Endianity swaps
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Register map
    assign comp_data_in_bigend  = {<<8{comp_data_in}};
    assign ci_data_bigend       = {<<8{ci_rdata}};
    assign kbus_data_bigend     = {<<8{kbus_rdata}};
    assign comp_data_out        = {<<8{comp_data_out_q}};
    assign hsk_hash             = {<<8{hsk_hash_q}};

    // AES Inputs
    genvar i,j;
    generate
        for (i=0; i<4; i++) begin : gen_aes_data_x
            for (j=0; j<4; j++) begin : gen_aes_data_y

                // We need to swap endianity, since AES-GCM core text_in/out are little endian.
                assign aes_gcm_text_in[i][j] = aes_gcm_text_in_bigend[(120 - i * 32 - j * 8) +: 8];
                assign aes_gcm_text_out_bigend[(120 - i * 32 - j * 8) +: 8] = aes_gcm_text_out[i][j];

            end
        end

        for (i=0; i<8; i++) begin
            // AES-GCM Key has endianity swapped
            assign aes_gcm_key[0][i] = {<<8{aes_gcm_key_selected[(224 - 32 * i) +: 32]}};
            assign aes_gcm_key[1][i] = {<<8{k_mask_q[(224 - 32 * i) +: 32]}};
        end

    endgenerate;

    // SHA Inputs
    assign sha_256_message = {ra_q, rb_q};

endmodule

