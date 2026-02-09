/**************************************************************************************************
* FLASH subsystem RAM buffer Controller
*
* Implements:
*   - FSM to control RAM Buffer
*   - Datapath registers for RAM Buffer input
*   - Register for RAM Buffer output data
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_ram_buf_ctrl (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys                 ,
        input  logic            rst                     ,
        input  logic            scan_mode               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // MAIN Controller interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Access bus
        input  logic [31:0]     mctrl_ram_wdata         ,
        input  logic [08:0]     mctrl_ram_addr          ,
        input  logic            mctrl_ram_wr_en         ,
        input  logic            mctrl_ram_req           ,
        output logic            mctrl_ram_done          ,

        // Flush request
        input  logic            do_ram_flush            ,
        output logic            ram_flush_done          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Flash Controller interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]     fctrl_ram_wdata         ,
        input  logic [08:0]     fctrl_ram_addr          ,
        input  logic            fctrl_ram_wr_en         ,
        input  logic            fctrl_ram_req           ,
        output logic            fctrl_ram_done          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // ISAP interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]     isap_ram_wdata          ,
        input  logic [08:0]     isap_ram_addr           ,
        input  logic            isap_ram_wr_en          ,
        input  logic            isap_ram_req            ,
        output logic            isap_ram_gnt            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Common read data output
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]     ram_rdata               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // ECC outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            ram_ecc_sec             ,
        output logic            ram_ecc_ded             ,
        input  logic            ram_ecc_ena             ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interface to RAM Buffer Memory and ECC
        ///////////////////////////////////////////////////////////////////////////////////////////
        // RAM Buffer Memory Datapath
        output logic [31:0]     ram_wdata_32_reg        ,
        input  logic [31:0]     ram_rdata_32_corr       ,
        input  logic [31:0]     ram_rdata_32_bypass     ,

        // RAM Buffer control inputs
        output logic            ram_cs_reg              ,
        output logic            ram_we_reg              ,
        output logic [6:0]      ram_addr_reg            ,

        // ECC "raw output"
        input  logic            ecc_ded_int             ,
        input  logic            ecc_sec_int             ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]     rubbish                 ,
        output logic            bit_flip_err
    );

    // RAM Data output
    logic [31:0]            ram_rdata_32_reg            ;

    // ECC decoder
    logic                   ecc_sec_reg                 ;
    logic                   ecc_ded_reg                 ;

    // MBIST signals
    logic                   tst_clk                     ;
    logic                   tst_cs                      ;
    logic                   tst_we                      ;
    logic [6:0]             tst_addr                    ;
    logic [38:0]            tst_wdata                   ;
    logic [38:0]            tst_rdata                   ;

    // Loop counter
    logic [7:0]             loop_cnt_reg                ;
    logic [7:0]             loop_cnt_val                ;
    logic                   loop_cnt_done               ;
    logic                   loop_cnt_inc                ;
    logic                   loop_cnt_rst                ;

    // Internal signals deriverd form requests (mctrl, cftrl and isap)
    logic                   itf_req                     ;
    logic                   itf_wr_req                  ;
    logic                   mctrl_ram_req_reg           ;
    logic                   fctrl_ram_req_reg           ;
    logic                   isap_ram_req_reg            ;
    logic                   isap_gnt_next               ;

    // FSM output
    logic                   req_set_ram_cfg             ;
    logic                   req_clr_ram_cfg             ;

    logic                   req_cap_rd_data             ;
    logic                   req_op_done                 ;
    logic                   req_set_ram_cfg_flush       ;
    logic                   req_ram_flush_done          ;

    // Bit flip signals
    logic                   bit_flip_err_reg            ;
    logic                   bit_flip_err_set            ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // READ and write RAM
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Encoding generated with:
    // $ ./util/design/sparse-fsm-encode.py -d 4 -m 7 -n 7 \
    //      -s 7887125 --language=sv
    //
    // Hamming distance histogram:
    //
    //  0: --
    //  1: --
    //  2: --
    //  3: --
    //  4: |||||||||||||||||||| (100.00%)
    //  5: --
    //  6: --
    //  7: --
    //
    // Minimum Hamming distance: 4
    // Maximum Hamming distance: 4
    // Minimum Hamming weight: 1
    // Maximum Hamming weight: 5
    //
    typedef enum logic [6:0] {
        S__RAM_IDLE              = 7'b1000110,
        S__RAM_SET_RAM_CFG       = 7'b1011101,
        S__RAM_CAP_RD_DATA       = 7'b1101000,
        S__RAM_READ_FINISH       = 7'b0010000,
        S__RAM_GNT_HIGH          = 7'b0111110,
        S__RAM_FLUSH_SET_CFG     = 7'b1110011,
        S__RAM_FLUSH_CNT_INC     = 7'b0001011
    } t_fsm_ram;

    t_fsm_ram state_ram_reg;
    t_fsm_ram state_ram_next;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Loop counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            loop_cnt_reg        <= '0;
        end else begin
            if (loop_cnt_inc) begin
                loop_cnt_reg    <= loop_cnt_reg + 1'b1;
            end
            if (loop_cnt_rst) begin
                loop_cnt_reg    <= '0;
            end
        end
    end

    assign loop_cnt_done = (loop_cnt_reg >= loop_cnt_val) ? 1'b1 : 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Merge of Requests from MCTRL, FCTRL and ISAP
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign itf_req      = mctrl_ram_req   | fctrl_ram_req    | isap_ram_req;
    assign itf_wr_req   = mctrl_ram_wr_en | fctrl_ram_wr_en  | isap_ram_wr_en;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RAM FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Next state decoder
    always_comb
    begin
        state_ram_next = state_ram_reg;

        case(state_ram_reg)
        S__RAM_IDLE:
            if (itf_req) begin
                state_ram_next  = S__RAM_SET_RAM_CFG;
            end else
            if (do_ram_flush) begin
                state_ram_next  = S__RAM_FLUSH_SET_CFG;
            end

        // read write section
        // Set RAM inputs
        S__RAM_SET_RAM_CFG:
            if (!itf_wr_req) begin
                state_ram_next  = S__RAM_CAP_RD_DATA;
            end else begin
                //
                if (isap_ram_req_reg) begin
                    state_ram_next  = S__RAM_GNT_HIGH;
                end else begin
                    state_ram_next  = S__RAM_IDLE;
                end
            end

        // Capture RAM data to register
        S__RAM_CAP_RD_DATA:
            if (isap_ram_req_reg) begin
                state_ram_next      = S__RAM_GNT_HIGH;
            end else begin
                state_ram_next      = S__RAM_READ_FINISH;
            end

        // Signalize back to MCTRL/FCTRL that read data are available
        S__RAM_READ_FINISH:
            state_ram_next          = S__RAM_IDLE;

        // GNT high for 4 phase handshake
        S__RAM_GNT_HIGH:
            if (!isap_ram_req) begin
                state_ram_next      = S__RAM_IDLE;
            end

        // RAM flush
        // Set outputs
        S__RAM_FLUSH_SET_CFG:
            state_ram_next          = S__RAM_FLUSH_CNT_INC;

        // Loop counter increment
        S__RAM_FLUSH_CNT_INC:
            if (loop_cnt_done) begin
                state_ram_next      = S__RAM_IDLE;
            end else begin
                state_ram_next      = S__RAM_FLUSH_SET_CFG;
            end

        default:
            state_ram_next          = S__RAM_IDLE;
        endcase
    end

    // Output decoder
    always_comb
    begin
        loop_cnt_val                    = 'd127;
        loop_cnt_inc                    = 1'b0;
        loop_cnt_rst                    = 1'b0;
        req_set_ram_cfg                 = 1'b0;
        req_clr_ram_cfg                 = 1'b0;
        req_cap_rd_data                 = 1'b0;
        req_op_done                     = 1'b0;
        req_set_ram_cfg_flush           = 1'b0;
        req_ram_flush_done              = 1'b0;
        bit_flip_err_set                = 1'b0;
        isap_gnt_next                   = 1'b0;

        case(state_ram_reg)

        S__RAM_IDLE:
        begin
            loop_cnt_rst                = 1'b1;
            // Next state S__RAM_SET_RAM_CFG
            if (itf_req) begin
                req_set_ram_cfg         = 1'b1;
            end
            // Next state S__RAM_FLUSH_SET_CFG
            if (do_ram_flush) begin
                req_set_ram_cfg_flush   = 1'b1;
            end
        end

        S__RAM_SET_RAM_CFG:
        begin
            // Write operation -> Can finish right away
            if (itf_wr_req) begin
                req_op_done             = 1'b1;
            end
        end

        S__RAM_CAP_RD_DATA:
        begin
            req_cap_rd_data             = 1'b1;
        end

        S__RAM_READ_FINISH:
        begin
            req_op_done                 = 1'b1;
        end

        S__RAM_GNT_HIGH:
        begin
            isap_gnt_next               = 1'b1;
        end

        // RAM buffer flush
        S__RAM_FLUSH_SET_CFG:
        begin
            // Next state S__RAM_FLUSH_CNT_INC
            req_set_ram_cfg_flush       = 1'b1;
        end

        S__RAM_FLUSH_CNT_INC:
        begin
            loop_cnt_inc                = 1'b1;
            if (loop_cnt_done) begin
                req_ram_flush_done      = 1'b1;
            end
        end

        default:
        begin
            bit_flip_err_set            = 1'b1;
        end

        endcase
    end

    // State register
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            state_ram_reg <= S__RAM_IDLE;
        end else begin
            state_ram_reg <= state_ram_next;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RAM inputs datapath
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            // RAM signals
            ram_cs_reg                  <=  1'b0;
            ram_we_reg                  <=  1'b0;
            ram_addr_reg                <=  7'h0;
            ram_wdata_32_reg            <= 32'h0;
            // Interface req capture
            mctrl_ram_req_reg           <=  1'b0;
            fctrl_ram_req_reg           <=  1'b0;
            isap_ram_req_reg            <=  1'b0;
        end else begin

            // Chip select needs to bew held only one clock cycle so that we don't
            // write the memory multiple times back-to-back. Auto-clear it once it
            // is set.
            if (ram_cs_reg) begin
                ram_cs_reg <= 1'b0;
            end else if (req_set_ram_cfg | req_set_ram_cfg_flush) begin
                ram_cs_reg <= 1'b1;
            end

            // Capture Addres, Write Data and Write Enable
            if (req_set_ram_cfg) begin
                // Main FSM reqest capture
                if (mctrl_ram_req) begin
                    ram_we_reg          <= mctrl_ram_wr_en       ;
                    ram_addr_reg        <= mctrl_ram_addr[8:2]   ;
                    ram_wdata_32_reg    <= mctrl_ram_wdata       ;
                    mctrl_ram_req_reg   <= 1'b1                  ;
                    fctrl_ram_req_reg   <= 1'b0                  ;
                    isap_ram_req_reg    <= 1'b0                  ;
                end else
                // Flash FSM reqest cap
                if (fctrl_ram_req) begin
                    ram_we_reg          <= fctrl_ram_wr_en      ;
                    ram_addr_reg        <= fctrl_ram_addr[8:2]  ;
                    ram_wdata_32_reg    <= fctrl_ram_wdata      ;
                    mctrl_ram_req_reg   <= 1'b0                 ;
                    fctrl_ram_req_reg   <= 1'b1                 ;
                    isap_ram_req_reg    <= 1'b0                 ;
                end else
                // ISAP controller request cap
                if (isap_ram_req) begin
                    ram_we_reg          <= isap_ram_wr_en       ;
                    ram_addr_reg        <= isap_ram_addr[8:2]   ;
                    ram_wdata_32_reg    <= isap_ram_wdata       ;
                    mctrl_ram_req_reg   <= 1'b0                 ;
                    fctrl_ram_req_reg   <= 1'b0                 ;
                    isap_ram_req_reg    <= 1'b1                 ;
                end
            end else
            // Flush ram buffer
            if (req_set_ram_cfg_flush) begin
                ram_we_reg              <= 1'b1                 ;
                ram_addr_reg            <= loop_cnt_reg[6:0]    ;
                ram_wdata_32_reg        <= rubbish              ;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RAM outputs datapath
    ///////////////////////////////////////////////////////////////////////////////////////////////

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            ram_rdata_32_reg            <= 32'h0                ;
            ecc_sec_reg                 <=  1'b0                ;
            ecc_ded_reg                 <=  1'b0                ;
        end else begin
            if (req_cap_rd_data) begin
                // Capture read data (ECC enabled)
                if (ram_ecc_ena) begin
                    ram_rdata_32_reg    <= ram_rdata_32_corr    ;
                    ecc_sec_reg         <= ecc_sec_int          ;
                    ecc_ded_reg         <= ecc_ded_int          ;
                end else begin
                    ram_rdata_32_reg    <= ram_rdata_32_bypass  ;
                    ecc_sec_reg         <= 1'b0                 ;
                    ecc_ded_reg         <= 1'b0                 ;
                end
            end else
            // Clear data and status flag when inactive
            if (loop_cnt_rst) begin
                ram_rdata_32_reg        <= rubbish              ;
                ecc_sec_reg             <= 1'b0                 ;
                ecc_ded_reg             <= 1'b0                 ;
            end
        end
    end

    assign ram_ecc_sec      = ecc_sec_reg                                       ;
    assign ram_ecc_ded      = ecc_ded_reg                                       ;
    assign ram_rdata        = ram_rdata_32_reg                                  ;
    assign fctrl_ram_done   = (req_op_done & fctrl_ram_req_reg) ? 1'b1 : 1'b0   ;
    assign mctrl_ram_done   = (req_op_done & mctrl_ram_req_reg) ? 1'b1 : 1'b0   ;
    assign ram_flush_done   = req_ram_flush_done                                ;

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            isap_ram_gnt <= '0;
        end else begin
            isap_ram_gnt <= isap_gnt_next;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registered bit_flip_error
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            bit_flip_err_reg        <= 1'b0;
        end else begin
            if (bit_flip_err_set) begin
                bit_flip_err_reg    <= 1'b1;
            end
        end
    end

    assign bit_flip_err = bit_flip_err_reg;

endmodule