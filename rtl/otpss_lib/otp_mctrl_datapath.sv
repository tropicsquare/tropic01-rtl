/**************************************************************************************************
* OTP Subsystem Main Controller -- Datapath
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module otpss_mctrl_datapath import otpss_pkg::*; #(
        parameter int                           G_NUM_DMIS
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys             ,
        input  logic                            rst                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OMM Controller Interface (master)
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [10:0]                     o_omm_ctrl_addr     ,
        output logic [31:0]                     o_omm_ctrl_wdata    ,
        input  logic [31:0]                     i_omm_ctrl_rdata    ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            o_dmi_mctrl_gnt     ,
        output logic [31:0]                     o_dmi_mctrl_rdata   ,
        output logic                            o_dmi_mctrl_error   ,

        input  logic [31:0]                     i_dmi_mctrl_wdata   ,
        input  logic [12:0]                     i_dmi_mctrl_address ,

        input  logic [$clog2(G_NUM_DMIS)-1:0]   i_dmi_mctrl_req_idx ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB / Register Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [12:0]                     i_ahb_addr          ,
        output logic [31:0]                     o_ahb_rdata         ,
        input  logic [12:0]                     i_prog_addr         ,
        input  logic [31:0]                     i_prog_data         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // FSM Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  t_master_sel                     i_master_sel        ,

        input  logic                            i_ahb_rdata_rst     ,
        input  logic                            i_ahb_rdata_ce      ,

        input  logic                            i_dmi_wdata_ce      ,
        input  logic                            i_dmi_output_ce     ,
        input  logic                            i_dmi_rdata_ce      ,
        input  logic                            i_dmi_rdata_clr     ,

        input  logic                            i_dmi_gnt           ,
        input  logic                            i_dmi_error         ,

        input  logic                            i_dmi_last_ce       ,
        output logic                            o_dmi_last_eq       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            scan_mode
    );

    logic [31:0]                                dmi_mctrl_wdata_q   ;

    logic [$clog2(G_NUM_DMIS)-1:0]              dmi_mctrl_last_q    ;

    logic                                       dmi_mctrl_gnt_q     ;
    logic [31:0]                                dmi_mctrl_rdata_q   ;
    logic [31:0]                                dmi_mctrl_rdata_d   ;
    logic                                       dmi_mctrl_error_q   ;

    logic [31:0]                                ahb_mctrl_rdata_q   ;
    logic                                       ahb_rdata_rst_q     ;

    // DMI wdata register
    always_ff @( posedge clk_sys or posedge rst ) begin : dmi_wdata_reg_proc
        if (rst) begin
            dmi_mctrl_wdata_q <= 32'h0000_0000;
        end
        else if (i_dmi_wdata_ce) begin
            dmi_mctrl_wdata_q <= i_dmi_mctrl_wdata;
        end
    end

    // DMI last register
    always_ff @( posedge clk_sys or posedge rst ) begin : dmi_last_reg_proc
        if (rst) begin
            dmi_mctrl_last_q <= '0;
        end
        else if (i_dmi_last_ce) begin
            dmi_mctrl_last_q <= i_dmi_mctrl_req_idx;
        end
    end

    assign o_dmi_last_eq = (i_dmi_mctrl_req_idx == dmi_mctrl_last_q) ? 1'b1 : 1'b0;

    // DMI rdata register
    assign dmi_mctrl_rdata_d = i_dmi_rdata_clr ? 32'h0000_0000 : i_omm_ctrl_rdata;

    always_ff @( posedge clk_sys or posedge rst ) begin : dmi_rdata_reg_proc
        if (rst) begin
            dmi_mctrl_rdata_q     <= 32'h0000_0000;
        end
        else if (i_dmi_rdata_ce) begin
            dmi_mctrl_rdata_q     <= dmi_mctrl_rdata_d;
        end
    end

    // DMI sigs register
    always_ff @( posedge clk_sys or posedge rst ) begin : dmi_sigs_reg_proc
        if (rst) begin
            dmi_mctrl_gnt_q       <= 1'b0;
            dmi_mctrl_error_q     <= 1'b0;
        end
        else if (i_dmi_output_ce) begin
            dmi_mctrl_gnt_q       <= i_dmi_gnt;
            dmi_mctrl_error_q     <= i_dmi_error;
        end
    end

    assign o_dmi_mctrl_gnt   = dmi_mctrl_gnt_q;
    assign o_dmi_mctrl_rdata = dmi_mctrl_rdata_q;
    assign o_dmi_mctrl_error = dmi_mctrl_error_q;

    // OTP address and wdata mux
    always_comb begin : memory_ifc_master_sel_proc
        case (i_master_sel)
            AHB_R : begin
                o_omm_ctrl_addr  = i_ahb_addr[12:2];
                o_omm_ctrl_wdata = '0;
            end
            AHB_W : begin
                o_omm_ctrl_addr  = i_prog_addr[12:2];
                o_omm_ctrl_wdata = i_prog_data;
            end
            DMI : begin
                o_omm_ctrl_addr  = i_dmi_mctrl_address[12:2];
                o_omm_ctrl_wdata = dmi_mctrl_wdata_q;
            end
            default : begin
                o_omm_ctrl_addr  = '0;
                o_omm_ctrl_wdata = '0;
            end
        endcase
    end

    rst_reg #(
        .G_RST_VALUE        (1'b1               )
    ) rst_reg_inst (
        .clk                (clk_sys            ),
        .rst                (rst                ),
        .tst_en             (scan_mode          ),

        .d                  (i_ahb_rdata_rst    ),
        .q                  (ahb_rdata_rst_q    )
    );

    // AHB rdata register
    always_ff @( posedge clk_sys or posedge ahb_rdata_rst_q ) begin : ahb_rdata_reg_proc
        if (ahb_rdata_rst_q) begin
            ahb_mctrl_rdata_q     <= 32'h0000_0000;
        end
        else if (i_ahb_rdata_ce) begin
            ahb_mctrl_rdata_q     <= i_omm_ctrl_rdata;
        end
    end

    assign o_ahb_rdata = ahb_mctrl_rdata_q;
    
endmodule