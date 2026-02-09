/**************************************************************************************************
* FLASH Main controller FSM - controls fctrl and ram buffer based on requests from AHB/DMIs
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_mctrl_fsm import fss_pkg::*; import ts_isap_k_128_pkg::*; #(

        // Number of DMI interfaces
        parameter int                           G_NUM_DMIS
    )(
        /////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        /////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys                 ,
        input  logic            rst_mctrl               ,

        // Persisent configuration
        input  logic            config_drr_en           ,
        input  logic [2:0]      config_page             ,
        input  logic [127:0]    rm_prog_mask            ,

        // Status
        output logic            status_mctrl_idle       ,

        /////////////////////////////////////////////////////////////////////////////////
        // FW <-> MCTRL
        /////////////////////////////////////////////////////////////////////////////////

        // AHB
        input  logic            ahb_req                 ,
        input  logic [31:0]     ahb_wdata               ,
        input  logic [ 4:0]     ahb_opcode              ,
        input  logic [18:0]     ahb_addr                ,
        input  logic            ahb_auth                ,

        output logic            ahb_done                ,
        output logic [31:0]     ahb_rdata               ,

        // DMI
        input  logic            dmi_mctrl_req           ,
        input  logic [31:0]     dmi_mctrl_wdata         ,
        input  logic [ 4:0]     dmi_mctrl_opcode        ,
        input  logic [31:0]     dmi_mctrl_addr          ,
        input  logic            dmi_mctrl_auth          ,

        output logic            dmi_mctrl_done          ,
        output logic [31:0]     dmi_mctrl_rdata         ,
        output logic            dmi_mctrl_error         ,

        // Register map
        input  logic            rm_req                  ,
        input  logic [31:0]     rm_wdata                ,
        input  logic [ 4:0]     rm_opcode               ,
        input  logic [18:0]     rm_addr                 ,
        input  logic            rm_auth                 ,

        output logic            rm_done                 ,
        output logic            rm_erase_verf_err       ,
        output logic            rm_decrypt_err          ,
        output logic            rm_encrypt_err          ,

        input  logic [$clog2(G_NUM_DMIS)-1:0]  dmi_index,

        output logic            auth_err_hwset          ,

        /////////////////////////////////////////////////////////////////////////////////
        // MCTRL <-> FCTRL
        /////////////////////////////////////////////////////////////////////////////////

        output logic [1:0]      do_trim                 ,
        output logic [1:0]      do_prog                 ,
        output logic [1:0]      do_read                 ,
        output logic [1:0]      do_erase                ,
        output logic [1:0]      do_verf_erase           ,

        input  logic [1:0]      fctrl_done              ,
        input  logic            fctrl_verif_err         ,

        // Metadata
        output t_erase_kind     fl_erase_kind           ,
        output t_src_kind       fl_read_src             ,
        output t_src_kind       fl_prog_src             ,
        output logic [127:0]    fl_prog_mask            ,
        output logic [31:0]     fl_wdata                ,
        output logic [18:0]     fl_address              ,
        input  logic [31:0]     fl_rdata                ,

        // Configuration replaced by MCTRL
        output logic [2:0]      fl_page_sel             ,

        input  logic            fl_ecc_ded_hwset        ,

        /////////////////////////////////////////////////////////////////////////////////
        // MCTRL <-> RAM BUF
        /////////////////////////////////////////////////////////////////////////////////
        output logic [31:0]     mctrl_ram_wdata         ,
        output logic [08:0]     mctrl_ram_addr          ,
        output logic            mctrl_ram_wr_en         ,
        output logic            mctrl_ram_req           ,
        input  logic [31:0]     mctrl_ram_rdata         ,
        input  logic            mctrl_ram_done          ,

        output logic            do_ram_flush            ,
        input  logic            ram_flush_done          ,

        input  logic            ram_ecc_ded_hwset       ,

        /////////////////////////////////////////////////////////////////////////////////
        // MCTRL <-> ISAP
        /////////////////////////////////////////////////////////////////////////////////

        output logic            encrypt_req             ,
        output logic            decrypt_req             ,

        input  logic            isap_gnt                ,
        input  logic [7:0]      enc_dec_ok              ,

        // Metadata
        output logic [15:0]     text_len                ,
        output logic [9:0]      slot_index              ,

        /////////////////////////////////////////////////////////////////////////////////
        // Others
        /////////////////////////////////////////////////////////////////////////////////

        output logic            bit_flip_err
    );

    //Encrypt/decrypt
    logic                            prog_enc_dmi_reg           ;
    logic                            prog_enc_rm_reg            ;
    logic                            read_dec_dmi_reg           ;
    logic                            read_dec_rm_reg            ;

    logic                            prog_enc_int               ;
    logic                            read_dec_int               ;

    logic                            data_mux_ahb_reg           ;
    logic                            data_mux_rm_reg            ;
    logic                            data_mux_dmi_reg           ;

    logic                            enc_error_reg              ;
    logic                            dec_error_reg              ;

    logic                            enc_len_error_reg          ;
    logic                            dec_len_error_reg          ;

    logic [127:0]                    prog_mask_dmi_reg          ;
    logic [127:0]                    prog_mask_dmi_nxt          ;
    logic                            prog_mask_dmi_ce           ;
    logic [15:0]                     text_len_reg               ;

    logic [ 8:0]                     ram_addr_mux               ;
    logic [31:0]                     ram_wdata_mux              ;
    logic [31:0]                     ahb_rdata_mux              ;

    //FSM output signals
    logic                            state_ce                   ;

    logic                            mctrl_idle_state           ;
    logic                            ahb_use_ram_data           ;
    logic                            ahb_use_flash_data         ;
    logic                            ahb_op_done                ;
    logic                            ram_req                    ;
    logic                            ram_we                     ;
    logic [ 8:0]                     ram_addr                   ;
    logic [31:0]                     ram_wdata_fsm              ;
    logic                            ram_wdata_src_fsm          ;

    logic                            ram_content_reg_update     ;
    logic                            dmi_verify_erase_result_cap;
    logic                            do_ram_flush_fsm           ;
    logic                            prog_mask_update           ;
    logic                            prog_mask_clr              ;
    logic                            dmi_done_int               ;
    logic                            dmi_error_int              ;

    logic                            status_cap                 ;
    logic                            prog_enc_dmi_cap           ;
    logic                            prog_enc_rm_cap            ;
    logic                            read_dec_dmi_cap           ;
    logic                            read_dec_rm_cap            ;

    logic                            isap_req_enc               ;
    logic                            isap_req_dec               ;

    //RM_done
    logic                            rm_done_fsm                ;
    logic                            rm_erase_verf_err_int      ;

    //Select the appropiate address and other signals (FLASH)
    logic                            data_mux_ahb_cap           ;
    logic                            data_mux_rm_cap            ;
    logic                            data_mux_dmi_cap           ;

    logic                            enc_error_cap              ;
    logic                            dec_error_cap              ;

    logic                            enc_len_error_cap          ;
    logic                            dec_len_error_cap          ;

    logic                            text_len_cap               ;

    //fctrl ram/register prog/read
    t_src_kind                       flash_src                  ;
    logic [1:0]                      flash_do_read              ;
    logic [1:0]                      flash_do_verf_erase        ;
    logic [1:0]                      flash_do_prog              ;
    logic [1:0]                      flash_do_erase             ;
    logic [1:0]                      flash_do_trim              ;
    t_erase_kind                     flash_erase_kind           ;
    logic [18:0]                     flash_addr                 ;
    logic                            flash_addr_src_fsm         ;

    //mux signals
    logic [127:0]                    flash_prog_mask_mux        ;
    logic [18:0]                     flash_addr_mux             ;
    logic [2:0]                      flash_page_sel_mux         ;

    //Ram sector content (Auth)
    logic [9:0]                      ram_content_addr_reg       ;
    logic                            ram_content_addr_val_reg   ;

    //Ram ownership register
    logic [G_NUM_DMIS:0]             ram_ownership_next         ;
    logic [G_NUM_DMIS:0]             ram_ownership_reg          ;
    logic [G_NUM_DMIS-1:0]           dmi_index_nxt              ;
    logic                            ram_ownership_val_reg      ;

    logic                            ram_ownership_set          ;

    logic                            bit_flip_err_int           ;

    //ECC DED error signals
    //FLASH
    logic                            fl_ecc_ded_reg             ;
    logic                            fl_ecc_ded_clr             ;
    //RAM
    logic                            ram_ecc_ded_reg            ;
    logic                            ram_ecc_ded_clr            ;



    // Encoding generated with:
    // source $TS_REPO_ROOT/scripts/gen_sparse_fsm_enc_mctrl.sh

    // Hamming distance histogram:
    //
    //  0: --
    //  1: --
    //  2: --
    //  3: --
    //  4: |||||||||||||||||||| (52.96%)
    //  5: --
    //  6: ||||||||||||| (35.96%)
    //  7: --
    //  8: |||| (11.08%)
    //  9: --
    // 10: --
    //
    // Minimum Hamming distance: 4
    // Maximum Hamming distance: 8
    // Minimum Hamming weight: 2
    // Maximum Hamming weight: 8
    //



    typedef enum logic [9:0] {
        S__MCTRL_STARTUP                = 10'b0100000001,
        S__MCTRL_IDLE                   = 10'b1011011111,
        S__AHB_RAM_OP                   = 10'b1000010101,
        S__AHB_FLASH_RD                 = 10'b1000100000,
        S__AHB_FLASH_WR                 = 10'b0011010010,
        S__AHB_RM_NO_AUTH               = 10'b0100111000,
        S__DMI_RAM_CONTENT_CHECK        = 10'b1111100010,
        S__DMI_RD_F2RAM                 = 10'b1010001010,
        S__DMI_RD_RAM                   = 10'b1110100101,
        S__DMI_WR_RAM_FLUSH             = 10'b1100101110,
        S__DMI_WR_RAM_WR                = 10'b1110010000,
        S__DMI_PROG_FLASH_PROG          = 10'b0011101110,
        S__DMI_ERASE_VERF_ERASE         = 10'b1101110111,
        S__DMI_RBUFF_FLUSH              = 10'b0011001001,
        S__DMI_DONE                     = 10'b0110111111,
        S__RM_WAIT_FOR_FLASH            = 10'b0101001111,
        S__RM_PROG_FROM_RAM             = 10'b1001111100,
        S__RM_READ_FL_STATUS            = 10'b0001100011,
        S__RM_READ_FL2RAM               = 10'b0000011011,
        S__RM_READ_LEN                  = 10'b0000000110,
        S__RM_ISAP_OP_REQ               = 10'b1010111001,
        S__RM_ISAP_WAIT_ISAP_GNT_LOW    = 10'b1101011010,
        S__RM_ISAP_ERR_RAM_FLUSH        = 10'b0010011100,
        S__RM_WRITE_STS_LEN             = 10'b1111001100,
        S__RM_PROG_CIPHER_TEXT          = 10'b0111010101,
        S__RM_HCK_READ_DATA             = 10'b0000101101,
        S__RM_HCK_RAM_FLUSH             = 10'b1101101001,
        S__RM_SEC_REF_ERASE             = 10'b1010110110,
        S__RM_SEC_REF_PROG              = 10'b0101100100

    } t_fsm_mctrl;

    t_fsm_mctrl state_mctrl_reg;
    t_fsm_mctrl state_mctrl_next;


    /////////////////////////////////////////////////////////////////////////////////
    // FSM state register
    /////////////////////////////////////////////////////////////////////////////////

    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            state_mctrl_reg         <= S__MCTRL_STARTUP;
        end else begin
            if (state_ce) begin
                state_mctrl_reg     <= state_mctrl_next;
            end
        end
    end

    /////////////////////////////////////////////////////////////////////////////////
    // FSM next state case decode
    /////////////////////////////////////////////////////////////////////////////////
    always_comb begin
        //Default statement
        state_mctrl_next                            = state_mctrl_reg;

        case(state_mctrl_reg)

            S__MCTRL_STARTUP:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end

            S__MCTRL_IDLE:
            begin
                //IF statement used intentionally to enforce the priorities
                if (ahb_req && ahb_auth) begin
                    //Check RAM buffer ownership
                    if ((ram_ownership_next != ram_ownership_reg) && ram_ownership_val_reg) begin
                        //If owned by another interface FLUSH and try again
                        state_mctrl_next            = S__MCTRL_STARTUP;
                    end else begin
                        case(ahb_opcode)
                            C_AHB_RD_FLASH:
                            begin
                                if (config_drr_en) begin
                                    state_mctrl_next= S__AHB_FLASH_RD;
                                end else begin
                                    state_mctrl_next= S__AHB_FLASH_WR;
                                end
                            end
                            C_AHB_WR_FLASH:
                                state_mctrl_next    = S__AHB_FLASH_WR;
                            C_AHB_RD_RAM:
                                state_mctrl_next    = S__AHB_RAM_OP;
                            C_AHB_WR_RAM:
                                state_mctrl_next    = S__AHB_RAM_OP;
                            //C_AHB_NONE default statement
                            default:
                                state_mctrl_next    = state_mctrl_reg;
                        endcase
                        end
                end else
                if (rm_req && rm_auth) begin
                    //Check RAM buffer ownership
                    if ((ram_ownership_next != ram_ownership_reg) && ram_ownership_val_reg) begin
                        //If owned by another interface FLUSH and try again
                        state_mctrl_next            = S__MCTRL_STARTUP;
                    end else begin
                        case(rm_opcode)
                            C_RM_PROG_ONE:
                                state_mctrl_next    = S__RM_WAIT_FOR_FLASH;
                            C_RM_PROG_FROM_RAM:
                                state_mctrl_next    = S__RM_PROG_FROM_RAM;
                            C_RM_RD2RAM:
                                state_mctrl_next    = S__RM_WAIT_FOR_FLASH;
                            C_RM_FLUSH_RAM:
                                state_mctrl_next    = S__RM_HCK_RAM_FLUSH;  //State reuse (last step of HCK)
                            C_RM_TRIM:
                                state_mctrl_next    = S__RM_WAIT_FOR_FLASH;
                            C_RM_ERASE_SECTOR:
                                state_mctrl_next    = S__RM_WAIT_FOR_FLASH;
                            C_RM_ERASE_BLOCK:
                                state_mctrl_next    = S__RM_WAIT_FOR_FLASH;
                            C_RM_ERASE_CHIP:
                                state_mctrl_next    = S__RM_WAIT_FOR_FLASH;
                            C_RM_VERIF_ERASE:
                                state_mctrl_next    = S__RM_WAIT_FOR_FLASH;
                            C_RM_ENC_PROG:
                                state_mctrl_next    = S__RM_READ_FL_STATUS;
                            C_RM_DEC_RD:
                                state_mctrl_next    = S__RM_READ_FL_STATUS;
                            C_RM_H_CHECK:
                                state_mctrl_next    = S__RM_HCK_READ_DATA;
                            C_RM_SEC_REF:
                                state_mctrl_next    = S__RM_HCK_READ_DATA;
                            //C_RM_NONE:
                            default:
                                state_mctrl_next    = state_mctrl_reg;
                        endcase
                    end
                end else
                if (dmi_mctrl_req && dmi_mctrl_auth) begin
                    case(dmi_mctrl_opcode)
                        C_DMI_WRITE:
                            state_mctrl_next    = S__DMI_RAM_CONTENT_CHECK;
                        C_DMI_RD:
                            state_mctrl_next    = S__DMI_RAM_CONTENT_CHECK;
                        C_DMI_RD_ENC:
                            state_mctrl_next    = S__DMI_RAM_CONTENT_CHECK;
                        C_DMI_PROG:
                            state_mctrl_next    = S__DMI_RAM_CONTENT_CHECK;
                        C_DMI_PROG_ENC:
                            state_mctrl_next    = S__DMI_RAM_CONTENT_CHECK;
                        C_DMI_ERASE:
                            state_mctrl_next    = S__DMI_ERASE_VERF_ERASE;
                        C_DMI_VERF_ERASRE:
                            state_mctrl_next    = S__DMI_ERASE_VERF_ERASE;
                        C_DMI_FLUSH_RAM:
                            state_mctrl_next    = S__DMI_RBUFF_FLUSH;
                        //C_DMI_NONE
                        default:
                            state_mctrl_next    = state_mctrl_reg;
                    endcase
                end else
                //DMI unathorized access
                if (dmi_mctrl_req && !dmi_mctrl_auth) begin
                    state_mctrl_next                = S__DMI_DONE;
                end else
                //AHB or RM unauthorized access (FLASH and RM access only)
                if ((rm_req && !rm_auth) || (ahb_req && !ahb_auth)) begin
                    state_mctrl_next                = S__AHB_RM_NO_AUTH;
                end
            end

            /////////////////////////////////////////////////////////////////////////////
            // AHB req related states
            /////////////////////////////////////////////////////////////////////////////
            S__AHB_RAM_OP:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end

            S__AHB_FLASH_RD:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end

            S__AHB_FLASH_WR:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end

            S__AHB_RM_NO_AUTH:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end
            /////////////////////////////////////////////////////////////////////////////
            // Register map requests
            /////////////////////////////////////////////////////////////////////////////
            S__RM_WAIT_FOR_FLASH:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end

            S__RM_PROG_FROM_RAM:
            begin
                state_mctrl_next                    = S__RM_HCK_RAM_FLUSH;
            end

            // Encrypt/decrypt
            S__RM_READ_FL_STATUS:
            begin
                //Error response
                if (enc_error_cap || dec_error_cap) begin
                    state_mctrl_next                = S__RM_ISAP_ERR_RAM_FLUSH;
                end else
                //Normal response
                if (prog_enc_rm_reg) begin
                    state_mctrl_next                = S__RM_READ_LEN;
                end else
                if (prog_enc_dmi_reg) begin
                    state_mctrl_next                = S__RM_ISAP_OP_REQ;
                end else begin
                    state_mctrl_next                = S__RM_READ_FL2RAM;
                end
            end

            S__RM_READ_LEN:
            begin
                state_mctrl_next                    = S__RM_ISAP_OP_REQ;
            end

            S__RM_READ_FL2RAM:
            begin
                state_mctrl_next                    = S__RM_READ_LEN;
            end

            S__RM_ISAP_OP_REQ:
            begin
                state_mctrl_next                    = S__RM_ISAP_WAIT_ISAP_GNT_LOW;
            end

            S__RM_ISAP_WAIT_ISAP_GNT_LOW:
            begin
                // Decrypt/encrypt error:
                //   - Encrypt or decrypt error (KBUS Error or Tag error)
                //   - ECC Error on FCTRL or RAM Buffer
                if (enc_error_reg  || dec_error_reg ||
                    fl_ecc_ded_reg || ram_ecc_ded_reg) begin
                    state_mctrl_next                = S__RM_ISAP_ERR_RAM_FLUSH;
                end else
                //Encrypt requests
                if (prog_enc_int) begin
                    state_mctrl_next                = S__RM_WRITE_STS_LEN;
                end else begin
                    //Request DEC form DMI
                    if (read_dec_dmi_reg) begin
                        state_mctrl_next            = S__DMI_RD_RAM;
                    //Request DEC from RM
                    end else begin
                        state_mctrl_next            = S__MCTRL_IDLE;
                    end
                end
            end

            // ENC/DEC respose to error within FSS (RAM FLUSH)
            S__RM_ISAP_ERR_RAM_FLUSH:
            begin
                //DMI error response
                if (prog_enc_dmi_reg || read_dec_dmi_reg) begin
                    state_mctrl_next                = S__DMI_DONE;
                end else begin
                    state_mctrl_next                = S__MCTRL_IDLE;
                end
            end

            S__RM_WRITE_STS_LEN:
            begin
                state_mctrl_next                    = S__RM_PROG_CIPHER_TEXT;
            end

            S__RM_PROG_CIPHER_TEXT:
            begin
                //DO RAM buffer flush for DMI
                if (prog_enc_dmi_reg) begin
                    state_mctrl_next                = S__DMI_RBUFF_FLUSH;
                end else
                //DO RAM buffer flush for RM
                if (prog_enc_rm_reg) begin
                    state_mctrl_next                = S__RM_HCK_RAM_FLUSH;
                end
            end

            S__RM_HCK_READ_DATA:
            begin
                if (rm_opcode == C_RM_H_CHECK) begin
                    state_mctrl_next                = S__RM_HCK_RAM_FLUSH;
                end else begin
                    state_mctrl_next                = S__RM_SEC_REF_ERASE;
                end
            end

            S__RM_HCK_RAM_FLUSH:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end

            S__RM_SEC_REF_ERASE:
            begin
                state_mctrl_next                    = S__RM_SEC_REF_PROG;
            end

            S__RM_SEC_REF_PROG:
            begin
                state_mctrl_next                    = S__RM_HCK_RAM_FLUSH;
            end


            /////////////////////////////////////////////////////////////////////////////
            // DMI states
            /////////////////////////////////////////////////////////////////////////////

            S__DMI_RAM_CONTENT_CHECK:
            begin
                //RAM buffer contains data from addressed sector
                if (ram_content_addr_reg == dmi_mctrl_addr[18:9] && ram_content_addr_val_reg) begin
                    case(dmi_mctrl_opcode)
                        C_DMI_WRITE:
                            state_mctrl_next        = S__DMI_WR_RAM_WR;
                        C_DMI_RD:
                            state_mctrl_next        = S__DMI_RD_RAM;
                        C_DMI_RD_ENC:
                            state_mctrl_next        = S__DMI_RD_RAM;
                        C_DMI_PROG:
                            state_mctrl_next        = S__DMI_PROG_FLASH_PROG;
                        C_DMI_PROG_ENC:
                            state_mctrl_next        = S__RM_READ_FL_STATUS;
                        default:
                            state_mctrl_next        = S__DMI_DONE;
                    endcase
                end else begin
                //RAM buffer does not contain data from addressed sector
                    case(dmi_mctrl_opcode)
                        C_DMI_WRITE:
                            state_mctrl_next        = S__DMI_WR_RAM_FLUSH;
                        C_DMI_RD:
                            state_mctrl_next        = S__DMI_RD_F2RAM;
                        C_DMI_RD_ENC:
                            state_mctrl_next        = S__RM_READ_FL_STATUS;
                        C_DMI_PROG:
                            state_mctrl_next        = S__DMI_DONE;
                        C_DMI_PROG_ENC:
                            state_mctrl_next        = S__DMI_DONE;
                        default:
                            state_mctrl_next        = S__DMI_DONE;
                    endcase
                end
            end

            //Read data form FLASH
            S__DMI_RD_F2RAM:
            begin
                //Ecc Error on FLASH
                if (fl_ecc_ded_reg) begin
                    state_mctrl_next                = S__DMI_DONE;
                end else begin
                    state_mctrl_next                = S__DMI_RD_RAM;
                end
            end

            S__DMI_RD_RAM:
            begin
                //ECC error on RAM buffer
                if (ram_ecc_ded_reg) begin
                    state_mctrl_next                = S__DMI_DONE;
                end else begin
                    state_mctrl_next                = S__MCTRL_IDLE;
                end
            end

            //Write data to ram
            S__DMI_WR_RAM_FLUSH:
            begin
                state_mctrl_next                    = S__DMI_WR_RAM_WR;
            end

            S__DMI_WR_RAM_WR:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end

            //Program the FLASH With data form RAM buffer
            S__DMI_PROG_FLASH_PROG:
            begin
                state_mctrl_next                    = S__DMI_RBUFF_FLUSH;
            end

            S__DMI_RBUFF_FLUSH:
            begin
                //ECC error in case of reading RAM when programming FLASH
                if (ram_ecc_ded_reg) begin
                    state_mctrl_next                = S__DMI_DONE;
                end else begin
                    state_mctrl_next                = S__MCTRL_IDLE;
                end
            end

            S__DMI_ERASE_VERF_ERASE:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end

            //DMI Error exit state
            S__DMI_DONE:
            begin
                state_mctrl_next                    = S__MCTRL_IDLE;
            end

            default:
                state_mctrl_next                    = S__MCTRL_STARTUP;
        endcase
    end

    /////////////////////////////////////////////////////////////////////////////////////
    // Ouptut decoder
    /////////////////////////////////////////////////////////////////////////////////////

    always_comb begin
        //Default states
        //Next state clock enable
        state_ce                                    = 1'b0;

        mctrl_idle_state                            = 1'b0;
        ahb_use_ram_data                            = 1'b0;
        ahb_use_flash_data                          = 1'b0;
        ahb_op_done                                 = 1'b0;
        ram_req                                     = 1'b0;
        ram_we                                      = 1'b0;
        ram_addr                                    = 9'h0;
        ram_wdata_fsm                               = 32'h0;
        ram_wdata_src_fsm                           = 1'b0;

        ram_content_reg_update                      = 1'b0;
        ram_ownership_set                           = 1'b0;
        dmi_verify_erase_result_cap                 = 1'b0;
        do_ram_flush_fsm                            = 1'b0;
        prog_mask_update                            = 1'b0;
        prog_mask_clr                               = 1'b0;
        dmi_done_int                                = 1'b0;
        dmi_error_int                               = 1'b0;

        status_cap                                  = 1'b0;
        prog_enc_dmi_cap                            = 1'b0;
        prog_enc_rm_cap                             = 1'b0;
        read_dec_dmi_cap                            = 1'b0;
        read_dec_rm_cap                             = 1'b0;
        isap_req_enc                                = 1'b0;
        isap_req_dec                                = 1'b0;

        //RM_done
        rm_done_fsm                                 = 1'b0;
        auth_err_hwset                              = 1'b0;
        rm_erase_verf_err_int                       = 1'b0;

        //Select the appropiate address and other signals (FLASH)
        data_mux_ahb_cap                            = 1'b0;
        data_mux_rm_cap                             = 1'b0;
        data_mux_dmi_cap                            = 1'b0;

        enc_error_cap                               = 1'b0;
        dec_error_cap                               = 1'b0;

        enc_len_error_cap                           = 1'b0;
        dec_len_error_cap                           = 1'b0;

        text_len_cap                                = 1'b0;

        //fctrl ram/register prog/read
        flash_src                                   = C_SRC_FROM_TO_RAM;
        flash_do_read                               = C_CMD_LO;
        flash_do_verf_erase                         = C_CMD_LO;
        flash_do_prog                               = C_CMD_LO;
        flash_do_erase                              = C_CMD_LO;
        flash_do_trim                               = C_CMD_LO;
        flash_erase_kind                            = C_ERASE_SECTOR;
        flash_addr                                  = 'h0;
        flash_addr_src_fsm                          = 1'b0;

        bit_flip_err_int                            = 1'b0;

        //ECC error
        fl_ecc_ded_clr                              = 1'b0;
        ram_ecc_ded_clr                             = 1'b0;

        case(state_mctrl_reg)

        S__MCTRL_STARTUP:
        begin
            // RAM FLUSH req
            do_ram_flush_fsm                        = 1'b1;
            //Next state clock enable
            if(ram_flush_done) begin
                state_ce                            = 1'b1;
                prog_mask_clr                       = 1'b1;
            end
        end

        S__MCTRL_IDLE:
        begin
            //MCTRL idle
            mctrl_idle_state                        = 1'b1;

            //Next state decode
            if (ahb_req || rm_req || dmi_mctrl_req ) begin
                state_ce                            = 1'b1;
            end

            //Encrypt prog request is captured
            //Register map (AHB)
            if (rm_req && rm_auth && (rm_opcode  == C_RM_ENC_PROG)) begin
                prog_enc_rm_cap                     = 1'b1;
            end
            //DMI
            if (dmi_mctrl_req && dmi_mctrl_auth && (dmi_mctrl_opcode == C_DMI_PROG_ENC)) begin
                prog_enc_dmi_cap                    = 1'b1;
            end

            //Decrypt request is captured
            //Register map (AHB)
            if (rm_req && rm_auth && (rm_opcode  == C_RM_DEC_RD)) begin
                read_dec_rm_cap                     = 1'b1;
            end
            //DMI
            if (dmi_mctrl_req && dmi_mctrl_auth && (dmi_mctrl_opcode == C_DMI_RD_ENC)) begin
                read_dec_dmi_cap                    = 1'b1;
            end

            //Address mux selector capture
            if (ahb_req && ahb_auth) begin
                data_mux_ahb_cap                    = 1'b1;
            end else
            if (rm_req && rm_auth) begin
                data_mux_rm_cap                     = 1'b1;
            end else
            if (dmi_mctrl_req && dmi_mctrl_auth) begin
                data_mux_dmi_cap                    = 1'b1;
            end

        end

        ////////////////////////////////////////////////////////////////////////////
        // AHB ops
        ////////////////////////////////////////////////////////////////////////////

        S__AHB_RAM_OP:
        begin
            ram_req                                 = 1'b1;
            ahb_use_ram_data                        = 1'b1;
            ram_ownership_set                       = 1'b1;
            if (ahb_opcode == C_AHB_RD_RAM) begin
                ram_we                              = 1'b0;
            end else begin
                ram_we                              = 1'b1;
            end

            //Next state clock enable
            if (mctrl_ram_done) begin
                state_ce                            = 1'b1;
                ahb_op_done                         = 1'b1;
            end
        end

        S__AHB_FLASH_RD:
        begin
            flash_do_read                           = C_CMD_HI;
            flash_src                               = C_SRC_FROM_TO_REG;
            ahb_use_flash_data                      = 1'b1;
            ram_ownership_set                       = 1'b1;
            //Next state clock enable
            if (fctrl_done  == C_CMD_HI) begin
                state_ce                            = 1'b1;
                ahb_op_done                         = 1'b1;
            end
        end

        S__AHB_FLASH_WR:
        begin
            ahb_op_done                             = 1'b1;
            //Next state clock enable
            state_ce                                = 1'b1;
        end

        S__AHB_RM_NO_AUTH:
        begin
            state_ce                                = 1'b1;
            auth_err_hwset                          = 1'b1;
            //Register map
            if (rm_req) begin
                rm_done_fsm                         = 1'b1;
            end else begin
            //AHB interface
                ahb_op_done                         = 1'b1;
            end
        end

        ////////////////////////////////////////////////////////////////////////////
        // DMI Operations
        ////////////////////////////////////////////////////////////////////////////

        S__DMI_RAM_CONTENT_CHECK:
        begin
            state_ce                                = 1'b1;
        end

        S__DMI_RD_F2RAM:
        begin
            ram_ownership_set                       = 1'b1;
            flash_do_read                           = C_CMD_HI;
            // Next state clock enable
            if (fctrl_done  == C_CMD_HI) begin
                state_ce                            = 1'b1;
                //Update addr of sector in ram
                ram_content_reg_update              = 1'b1;
                prog_mask_clr                       = 1'b1;
            end
        end

        S__DMI_RD_RAM:
        begin
            ram_ownership_set                       = 1'b1;
            ram_req                                 = 1'b1;
            // Next state clock enable
            if (mctrl_ram_done) begin
                state_ce                            = 1'b1;
                //Capture Rdata for dmi
                dmi_done_int                        = 1'b1;
            end
        end

        S__DMI_WR_RAM_FLUSH:
        begin
            do_ram_flush_fsm                        = 1'b1;
            // Next state clock enable
            if (ram_flush_done) begin
                state_ce                            = 1'b1;
                prog_mask_clr                       = 1'b1;
            end
        end

        S__DMI_WR_RAM_WR:
        begin
            ram_req                                 = 1'b1;
            ram_we                                  = 1'b1;
            ram_ownership_set                       = 1'b1;
            if (mctrl_ram_done) begin
                // Next state clock enable
                state_ce                            = 1'b1;
                prog_mask_update                    = 1'b1;
                dmi_done_int                        = 1'b1;
                // Update the address for which ram buffer chaches the data
                ram_content_reg_update              = 1'b1;
            end
        end

        S__DMI_PROG_FLASH_PROG:
        begin
            flash_do_prog                           = 1'b1;
            ram_ownership_set                       = 1'b1;
            // Prog from ram is a default
            // Next state clock enable
            if (fctrl_done  == C_CMD_HI) begin
                state_ce                            = 1'b1;
                //dmi_done_int is set in next state (S__DMI_RBUFF_FLUSH)
            end
        end

        S__DMI_ERASE_VERF_ERASE:
        begin
            if (dmi_mctrl_opcode == C_DMI_ERASE) begin
                flash_do_erase                      = C_CMD_HI;
            end else begin
                flash_do_verf_erase                 = C_CMD_HI;
            end
            // Next state clock enable
            if (fctrl_done == C_CMD_HI) begin
                state_ce                            = 1'b1;
                dmi_done_int                        = 1'b1;
                //Error in case of unsuccessfull operation
                if (dmi_mctrl_opcode == C_DMI_VERF_ERASRE && fctrl_verif_err) begin
                    dmi_error_int                   = 1'b1;
                end else
                    rm_erase_verf_err_int           = 1'b1;
            end
        end

        S__DMI_RBUFF_FLUSH:
        begin
            //Request the flush on ram buffer
            do_ram_flush_fsm                        = 1'b1;
            // Next state clock enable
            if (ram_flush_done) begin
                state_ce                            = 1'b1;
                dmi_done_int                        = 1'b1;
                prog_mask_clr                       = 1'b1;
            end
        end

        //Used in situations when error response needs to be transmitted
        S__DMI_DONE:
        begin
            dmi_done_int                            = 1'b1;
            dmi_error_int                           = 1'b1;
            ram_ecc_ded_clr                         = 1'b1;
            fl_ecc_ded_clr                          = 1'b1;
            prog_mask_clr                           = 1'b1;
            state_ce                                = 1'b1;
        end

        ////////////////////////////////////////////////////////////////////////////
        // RM part
        ////////////////////////////////////////////////////////////////////////////

        S__RM_WAIT_FOR_FLASH:
        begin
            case(rm_opcode)
                C_RM_PROG_ONE:
                begin
                    flash_do_prog                   = C_CMD_HI;
                    flash_src                       = C_SRC_FROM_TO_REG;
                end
                C_RM_RD2RAM:
                begin
                    flash_do_read                   = C_CMD_HI;
                    ram_content_reg_update          = 1'b1;
                    ram_ownership_set               = 1'b1;
                    //Default source is RAM
                end
                C_RM_TRIM:
                begin
                    flash_do_trim                   = C_CMD_HI;
                end
                C_RM_ERASE_SECTOR:
                begin
                    flash_do_erase                  = C_CMD_HI;
                    //flash_erase_kind default (sector)
                end
                C_RM_ERASE_BLOCK:
                begin
                    flash_do_erase                  = C_CMD_HI;
                    flash_erase_kind                = C_ERASE_BLOCK;
                end
                C_RM_ERASE_CHIP:
                begin
                    flash_do_erase                  = C_CMD_HI;
                    flash_erase_kind                = C_ERASE_CHIP;
                end
                C_RM_VERIF_ERASE:
                begin
                    flash_do_verf_erase             = C_CMD_HI;
                end
                C_RM_FLUSH_RAM:
                begin
                    do_ram_flush_fsm                = 1'b1;
                end
                C_RM_ENC_PROG:
                begin
                    //Go to next state immediately
                    state_ce                        = 1'b1;
                    ram_ownership_set               = 1'b1;
                end
                C_RM_DEC_RD:
                begin
                    //Go to next state immediately
                    state_ce                        = 1'b1;
                    ram_ownership_set               = 1'b1;
                end
                C_RM_H_CHECK:
                begin
                    //Go to next state immediately
                    state_ce                        = 1'b1;
                end
                C_RM_SEC_REF:
                begin
                    //Go to next state immediately
                    state_ce                        = 1'b1;
                end
            endcase
            if (fctrl_done == C_CMD_HI || ram_flush_done) begin
                state_ce                            = 1'b1;
                rm_done_fsm                         = 1'b1;
                if (fctrl_verif_err) begin
                    rm_erase_verf_err_int           = 1'b1;
                end
            end
        end

        S__RM_PROG_FROM_RAM:
        begin
            flash_do_prog                   = C_CMD_HI;
            ram_ownership_set               = 1'b1;
            //Default source is RAM
            if (fctrl_done == C_CMD_HI) begin
                state_ce                    = 1'b1;
            end
        end

        S__RM_READ_FL_STATUS:
        begin
            //Read sector status
            flash_do_read                           = C_CMD_HI;
            flash_addr_src_fsm                      = 1'b1;
            flash_src                               = C_SRC_FROM_TO_REG;

            //Address source (DMI/Register map)
            if (rm_req && rm_auth) begin
                flash_addr                          = {rm_addr  [18:9],C_FENC_STATUS_LEN};
            end else
            if (dmi_mctrl_req && dmi_mctrl_auth) begin
                flash_addr                          = {dmi_mctrl_addr [18:9],C_FENC_STATUS_LEN};
            end

            //Transition to next state
            if (fctrl_done == C_CMD_HI) begin
                state_ce                            = 1'b1;
                //Error capture
                //Encrypt
                if (prog_enc_int && fl_rdata[31:24] != C_SECT_STATUS_FREE ) begin
                    enc_error_cap                   = 1'b1;
                end else
                //Decrypt
                if (read_dec_int && fl_rdata[31:24] != C_SECT_STATUS_FULL) begin
                    dec_error_cap                   = 1'b1;
                end
            end
        end

        S__RM_READ_LEN:
        begin
            ram_req                                 = 1'b1;
            //Read is beeing issued as a default value
            ram_addr                                = C_FENC_STATUS_LEN;
            ram_wdata_src_fsm                       = 1'b1;

            //Transition to next state
            if (mctrl_ram_done) begin
                state_ce                            = 1'b1;
                text_len_cap                        = 1'b1;
                // Error state if text len exceeds the predefined maximum text len
                //  \/ = next state for text_len_reg
                if (mctrl_ram_rdata[15:0] >= C_MAX_ISAP_TEXT_LEN) begin
                    //Encryption len error
                    if (prog_enc_int) begin
                        enc_len_error_cap           = 1'b1;
                    end
                    // Decryption len error
                    if (read_dec_int) begin
                        dec_len_error_cap           = 1'b1;
                    end
                end
            end
        end

        S__RM_READ_FL2RAM:
        begin
            flash_do_read                           = C_CMD_HI;
            // Next state clock enable
            if (fctrl_done  == C_CMD_HI) begin
                state_ce                            = 1'b1;
                //Update addr of sector in ram
                ram_content_reg_update              = 1'b1;
            end
        end

        S__RM_ISAP_OP_REQ:
        begin
            //request the operation
            if (prog_enc_int) begin
                isap_req_enc                        = 1'b1;
            end
            if (read_dec_int) begin
                isap_req_dec                        = 1'b1;
            end
            //Next state clock enable
            if (isap_gnt) begin
                state_ce                            = 1'b1;
                //TAG error/kbus error decode
                if ((read_dec_int) && enc_dec_ok == C_ISAP_TAG_INVALID) begin
                    dec_error_cap                   = 1'b1;
                end
                //KBUS error encode reported as invalid tag
                if ((prog_enc_int) && enc_dec_ok == C_ISAP_TAG_INVALID) begin
                    enc_error_cap                   = 1'b1;
                end
            end
        end

        S__RM_ISAP_WAIT_ISAP_GNT_LOW:
        begin
            //wait for isap_gnt to go low for next state
            if(isap_gnt) begin
                state_ce                            = 1'b1;
                //RM done if DEC requested from RM and no error
                if (~(enc_error_reg  || dec_error_reg ||
                      fl_ecc_ded_reg || ram_ecc_ded_reg ) && read_dec_rm_reg) begin
                    rm_done_fsm                     = 1'b1;
                end
            end
        end

        S__RM_ISAP_ERR_RAM_FLUSH:
        begin
            do_ram_flush_fsm                        = 1'b1;
            //Next state clock enable
            if(ram_flush_done) begin
                state_ce                            = 1'b1;
                //Done for RM
                if (prog_enc_rm_reg || read_dec_rm_reg) begin
                    rm_done_fsm                         = 1'b1;
                end
            end
        end

        S__RM_WRITE_STS_LEN:
        begin
            ram_req                                 = 1'b1;
            ram_we                                  = 1'b1;
            ram_addr                                = C_FENC_STATUS_LEN;
            ram_wdata_src_fsm                       = 1'b1;
            ram_wdata_fsm                           = {C_SECT_STATUS_FULL, 8'hff, text_len_reg};

            //Next state clock enable
            if(mctrl_ram_done) begin
                state_ce                            = 1'b1;
            end
        end

        S__RM_PROG_CIPHER_TEXT:
        begin
            flash_do_prog                           = C_CMD_HI;
            //Prog from ram is the default value

            //Next state clock enable
            if (fctrl_done == C_CMD_HI) begin
                state_ce                            = 1'b1;
                //dmi_done_int (encode) or rm_done_fsm (encode) are set after RAM BUFF FLUSH
            end
        end

        S__RM_HCK_READ_DATA:
        begin
            flash_do_read                           = C_CMD_HI;
            //Next state clock enable
            if (fctrl_done == C_CMD_HI) begin
                state_ce                            = 1'b1;
            end
        end

        S__RM_HCK_RAM_FLUSH:
        begin
            // RAM FLUSH req
            do_ram_flush_fsm                        = 1'b1;
            //Next state clock enable
            if(ram_flush_done) begin
                state_ce                            = 1'b1;
                //Last state of HCK/SEC refresh
                rm_done_fsm                         = 1'b1;
            end
        end

        S__RM_SEC_REF_ERASE:
        begin
            flash_do_erase                          = C_CMD_HI;
            //Sector is default value for erase
            if (fctrl_done == C_CMD_HI) begin
                state_ce                            = 1'b1;
            end
        end

        S__RM_SEC_REF_PROG:
        begin
            flash_do_prog                           = C_CMD_HI;
            //Next state clock enable
            if (fctrl_done == C_CMD_HI) begin
                state_ce                            = 1'b1;
            end
        end

        default:
        begin
            state_ce                                = 1'b1;
            bit_flip_err_int                        = 1'b1;
        end
        endcase
    end

    assign read_dec_int     =   read_dec_dmi_reg || read_dec_rm_reg;
    assign prog_enc_int     =   prog_enc_dmi_reg || prog_enc_rm_reg;
    ////////////////////////////////////////////////////////////////////////////////
    // FF processes
    ////////////////////////////////////////////////////////////////////////////////

    // Decrypt read req/ encrypted program request
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            prog_enc_dmi_reg                        <= 1'b0;
            prog_enc_rm_reg                         <= 1'b0;
            read_dec_dmi_reg                        <= 1'b0;
            read_dec_rm_reg                         <= 1'b0;
        end else begin
            if (prog_enc_dmi_cap) begin
                prog_enc_dmi_reg                    <= 1'b1;
                prog_enc_rm_reg                     <= 1'b0;
                read_dec_dmi_reg                    <= 1'b0;
                read_dec_rm_reg                     <= 1'b0;
            end else
            if (prog_enc_rm_cap) begin
                prog_enc_dmi_reg                    <= 1'b0;
                prog_enc_rm_reg                     <= 1'b1;
                read_dec_dmi_reg                    <= 1'b0;
                read_dec_rm_reg                     <= 1'b0;
            end else
            if (read_dec_dmi_cap) begin
                prog_enc_dmi_reg                    <= 1'b0;
                prog_enc_rm_reg                     <= 1'b0;
                read_dec_dmi_reg                    <= 1'b1;
                read_dec_rm_reg                     <= 1'b0;
            end else
            if (read_dec_rm_cap) begin
                prog_enc_dmi_reg                    <= 1'b0;
                prog_enc_rm_reg                     <= 1'b0;
                read_dec_dmi_reg                    <= 1'b0;
                read_dec_rm_reg                     <= 1'b1;
            end
        end
    end

    // Prog mask capture (DMI only)
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            prog_mask_dmi_reg                       <= 127'h0;
        end else begin
            if (prog_mask_dmi_ce) begin
                prog_mask_dmi_reg                   <= prog_mask_dmi_nxt;
            end
        end
    end

    assign prog_mask_dmi_ce                         = prog_mask_update | prog_mask_clr;

    always_comb begin
        // Prog mask accumulation
        if (prog_mask_update) begin
            prog_mask_dmi_nxt                       = (1'b1 << dmi_mctrl_addr[8:2]) | prog_mask_dmi_reg;
        end else begin
        // default
            prog_mask_dmi_nxt                       = 'h0;
        end
    end

    //cipher/plain text len (in bytes)
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            text_len_reg                            <= 16'h0;
        end else begin
            //Capture the highest address seen in DMI transfes (byte addressing -> byte count)
            if (prog_mask_update && (text_len_reg <= dmi_mctrl_addr [8:0])) begin
                text_len_reg                        <= {dmi_mctrl_addr [8:2], 2'b00};
            end else
            //Capture text len for decryption from RAM buffer
            if (text_len_cap) begin
                text_len_reg                        <= mctrl_ram_rdata[15:0];
            end
            // Clear
            if (prog_mask_clr) begin
                text_len_reg                        <= 16'h0;
            end
        end
    end

    // RAM buff cached data for sector
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            ram_content_addr_reg                    <= 9'h0;
            ram_content_addr_val_reg                <= 1'b0;
        end else begin
            //Set the addr
            if (ram_content_reg_update) begin
                ram_content_addr_val_reg            <= 1'b1;
                if (data_mux_ahb_reg) begin
                    ram_content_addr_reg            <= ahb_addr[18:9];
                end else
                if (data_mux_rm_reg) begin
                    ram_content_addr_reg            <= rm_addr[18:9];
                end else
                if (data_mux_dmi_reg) begin
                    ram_content_addr_reg            <= dmi_mctrl_addr[18:9];
                end
            end else
            //Clear when FLUSH is issued
            if (do_ram_flush_fsm) begin
                ram_content_addr_reg                <= 9'h0;
                ram_content_addr_val_reg            <= 1'b0;
            end
        end
    end

    // RAM buff ownership
    always_comb begin
        if (ahb_req | rm_req) begin
            dmi_index_nxt                           = 'h0;
        end else begin
            dmi_index_nxt                           = 1'b1 << dmi_index;
        end
    end

    assign ram_ownership_next                       = {(ahb_req | rm_req), dmi_index_nxt};

    // RAM buff ownership reg
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            ram_ownership_reg                       <= 'h0;
            ram_ownership_val_reg                   <= 'h0;
        end else begin
            if (ram_ownership_set) begin
                ram_ownership_reg                   <= ram_ownership_next;
                ram_ownership_val_reg               <= 1'b1;
            end else
            if (ram_flush_done) begin
                ram_ownership_reg                   <= 'h0;
                ram_ownership_val_reg               <= 'h0;
            end
        end
    end

    // Data selector register
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            data_mux_ahb_reg                        <= 1'b0;
            data_mux_rm_reg                         <= 1'b0;
            data_mux_dmi_reg                        <= 1'b0;
        end else begin
            if (data_mux_ahb_cap) begin
                data_mux_ahb_reg                    <= 1'b1;
                data_mux_rm_reg                     <= 1'b0;
                data_mux_dmi_reg                    <= 1'b0;
            end else
            if (data_mux_rm_cap) begin
                data_mux_ahb_reg                    <= 1'b0;
                data_mux_rm_reg                     <= 1'b1;
                data_mux_dmi_reg                    <= 1'b0;
            end else
            if (data_mux_dmi_cap) begin
                data_mux_ahb_reg                    <= 1'b0;
                data_mux_rm_reg                     <= 1'b0;
                data_mux_dmi_reg                    <= 1'b1;
            end
        end
    end

    //Decryption / encryption error capture
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            enc_error_reg                           <= 1'b0;
            dec_error_reg                           <= 1'b0;
        end else begin
            if (enc_error_cap) begin
                enc_error_reg                       <= 1'b1;
                dec_error_reg                       <= 1'b0;
            end else
            if (dec_error_cap) begin
                enc_error_reg                       <= 1'b0;
                dec_error_reg                       <= 1'b1;
            end else
            if (mctrl_idle_state) begin
                enc_error_reg                       <= 1'b0;
                dec_error_reg                       <= 1'b0;
            end
        end
    end

    //Enc/Dec text len error
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            enc_len_error_reg                       <= 1'b0;
            dec_len_error_reg                       <= 1'b0;
        end else begin
            if (enc_len_error_cap) begin
                enc_len_error_reg                   <= 1'b1;
                dec_len_error_reg                   <= 1'b0;
            end else
            if (dec_len_error_cap) begin
                enc_len_error_reg                   <= 1'b0;
                dec_len_error_reg                   <= 1'b1;
            end else
            if (mctrl_idle_state) begin
                enc_len_error_reg                   <= 1'b0;
                dec_len_error_reg                   <= 1'b0;
            end
        end
    end


    ////////////////////////////////////////////////////////////////////////////////
    // DATA multiplexing
    ////////////////////////////////////////////////////////////////////////////////
    //RAM

    //RAM wdata and addr mux
    always_comb begin
        ram_addr_mux                                = 9'h0;
        ram_wdata_mux                               = 32'h0;
        //FSM control of ADDR and WDATA
        if (ram_wdata_src_fsm) begin
            ram_addr_mux                            = ram_addr;
            ram_wdata_mux                           = ram_wdata_fsm;
        end else begin
            if (ahb_req && ahb_auth) begin
                ram_addr_mux                        = ahb_addr;
                ram_wdata_mux                       = ahb_wdata;
            end else
            if (rm_req && rm_auth) begin
                ram_addr_mux                        = rm_addr;
                //wdata are not used from RM -> leaving default 'h0
            end else
            if (dmi_mctrl_req && dmi_mctrl_auth) begin
                ram_addr_mux                        = dmi_mctrl_addr;
                ram_wdata_mux                       = dmi_mctrl_wdata;
            end
        end
    end

    //FLASH
    always_comb begin
        flash_prog_mask_mux                         = 128'h0;
        if (data_mux_rm_reg && !prog_enc_rm_reg) begin
            flash_prog_mask_mux                     = rm_prog_mask;
        end else
        //DMI requests
        if (data_mux_dmi_reg) begin
            if (prog_enc_rm_reg || prog_enc_dmi_reg) begin
                flash_prog_mask_mux                 = 128'hffff_ffff_ffff_ffff_ffff_ffff_ffff_ffff;
            end else begin
                flash_prog_mask_mux                 = prog_mask_dmi_reg;
            end
        end else
        //RM request for encrypted program
        if (data_mux_rm_reg && prog_enc_rm_reg) begin
            flash_prog_mask_mux                     = 128'hffff_ffff_ffff_ffff_ffff_ffff_ffff_ffff;
        end
    end

    //address
    always_comb begin
        flash_addr_mux                              = 19'h0;
        //Use address generated by FSM
        if (flash_addr_src_fsm) begin
            flash_addr_mux                          = flash_addr;
        end else begin
            if (data_mux_ahb_reg) begin
                flash_addr_mux                      = ahb_addr;
            end else
            if (data_mux_rm_reg) begin
                flash_addr_mux                      = rm_addr;
            end else
            if (data_mux_dmi_reg) begin
                flash_addr_mux                      = dmi_mctrl_addr;
            end
        end
    end

    //page sel
    always_comb begin
        flash_page_sel_mux                          = 3'h0;
        if (data_mux_ahb_reg) begin
            flash_page_sel_mux                      = config_page;
        end else
        if (data_mux_rm_reg) begin
            flash_page_sel_mux                      = config_page;
        end else
        if (data_mux_dmi_reg) begin
            flash_page_sel_mux                      = C_FLASH_SEG1_P;
        end
    end

    //AHB Rdata mux
    always_comb begin
        ahb_rdata_mux                               = 32'h0;
        if (ahb_use_flash_data) begin
            ahb_rdata_mux                           = fl_rdata;
        end else
        if (ahb_use_ram_data)begin
            ahb_rdata_mux                           = mctrl_ram_rdata;
        end
    end

    //ECC error capture (DMI error response only)
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            fl_ecc_ded_reg                          <= 1'b0;
            ram_ecc_ded_reg                         <= 1'b0;
        end else begin
            //FLASH error
            if (fl_ecc_ded_hwset && dmi_mctrl_req) begin
                fl_ecc_ded_reg                      <= 1'b1;
            end else
            if (fl_ecc_ded_clr) begin
                fl_ecc_ded_reg                      <= 1'b0;
            end
            //RAM error
            if (ram_ecc_ded_hwset && dmi_mctrl_req) begin
                ram_ecc_ded_reg                     <= 1'b1;
            end else
            if (ram_ecc_ded_clr) begin
                ram_ecc_ded_reg                     <= 1'b0;
            end
        end
    end

    //Output assignment
    assign mctrl_ram_wdata      = ram_wdata_mux         ;
    assign mctrl_ram_addr       = ram_addr_mux          ;
    assign mctrl_ram_wr_en      = ram_we                ;
    assign mctrl_ram_req        = ram_req               ;

    assign do_ram_flush         = do_ram_flush_fsm      ;

    //AHB
    assign ahb_done             = ahb_op_done           ;
    assign ahb_rdata            = ahb_rdata_mux         ;

    //DMI interface
    assign dmi_mctrl_done       = dmi_done_int          ;
    assign dmi_mctrl_rdata      = mctrl_ram_rdata       ;
    assign dmi_mctrl_error      = dmi_error_int         ;

    //rm interface
    assign rm_done              = rm_done_fsm           ;
    assign rm_erase_verf_err    = rm_erase_verf_err_int ;
    assign rm_decrypt_err       = dec_error_reg | dec_len_error_reg       ;
    assign rm_encrypt_err       = enc_error_reg | enc_len_error_reg       ;

    //fctrl interface
    assign do_trim              = flash_do_trim         ;
    assign do_prog              = flash_do_prog         ;
    assign do_read              = flash_do_read         ;
    assign do_erase             = flash_do_erase        ;
    assign do_verf_erase        = flash_do_verf_erase   ;
    assign status_mctrl_idle    = mctrl_idle_state      ;

    assign fl_erase_kind        = flash_erase_kind      ;
    assign fl_read_src          = flash_src             ;
    assign fl_prog_src          = flash_src             ;
    assign fl_prog_mask         = flash_prog_mask_mux   ;

    //FLASH addr
    assign fl_wdata             = rm_wdata              ;
    assign fl_address           = flash_addr_mux        ;

    assign fl_page_sel          = flash_page_sel_mux    ;

    assign encrypt_req          = isap_req_enc          ;
    assign decrypt_req          = isap_req_dec          ;

    assign text_len             = text_len_reg          ;

    assign slot_index           = flash_addr_mux [18:9] ;

    assign bit_flip_err         = bit_flip_err_int      ;

endmodule

