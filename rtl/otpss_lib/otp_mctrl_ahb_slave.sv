/**************************************************************************************************
* OTP Subsystem Main Controller -- AHB Slave
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module otpss_mctrl_ahb_slave import otpss_pkg::*; (
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                    clk_sys                     ,
    input  logic                    rst                         ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AHB Interface (slave, read only, controll only)
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                    i_ahb_hsel                  ,
    input  logic                    i_ahb_hwrite                ,
    input  logic [12:0]             i_ahb_haddr                 ,
    output logic                    o_ahb_hready                ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Memory Interface (master, read only, controll only)
    ///////////////////////////////////////////////////////////////////////////////////////////
    output logic [12:0]             o_addr                      ,
    output logic                    o_req                       ,
    input  logic                    i_gnt                       ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // OTPSS Opeartion Mode
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [2:0]              i_opmode
);

    typedef enum logic [1:0] {
        S_IDLE          ,
        S_REQ           ,
        S_GNT
    } t_ahb_state;

    t_ahb_state         curr_state;
    t_ahb_state         next_state;
    logic               state_ce;

    logic [12:0]        haddr_q;
    logic               ahb_read_req;

    logic               hready_q;
    logic               hready_set;
    logic               hready_clr;

    assign ahb_read_req = (
        i_ahb_hsel      == 1'b1 &&
        i_ahb_hwrite    == 1'b0 &&
        i_opmode        != OTPSS_DEEP_STANDBY
    ) ? 1'b1 : 1'b0;

    always_ff @( posedge clk_sys or posedge rst ) begin : haddr_reg_proc
        if (rst) begin
            haddr_q <= '0;
        end
        else if (ahb_read_req) begin
            haddr_q <= i_ahb_haddr;
        end
    end

    always_ff @( posedge clk_sys or posedge rst ) begin : hready_reg_proc
        if (rst) begin
            hready_q <= 1'b1;
        end
        else if (hready_set) begin
            hready_q <= 1'b1;
        end
        else if (hready_clr) begin
            hready_q <= 1'b0;
        end
    end

    assign o_addr       = haddr_q;
    assign o_ahb_hready = hready_q;

    always_ff @( posedge clk_sys or posedge rst ) begin : ahb_slave_state_reg_proc
        if (rst) begin
            curr_state <= S_IDLE;
        end
        else if (state_ce) begin
            curr_state <= next_state;
        end
    end

    always_comb begin : ahb_slave_next_state_proc
        next_state      = curr_state;

        state_ce        = 1'b1;
        o_req           = 1'b0;
        hready_set      = 1'b0;
        hready_clr      = 1'b0;

        case (curr_state)
            S_IDLE : begin
                next_state      = S_REQ;

                if (!ahb_read_req) begin
                    state_ce    = 1'b0;
                end
                else begin
                    hready_clr  = 1'b1;
                end
            end
            S_REQ : begin
                next_state      = S_GNT;

                o_req           = 1'b1;

                if (!i_gnt) begin
                    state_ce    = 1'b0;
                end
            end
            S_GNT : begin
                next_state      = S_IDLE;

                o_req           = 1'b0;

                if (i_gnt) begin
                    state_ce    = 1'b0;
                end
                else begin
                    hready_set  = 1'b1;
                end
            end
        endcase
    end

endmodule