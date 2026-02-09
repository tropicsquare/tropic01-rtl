/**************************************************************************************************
* FLASH Main controller - FW handles authorizations of interfaces
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_mctrl_firewall import fss_pkg::*; #(
        // Number of DMI interfaces
        parameter int                           G_NUM_DMIS,

        // Access enabled of i-th DMI interface to j-th slot
        parameter logic [1023:0]                G_DMI_RIGHTS    [G_NUM_DMIS],

        // Encryption enable from i-th DMI interface to j-th slot
        parameter logic [1023:0]                G_DMI_ENCRYPT   [G_NUM_DMIS],

        // Access enabled from AHB interface to i-th slot
        parameter logic [1023:0]                G_AHB_RIGHTS,

        // Access/Lock key for manufacturing testability
        parameter logic [31:0]                  G_LOCK_KEY
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys                         ,
        input  logic                            rst_mctrl                       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB Slave (from crossbar)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            mctrl_ahb_hsel                  ,
        input  logic [C_MCTRL_ADDR_WIDTH-1:0]   mctrl_ahb_haddr                 ,
        input  logic                            mctrl_ahb_hwrite                ,
        input  logic [2:0]                      mctrl_ahb_hsize                 ,
        input  logic [1:0]                      mctrl_ahb_htrans                ,
        input  logic [31:0]                     mctrl_ahb_hwdata                ,
        output logic [31:0]                     mctrl_ahb_hrdata                ,
        input  logic                            mctrl_ahb_hready_in             ,
        output logic                            mctrl_ahb_hready                ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // FW <-> MCTRL
        ///////////////////////////////////////////////////////////////////////////////////////////

        // AHB
        output logic                            ahb_req                         ,
        output logic [31:0]                     ahb_wdata                       ,
        output logic [4:0]                      ahb_opcode                      ,
        output logic [18:0]                     ahb_addr                        ,
        output logic                            ahb_auth                        ,

        input  logic                            ahb_done                        ,
        input  logic [31:0]                     ahb_rdata                       ,


        // DMI
        output logic                            dmi_mctrl_req                   ,
        output logic [31:0]                     dmi_mctrl_wdata                 ,
        output logic [4:0]                      dmi_mctrl_opcode                ,
        output logic [31:0]                     dmi_mctrl_addr                  ,
        output logic                            dmi_mctrl_auth                  ,

        input  logic                            dmi_mctrl_done                  ,
        input  logic [31:0]                     dmi_mctrl_rdata                 ,
        input  logic                            dmi_mctrl_error                 ,

        // Register map
        output logic                            rm_req                          ,
        output logic [31:0]                     rm_wdata                        ,
        output logic [4:0]                      rm_opcode                       ,
        output logic [18:0]                     rm_addr                         ,
        output logic                            rm_auth                         ,

        input  logic                            rm_done                         ,
        input  logic                            rm_erase_verf_err               ,
        input  logic                            rm_decrypt_err                  ,
        input  logic                            rm_encrypt_err                  ,

        // DMI interface index
        output logic [$clog2(G_NUM_DMIS)-1:0]   dmi_index                       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            dmi_req         [G_NUM_DMIS]    ,
        output logic                            dmi_gnt         [G_NUM_DMIS]    ,
        input  logic [31:0]                     dmi_wdata       [G_NUM_DMIS]    ,
        output logic [31:0]                     dmi_rdata       [G_NUM_DMIS]    ,
        input  logic [31:0]                     dmi_address     [G_NUM_DMIS]    ,
        input  logic [3:0]                      dmi_opcode      [G_NUM_DMIS]    ,
        output logic                            dmi_error       [G_NUM_DMIS]    ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Register map interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Commands to execute an action
        input  logic [1:0]                      command_prog_one                ,
        input  logic [1:0]                      command_sector_erase            ,
        input  logic [1:0]                      command_block_erase             ,
        input  logic [1:0]                      command_chip_erase              ,
        input  logic [1:0]                      command_verf_erase              ,
        input  logic [1:0]                      command_prog_raw                ,
        input  logic [1:0]                      command_prog_enc                ,
        input  logic [1:0]                      command_read_to_ram             ,
        input  logic [1:0]                      command_read_decrypt            ,
        input  logic [1:0]                      command_flush_ram               ,
        input  logic [1:0]                      command_do_trim                 ,
        input  logic [1:0]                      command_do_hck                  ,
        input  logic [1:0]                      command_do_sec_ref              ,

        // Flash Memory address
        input  logic [18:0]                     rm_op_address                   ,
        // Flash Memory data
        input  logic [31:0]                     rm_prog_data                    ,

        // Flash Memory page
        input  logic [2:0]                      config_page                     ,

        // Status register hwsets
        output logic                            rm_op_done_hwset                ,
        output logic                            rm_erase_verf_err_hwset         ,
        output logic                            rm_decrypt_err_hwset            ,
        output logic                            rm_encrypt_err_hwset            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Lock bus
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                     lock_bus

    );

    genvar i;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [C_MCTRL_ADDR_WIDTH - 1:0]            ahb_addr_reg                    ;

    logic                                       hsel_reg                        ;

    logic                                       ahb_hwrite_reg                  ;

    logic [31:0]                                ahb_hwdata_reg                  ;

    logic                                       hready_out_reg                  ;

    //Auth signals
    logic                                       ahb_auth_flash_int              ;

    logic [3:0]                                 ahb_opcode_reg                  ;

    logic                                       ahb_auth_reg                    ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DMI interface
    ///////////////////////////////////////////////////////////////////////////////////////////////

    //req register
    logic                                       dmi_req_reg                     ;

    //Rd/wr data register
    logic [31:0]                                dmi_rdata_reg                   ;
    logic [31:0]                                dmi_wdata_reg                   ;

    //opcode
    logic [4:0]                                 dmi_opcode_mux                  ;
    //Address
    logic [31:0]                                dmi_addr_mux                    ;
    //Wdata
    logic [31:0]                                dmi_wdata_mux                   ;

    //OPcode
    logic [4:0]                                 dmi_opcode_next                 ;
    logic [4:0]                                 dmi_opcode_reg                  ;

    //gnt int
    logic [G_NUM_DMIS-1:0]                      dmi_gnt_int                     ;

    //DMI interface index
    logic [$clog2(G_NUM_DMIS)-1:0]              dmi_index_nxt                   ;
    logic [$clog2(G_NUM_DMIS)-1:0]              dmi_index_reg                   ;
    logic                                       dmi_gnt_hi_reg                  ;
    logic                                       dmi_index_valid_reg             ;
    logic                                       dmi_auth                        ;

    logic                                       dmi_is_enc                      ;
    logic                                       dmi_error_reg                   ;
    logic [31:0]                                dmi_addr_reg                    ;
    logic                                       dmi_auth_reg                    ;

    logic                                       dmi_nxt_valid                   ;

    logic [9:0]                                 dmi_addr_sector                 ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // register map signals
    ///////////////////////////////////////////////////////////////////////////////////////////////

    logic [25:0]                                rm_opcode_agr                   ;

    logic [4:0]                                 rm_opcode_nxt                   ;
    logic [4:0]                                 rm_opcode_reg                   ;

    logic                                       rm_auth_next                    ;
    logic                                       rm_auth_reg                     ;

    logic                                       rm_req_reg                      ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB rights decode
    ///////////////////////////////////////////////////////////////////////////////////////////////

    logic [1023:0]                              ahb_rights_ahb_mask             ;
    logic                                       ahb_rights_ahb_val              ;

    logic [1023:0]                              ahb_rights_rm_mask              ;
    logic                                       ahb_rights_rm_val               ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DMI rights
    ///////////////////////////////////////////////////////////////////////////////////////////////

    logic [1023:0]                              dmi_rights_mask                 ;
    logic                                       dmi_rights_val                  ;

    logic [1023:0]                              dmi_enc_mask                    ;
    logic                                       dmi_enc_val                     ;


    //AHB rights decode (AHB, RAM content, Register map requests)
    always_comb begin
        //AHB
        ahb_rights_ahb_mask                     = 1'b1 << mctrl_ahb_haddr[18:9];
        ahb_rights_ahb_val                      = |(ahb_rights_ahb_mask & G_AHB_RIGHTS);

        //RM requests
        ahb_rights_rm_mask                      = 1'b1 << rm_op_address[18:9];
        ahb_rights_rm_val                       = |(ahb_rights_rm_mask & G_AHB_RIGHTS);
    end

    //Auth signal (FLASH)
    always_comb begin
        //Default
        ahb_auth_flash_int      = 1'b0;
        // G_AHB_RIGHTS are applicable only for MAIN page of FLASH macro
        // or if system is unlocked
        if ((config_page != C_FLASH_SEG1_P) || ahb_rights_ahb_val ||
            (lock_bus == G_LOCK_KEY)) begin
            ahb_auth_flash_int  = 1'b1;
        end
    end

    // Hsel n-1 register capture
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            hsel_reg            <= 1'b0;
        end else begin
            if (mctrl_ahb_hsel) begin
                hsel_reg        <= 1'b1;
            end else
            if (mctrl_ahb_hready_in) begin
                hsel_reg        <= 1'b0;
            end
        end
    end

    // Capture haddr and hwrite
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            ahb_addr_reg            <=  'h0;
            ahb_hwrite_reg          <= 1'h0;
        end else begin
            if (mctrl_ahb_hsel) begin
               ahb_addr_reg         <= mctrl_ahb_haddr  ;
               ahb_hwrite_reg       <= mctrl_ahb_hwrite ;
            end
        end
    end

    // opcode and auth capture
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            ahb_auth_reg                    <= 1'b0;
            ahb_opcode_reg                  <= C_AHB_NONE;
        end else begin
            // RAM buffer ahb access
            if (mctrl_ahb_hsel && (mctrl_ahb_haddr >= C_RAM_BUFF_ADDR_LOW)) begin
                //Access granted everytime (content is protected separately)
                ahb_auth_reg                <= 1'b1;
                if (mctrl_ahb_hwrite) begin
                    ahb_opcode_reg          <= C_AHB_WR_RAM;
                end else begin
                    ahb_opcode_reg          <= C_AHB_RD_RAM;
                end
            end else
            // FLASH mem AHB access
            if (mctrl_ahb_hsel && (mctrl_ahb_haddr < C_RAM_BUFF_ADDR_LOW)) begin
               ahb_auth_reg                 <= ahb_auth_flash_int;
               if (mctrl_ahb_hwrite) begin
                    ahb_opcode_reg          <= C_AHB_WR_FLASH;
                end else begin
                    ahb_opcode_reg          <= C_AHB_RD_FLASH;
                end
            end
        end
    end

    //hready_out && AHB req
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            hready_out_reg          <= 1'b1;
        end else begin
            if (mctrl_ahb_hsel) begin
                hready_out_reg      <= 1'b0;
            end else
            if (ahb_done) begin
                hready_out_reg      <= 1'b1;
            end
        end
    end


    //hwdata capture
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            ahb_hwdata_reg          <= 32'h0;
        end else begin
            if (hsel_reg) begin
                ahb_hwdata_reg      <= mctrl_ahb_hwdata;
            end
        end
    end

    assign ahb_req              = ~hready_out_reg;
    assign ahb_wdata            = ahb_hwdata_reg;
    assign ahb_auth             = ahb_auth_reg;
    assign ahb_opcode           = ahb_opcode_reg;
    assign ahb_addr             = ahb_addr_reg;

    //AHB bus assign
    assign mctrl_ahb_hrdata     = ahb_rdata;
    assign mctrl_ahb_hready     = hready_out_reg | ahb_done;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DMI interfaces
    ///////////////////////////////////////////////////////////////////////////////////////////////

    //active DMI index decode
    always_comb begin
        dmi_index_nxt           = 'b0;
        dmi_nxt_valid           = 'b0;
        for (int unsigned i=0; i<G_NUM_DMIS; i++) begin
            if (dmi_req[i]) begin
                dmi_index_nxt   = i;
                dmi_nxt_valid   = 1'b1;
            end
        end
    end

    assign dmi_addr_sector      = dmi_addr_mux[18:9];

    //DMI rights and DMI_ecrypted decode
    always_comb begin
        //DMI RIGTHS
        dmi_rights_mask                         = 1'b1 << dmi_addr_sector;
        dmi_rights_val                          = |(dmi_rights_mask & G_DMI_RIGHTS[dmi_index_nxt]);

        //DMI ENCRYPTED
        dmi_enc_mask                            = 1'b1 << dmi_addr_sector;
        dmi_enc_val                             = |(dmi_enc_mask & G_DMI_ENCRYPT[dmi_index_nxt]);
    end

    //DMI Auth decode
    always_comb begin
        if (dmi_rights_val) begin
            dmi_auth            = 1'b1;
        end else begin
            dmi_auth            = 1'b0;
        end
    end

    // DMI interface encrypted
    always_comb begin
        if (dmi_enc_val) begin
            dmi_is_enc          = 1'b1;
        end else begin
            dmi_is_enc          = 1'b0;
        end
    end

    //Mux of addr, wdata and opcode
    always_comb begin
        dmi_opcode_mux              =   'h0;
        dmi_wdata_mux               =   'h0;
        dmi_addr_mux                =   'h0;
        if (dmi_req[dmi_index_nxt]) begin
            dmi_opcode_mux          = dmi_opcode    [dmi_index_nxt];
            dmi_wdata_mux           = dmi_wdata     [dmi_index_nxt];
            dmi_addr_mux            = dmi_address   [dmi_index_nxt];
        end
    end

    //DMI opcode
    //Translate DMI opcode
    always_comb begin
        dmi_opcode_next                 = 'b0;
        case (dmi_opcode_mux)
            C_KBUS_OP_W_ADDR        :
            begin
                dmi_opcode_next         = C_DMI_WRITE;
            end
            C_KBUS_OP_R_ADDR        :
            begin
                if (dmi_is_enc) begin
                    dmi_opcode_next     = C_DMI_RD_ENC;
                end else begin
                    dmi_opcode_next     = C_DMI_RD;
                end
            end
            C_KBUS_OP_PROG          :
            begin
                if (dmi_is_enc) begin
                    dmi_opcode_next     = C_DMI_PROG_ENC;
                end else begin
                    dmi_opcode_next     = C_DMI_PROG;
                end
            end
            C_KBUS_OP_ERASE         :
            begin
                dmi_opcode_next         = C_DMI_ERASE;
            end
            C_KBUS_OP_VERF_ERASE    :
            begin
                dmi_opcode_next         = C_DMI_VERF_ERASRE;
            end
            C_KBUS_OP_FLUSH         :
            begin
                dmi_opcode_next         = C_DMI_FLUSH_RAM;
            end
        endcase
    end

    //capture of request
    always_ff @(posedge clk_sys or posedge rst_mctrl) begin
        if (rst_mctrl) begin
            dmi_req_reg             <= 'h0;
            dmi_gnt_hi_reg          <= 'b0;
            dmi_index_reg           <= 'h0;
            dmi_index_valid_reg     <= 'b0;
            dmi_wdata_reg           <= 'b0;
            dmi_opcode_reg          <= C_DMI_NONE;

            dmi_rdata_reg           <= 'h0;
            dmi_error_reg           <= 'h0;

            dmi_auth_reg            <= 'b0;

        end else begin
            //Catch first unprocessed request
            if (!dmi_index_valid_reg && dmi_nxt_valid != 'h0 && !dmi_gnt_hi_reg) begin
                dmi_index_reg       <= dmi_index_nxt;
                dmi_index_valid_reg <= 'b1;
                //Request properties (req, addr, wdata and opcode)
                dmi_req_reg         <= 'b1;
                dmi_opcode_reg      <= dmi_opcode_next[3:0];
                dmi_wdata_reg       <= dmi_wdata_mux;
                dmi_addr_reg        <= dmi_addr_mux;
                dmi_auth_reg        <= dmi_auth;
            // Clear dmi_req once the MCTRL processed the request (assert dmi_gnt[dmi_index_reg])
            end else
            if (dmi_mctrl_done)begin
                dmi_req_reg         <= 'b0;
                dmi_gnt_hi_reg      <= 'b1;
                dmi_rdata_reg       <= dmi_mctrl_rdata;
                dmi_error_reg       <= dmi_mctrl_error;
            // Invalidate request index once the gnt response has been acked by setting the dmi_req to low
            end else
            if (dmi_gnt_int[dmi_index_reg] && !dmi_req [dmi_index_reg]) begin
                dmi_gnt_hi_reg      <= 'b0;
                dmi_index_valid_reg <= 'b0;
                dmi_rdata_reg       <= 'h0;
            end
        end
    end

    //FW -> MCTRL
    assign dmi_mctrl_auth           = dmi_auth_reg;
    assign dmi_mctrl_addr           = dmi_addr_reg;
    assign dmi_mctrl_opcode         = dmi_opcode_reg;
    assign dmi_mctrl_wdata          = dmi_wdata_reg;
    assign dmi_mctrl_req            = dmi_req_reg;

    //DMI outputs
    //dmi_gnt_int
    //Set only one dmi_gnt
    always_comb begin
        //Default
        dmi_gnt_int                 = 'b0;
        // Overwite the one bit with dmi_gnt_hi_reg
        if (dmi_gnt_hi_reg) begin
            dmi_gnt_int[dmi_index_reg]  = 1'b1;
        end
    end

    //Assign to output
    generate
        for (i=0; i<G_NUM_DMIS; i++) begin
            assign  dmi_gnt     [i] = dmi_gnt_int [i];
            assign  dmi_rdata   [i] = dmi_rdata_reg;
            assign  dmi_error   [i] = dmi_error_reg;
        end
    endgenerate

    assign dmi_index                = dmi_index_reg;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map interface
    ///////////////////////////////////////////////////////////////////////////////////////////////

    //Auth
    always_comb begin
        // AHB rights are applicable:
        // - Only on main page
        // - Only with Program, Read to RAM, Flush RAM operations. Other operations are
        //   allowed in all sectors (see encoding of C_RM_*).
        // - System is locked
        if (ahb_rights_rm_val || rm_opcode_nxt[4] ||
           (config_page != C_FLASH_SEG1_P) || (lock_bus == G_LOCK_KEY) ) begin
            rm_auth_next            = 1'b1;
        end else begin
            rm_auth_next            = 1'b0;
        end
    end

    //Req
    always_ff @ (posedge clk_sys or posedge rst_mctrl)begin
        if (rst_mctrl) begin
            rm_req_reg              <= 1'b0;
            rm_opcode_reg           <= C_RM_NONE;
            rm_auth_reg             <= 1'b0;
        end else begin
            //Req set
            if ((rm_opcode_nxt !=  C_RM_NONE) && !rm_req_reg ) begin
                rm_req_reg          <= 1'b1;
                rm_opcode_reg       <= rm_opcode_nxt;
                rm_auth_reg         <= rm_auth_next;
            end else
            //Deassertion
            if (rm_done) begin
                rm_req_reg          <= 1'b0;
            end
        end
    end

    //FW -> MCTRL
    //rm
    assign rm_wdata                 = rm_prog_data  ;
    assign rm_addr                  = rm_op_address ;
    assign rm_auth                  = rm_auth_reg   ;
    assign rm_req                   = rm_req_reg    ;
    assign rm_opcode                = rm_opcode_reg ;

    //MCTRL -> FW
    //op_done
    assign rm_op_done_hwset        = rm_done;

    //verify erase result
    assign rm_erase_verf_err_hwset = rm_done ? rm_erase_verf_err : 1'b0;

    //Decrypt error
    assign rm_decrypt_err_hwset    = rm_done ? rm_decrypt_err    : 1'b0;

    //Encrypt error
    assign rm_encrypt_err_hwset    = rm_done ? rm_encrypt_err    : 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // OP code
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign rm_opcode_agr           = {  command_do_sec_ref  ,
                                        command_do_hck      ,
                                        command_read_decrypt,
                                        command_prog_enc    ,
                                        command_verf_erase  ,
                                        command_chip_erase  ,
                                        command_block_erase ,
                                        command_sector_erase,
                                        command_do_trim     ,
                                        command_flush_ram   ,
                                        command_read_to_ram ,
                                        command_prog_raw    ,
                                        command_prog_one    };

    always_comb begin

        case (rm_opcode_agr)
            C_RM_IN_PROG_ONE:
                rm_opcode_nxt           = C_RM_PROG_ONE;
            C_RM_IN_PROG_RAW:
                rm_opcode_nxt           = C_RM_PROG_FROM_RAM;
            C_RM_IN_READ_TO_RAM:
                rm_opcode_nxt           = C_RM_RD2RAM;
            C_RM_IN_FLUSH_RAM:
                rm_opcode_nxt           = C_RM_FLUSH_RAM;
            C_RM_IN_DO_TRIM:
                rm_opcode_nxt           = C_RM_TRIM;
            C_RM_IN_SECTOR_ERASE:
                rm_opcode_nxt           = C_RM_ERASE_SECTOR;
            C_RM_IN_BLOCK_ERASE:
                rm_opcode_nxt           = C_RM_ERASE_BLOCK;
            C_RM_IN_CHIP_ERASE:
                rm_opcode_nxt           = C_RM_ERASE_CHIP;
            C_RM_IN_VERIF_ERASE:
                rm_opcode_nxt           = C_RM_VERIF_ERASE;
            C_RM_IN_PROC_ENC:
                rm_opcode_nxt           = C_RM_ENC_PROG;
            C_RM_IN_READ_DEC:
                rm_opcode_nxt           = C_RM_DEC_RD;
            C_RM_IN_DO_HCK:
                rm_opcode_nxt           = C_RM_H_CHECK;
            C_RM_IN_DO_SEC_REF:
                rm_opcode_nxt           = C_RM_SEC_REF;
            default:
                rm_opcode_nxt           = C_RM_NONE;
        endcase
    end

endmodule