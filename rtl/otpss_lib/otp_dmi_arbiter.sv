/**************************************************************************************************
* OTP Subsystem Main Controller -- DMI Arbiter
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module otpss_mctrl_dmi_arbiter #(
        parameter int                           G_NUM_DMIS
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys                          ,
        input  logic                            rst                              ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Master Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            i_master_dmi_req     [G_NUM_DMIS],
        output logic                            o_master_dmi_gnt     [G_NUM_DMIS],
        input  logic [31:0]                     i_master_dmi_wdata   [G_NUM_DMIS],
        output logic [31:0]                     o_master_dmi_rdata   [G_NUM_DMIS],
        input  logic [31:0]                     i_master_dmi_address [G_NUM_DMIS],
        input  logic [ 3:0]                     i_master_dmi_opcode  [G_NUM_DMIS],
        output logic                            o_master_dmi_error   [G_NUM_DMIS],

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Slave Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            o_slave_dmi_req                  ,
        input  logic                            i_slave_dmi_gnt                  ,
        output logic [31:0]                     o_slave_dmi_wdata                ,
        input  logic [31:0]                     i_slave_dmi_rdata                ,
        output logic [31:0]                     o_slave_dmi_address              ,
        output logic [ 3:0]                     o_slave_dmi_opcode               ,
        input  logic                            i_slave_dmi_error                ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // DMI Master Index
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [$clog2(G_NUM_DMIS)-1:0]   o_slave_dmi_req_idx
    );

    logic                                       dmi_capture_ce                   ;

    logic [$clog2(G_NUM_DMIS)-1:0]              dmi_req_idx_q                    ;
    logic [$clog2(G_NUM_DMIS)-1:0]              dmi_req_idx_d                    ;

    logic                                       dmi_req_q                        ;
    logic                                       dmi_req_d                        ;

    logic                                       dmi_gnt_q                        ;

    logic [3:0]                                 dmi_opcode_q                     ;
    logic [3:0]                                 dmi_opcode_d                     ;

    logic [31:0]                                dmi_address_q                    ;
    logic [31:0]                                dmi_address_d                    ;

    always_comb begin : dmi_arbiter_proc
        dmi_req_idx_d   = '0;
        dmi_req_d       = 1'b0;
        for (int unsigned i = 0; i < G_NUM_DMIS; i++) begin
            if (i_master_dmi_req[i]) begin
                dmi_req_idx_d   = i;
                dmi_req_d       = 1'b1;
            end
        end
    end

    always_ff @( posedge clk_sys or posedge rst ) begin : dmi_master_req_reg_proc
        if (rst) begin
            dmi_req_q <=  1'b0;
        end
        else begin
            dmi_req_q <= dmi_req_d;
        end
    end

    always_ff @( posedge clk_sys or posedge rst ) begin : dmi_slave_gnt_reg_proc
        if (rst) begin
            dmi_gnt_q <=  1'b0;
        end
        else begin
            dmi_gnt_q <= i_slave_dmi_gnt;
        end
    end

    assign dmi_capture_ce    = (dmi_req_d & !dmi_req_q) | (!i_slave_dmi_gnt & dmi_gnt_q);

    assign dmi_address_d     = i_master_dmi_address  [dmi_req_idx_d];
    assign dmi_opcode_d      = i_master_dmi_opcode   [dmi_req_idx_d];

    always_ff @( posedge clk_sys or posedge rst ) begin : dmi_master_sigs_reg_proc
        if (rst) begin
            dmi_opcode_q    <= 4'h0;
            dmi_address_q   <= 32'h0000_0000;
            dmi_req_idx_q   <= '0;
        end
        else if (dmi_capture_ce) begin
            dmi_opcode_q    <= dmi_opcode_d;
            dmi_address_q   <= dmi_address_d;
            dmi_req_idx_q   <= dmi_req_idx_d;
        end
    end

    assign o_slave_dmi_req_idx      = dmi_req_idx_q;
    assign o_slave_dmi_address      = dmi_address_q;
    assign o_slave_dmi_opcode       = dmi_opcode_q;
    assign o_slave_dmi_req          = i_master_dmi_req[dmi_req_idx_q] & dmi_req_q;

    // DMI wdata are registerd in mctrl_datapath if opcode == read
    assign o_slave_dmi_wdata        = i_master_dmi_wdata [dmi_req_idx_q];

    always_comb begin : dmi_master_out_sigs_gate_proc
        for (int unsigned i = 0; i < G_NUM_DMIS; i++) begin
            if (i == dmi_req_idx_q) begin
                o_master_dmi_gnt[i]     = i_slave_dmi_gnt;
                o_master_dmi_error[i]   = i_slave_dmi_error;
                o_master_dmi_rdata[i]   = i_slave_dmi_rdata;
            end
            else begin
                o_master_dmi_gnt[i]     = 1'b0;
                o_master_dmi_error[i]   = 1'b0;
                o_master_dmi_rdata[i]   = 32'h0000_0000;
            end
        end
    end
    
endmodule