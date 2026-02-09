/**************************************************************************************************
* ISAP Datapath - Routing
*
* Implements routing of data sources to destinations:
*   - RAM data output to ISAP Core Data in
*   - ISAP Core data output to RAM data input
*   - Scratchpad registers for Tag and Nonce
*
* Implements following storage elements:
*   - 128 bit Register for ISAP Key - Loaded via KBUS
*   - 128 bit Scratchpad - Holds Nonce for ISAP operation and TAG from RAM Buffer for comparison
*   - 32  bit Scratchpad - Holds outputs from RAM Buffer.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_isap_datapath_routing import ts_isap_k_128_pkg::*; import fss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys_stealed         ,
        input  logic            rst                     ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Configuration from register map
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [127:0]    isap_nonce              ,
        input  logic [7:0]      key_cfg_ktype           ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status signals from/to Main Controller
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [9:0]      slot_index              ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals from FSS ISAP Controller
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  t_isap_rctrl     rctrl                   ,
        input  logic            kbus_req_set            ,
        input  logic            kbus_req_clr            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Connection to ISAP core
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [15:0]     isap_data_in            ,
        output logic [127:0]    isap_key_in             ,

        output logic [127:0]    scratchpad_128          ,

        input  logic [15:0]     isap_data_out           ,
        input  logic [127:0]    isap_tag_out            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Connection to RAM Buffer
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]     isap_ram_wdata          ,
        input  logic [31:0]     ram_rdata               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // K-BUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]     kbus_wdata              ,
        input  logic [31:0]     kbus_rdata              ,
        output logic [3:0]      kbus_opcode             ,
        output logic [7:0]      kbus_type               ,
        output logic [7:0]      kbus_slot               ,
        output logic [7:0]      kbus_offset             ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // R-BUS master interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]     rbus_rdata
    );

    logic [15:0]    isap_data_in_before_pad             ;

    logic [7:0]     isap_padding_l                      ;
    logic [7:0]     isap_padding_h                      ;

    logic [127:0]   scratchpad_128_d                    ;
    logic [127:0]   scratchpad_128_q                    ;
    logic [31:0]    scratchpad_128_muxed                ;
    logic [127:0]   scratchpad_128_d_word_overwrite     ;

    logic [31:0]    scratchpad_32_d                     ;
    logic [31:0]    scratchpad_32_q                     ;

    logic [127:0]   isap_key_d                          ;
    logic [127:0]   isap_key_q                          ;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ISAP Data input datapath
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Select what is sent to ISAP: RAM or RBUS
    always_comb
    begin
        case (rctrl.isap_data_in_sel)
        C_ISAP_DATA_IN_SEL_SCR_32_LOW:  isap_data_in_before_pad = scratchpad_32_q [15: 0];
        C_ISAP_DATA_IN_SEL_SCR_32_HIGH: isap_data_in_before_pad = scratchpad_32_q [31:16];
        C_ISAP_DATA_IN_SEL_RBUS_LOW:    isap_data_in_before_pad = rbus_rdata      [15: 0];
        default:                        isap_data_in_before_pad = 'X;
        endcase;
    end

    // Padding of ISAP
    always_comb
    begin
        case (rctrl.isap_pad_sel_l)
        C_ISAP_PAD_SEL_NONE:            isap_data_in[7:0] = isap_data_in_before_pad[7:0];
        C_ISAP_PAD_SEL_ONE:             isap_data_in[7:0] = 8'h80;
        C_ISAP_PAD_SEL_ZEROES:          isap_data_in[7:0] = 8'h00;
        default:                        isap_data_in[7:0] = 'X;
        endcase;
    end

    always_comb
    begin
        case (rctrl.isap_pad_sel_h)
        C_ISAP_PAD_SEL_NONE:            isap_data_in[15:8] = isap_data_in_before_pad[15:8];
        C_ISAP_PAD_SEL_ONE:             isap_data_in[15:8] = 8'h80;
        C_ISAP_PAD_SEL_ZEROES:          isap_data_in[15:8] = 8'h00;
        default:                        isap_data_in[15:8] = 'X;
        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // 128 bit Scratchpad register
    //  - Store nonce from register map (Needs to be written to RAM after encrypt)
    //  - Store nonce,tag from RAM      (Needs to be read from RAM before decrypt)
    //  - Store tag from ISAP           (Needs to be writen to RAM after encrypt)
    ///////////////////////////////////////////////////////////////////////////////////////////////

    always_comb
    begin
        scratchpad_128_d_word_overwrite = scratchpad_128_q;
        scratchpad_128_d_word_overwrite[rctrl.scratchpad_128_d_index * 32 +: 32] = ram_rdata;
    end

    always_comb
    begin
        case (rctrl.scratchpad_128_d_sel)
        C_SCRATCHPAD_128_SEL_RAM_RDATA: scratchpad_128_d = scratchpad_128_d_word_overwrite;
        C_SCRATCHPAD_128_SEL_NONCE:     scratchpad_128_d = isap_nonce;
        C_SCRATCHPAD_128_SEL_TAG:       scratchpad_128_d = isap_tag_out;
        default:                        scratchpad_128_d = 'X;
        endcase;
    end

    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            scratchpad_128_q <= '0;
        end else begin
            if (rctrl.scratchpad_128_ce) begin
                scratchpad_128_q <= scratchpad_128_d;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RAM Data input selection
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // 32 bit Scratchpad register -> For read-modify-write operations over a RAM Buffer
    always_comb
    begin
        case (rctrl.scratchpad_32_sel)
        C_SCRATCHPAD_32_SEL_RAM_RDATA:          scratchpad_32_d[31:16] = ram_rdata[31:16];
        C_SCRATCHPAD_32_SEL_ISAP_DATA_OUT:      scratchpad_32_d[31:16] = isap_data_out;
        default:                                scratchpad_32_d[31:16] = 'X;
        endcase;
    end

    always_comb
    begin
        case (rctrl.scratchpad_32_sel)
        C_SCRATCHPAD_32_SEL_RAM_RDATA:          scratchpad_32_d[15:0] = ram_rdata[15:0];
        C_SCRATCHPAD_32_SEL_ISAP_DATA_OUT:      scratchpad_32_d[15:0] = isap_data_out;
        default:                                scratchpad_32_d[15:0] = 'X;
        endcase;
    end

    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            scratchpad_32_q <= '0;
        end else begin
            if (rctrl.scratchpad_32_ce[0]) begin
                scratchpad_32_q[7:0] <= scratchpad_32_d[7:0];
            end
            if (rctrl.scratchpad_32_ce[1]) begin
                scratchpad_32_q[15:8] <= scratchpad_32_d[15:8];
            end
            if (rctrl.scratchpad_32_ce[2]) begin
                scratchpad_32_q[23:16] <= scratchpad_32_d[23:16];
            end
            if (rctrl.scratchpad_32_ce[3]) begin
                scratchpad_32_q[31:24] <= scratchpad_32_d[31:24];
            end
        end
    end

    // Select which part of 128 bit scratchpad will be connected to RAM Data input
    assign scratchpad_128_muxed = scratchpad_128_q[rctrl.scratchpad_128_q_index * 32 +: 32];

    // Input data selection for RAM input data
    always_comb
    begin
        case (rctrl.isap_ram_wdata_h_sel)
        C_ISAP_RAM_WDATA_SEL_ISAP_OUT:          isap_ram_wdata[31:16] = isap_data_out;
        C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_32:     isap_ram_wdata[31:16] = scratchpad_32_q[31:16];
        C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_128:    isap_ram_wdata[31:16] = scratchpad_128_muxed[31:16];
        default:                                isap_ram_wdata[31:16] = 'X;
        endcase;
    end

    always_comb
    begin
        case (rctrl.isap_ram_wdata_l_sel)
        C_ISAP_RAM_WDATA_SEL_ISAP_OUT:          isap_ram_wdata[15:0] = isap_data_out;
        C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_32:     isap_ram_wdata[15:0] = scratchpad_32_q[15:0];
        C_ISAP_RAM_WDATA_SEL_SCRATCHPAD_128:    isap_ram_wdata[15:0] = scratchpad_128_muxed[15:0];
        default:                                isap_ram_wdata[15:0] = 'X;
        endcase;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Tag and Nonce propagation
    //
    // Input tag for ISAP core always comes from 128 bit Scratchpad. It is placed there by
    // controller when being read from RAM Buffer. This is for tag comparison inside ISAP core
    // at the end of ISAP_MAC phase of Decryption!
    //
    // Input Nonce is read either from Config registers (for encryption) or from RAM Buffer
    // (for decryption). We buffer it in scratchpad for calculation and feed to ISAP Core.
    //
    // Nonce is needed for whole computation by ISAP core.
    // Tag is needed only after ISAP_MAC to check combinatorially that "tag_ok" matches.
    // Thus these are not needed at the same time, so we re-use single scratchpad register!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign scratchpad_128 = scratchpad_128_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // KBUS handling
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Key register loaded from KBUS
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            isap_key_q <= '0;
        end else begin
            if (rctrl.isap_key_ce) begin
                isap_key_q <= {kbus_rdata, isap_key_q[127:32]};
            end
        end
    end

    assign isap_key_in = isap_key_q;

    // NO KBUS writes, only reads
    assign kbus_wdata = '0;

    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            kbus_opcode      <= '0;
            kbus_type        <= '0;
            kbus_slot        <= '0;
            kbus_offset      <= '0;
        end else begin
            if (kbus_req_set) begin
                kbus_opcode  <= C_KBUS_OPCODE_READ;
                kbus_type    <= key_cfg_ktype;
                kbus_slot    <= slot_index[7:0];
                kbus_offset  <= rctrl.kbus_offset_d;
            end else if (kbus_req_clr) begin
                kbus_opcode  <= '0;
                kbus_type    <= '0;
                kbus_slot    <= '0;
                kbus_offset  <= '0;
            end
        end
    end

endmodule