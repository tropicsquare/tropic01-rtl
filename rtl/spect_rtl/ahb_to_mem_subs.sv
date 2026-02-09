/**************************************************************************************************
* SPECT - AHB to Memory Subsystem
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  Makes an interface between external AHB bus running on clk_sys and SPECT Memory Subsystem running
*  on clk_sys_stealed.
*
**************************************************************************************************/

module ahb_to_mem_subs
    import spect_pkg::*;
(
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                    clk_sys,
    input  logic                    rst,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // AHB Bus
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                    hsel,
    input  logic                    hwrite,
    input  logic [C_ADDR_WIDTH-1:0] haddr,
    input  logic [31:0]             hwdata,
    output logic [31:0]             hrdata,
    input  logic [2:0]              hsize,
    input  logic                    hready_in,
    output logic                    hready,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // RAM Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    output logic [C_ADDR_WIDTH-1:0] o_ahb2ms_address,
    output logic                    o_ahb2ms_write,
    output logic                    o_ahb2ms_read,
    output logic [31:0]             o_ahb2ms_write_data,
    input  logic [31:0]             i_ahb2ms_read_data,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Handshake Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    output logic                    o_ahb2ms_req,
    input  logic                    i_ahb2ms_gnt
);

    typedef enum logic [1:0] {
        ST_AHB2MS_IDLE,
        ST_AHB2MS_SET_MS_REQ,
        ST_AHB2MS_WAIT_ON_GNT0,
        ST_AHB2MS_XXX
    } state_t;

    state_t curr_state;
    state_t next_state;

    logic [C_ADDR_WIDTH-1:0]    r_haddr;
    logic                       r_hwrite;
    logic                       s_sample;

    logic                       r_write;
    logic                       d_write;

    logic                       r_read;
    logic                       d_read;

    logic                       d_req;
    logic                       r_req;

    // Data assign
    assign o_ahb2ms_write_data  = hwdata;
    assign hrdata               = i_ahb2ms_read_data;

    // Sampling of HWRITE
    always_ff @(posedge clk_sys or posedge rst) begin : hwrite_sample_reg_proc
        if (rst) begin
            r_hwrite <= 1'b0;
        end
        else if (s_sample) begin
            r_hwrite <= hwrite;
        end
    end

    // Sampling of ADDRESS
    always_ff @(posedge clk_sys or posedge rst) begin : address_sample_reg_proc
        if (rst) begin
            r_haddr <= '0;
        end
        else if (hready_in & s_sample) begin
            r_haddr <= haddr;
        end
    end

    assign o_ahb2ms_address = r_haddr;

    // Request Output Register
    always_ff @(posedge clk_sys or posedge rst) begin : request_reg_proc
        if (rst) begin
            r_req <= 1'b0;
        end
        else begin
            r_req <= d_req;
        end
    end

    assign o_ahb2ms_req = r_req;

    // Read Sample Register
    always_ff @(posedge clk_sys or posedge rst) begin : read_reg_proc
        if (rst) begin
            r_read <= 1'b0;
        end
        else begin
            r_read <= d_read;
        end
    end

    assign o_ahb2ms_read = r_read;

    // Write Sample Register
    always_ff @(posedge clk_sys or posedge rst) begin : write_reg_proc
        if (rst) begin
            r_write <= 1'b0;
        end
        else begin
            r_write <= d_write;
        end
    end

    assign o_ahb2ms_write = r_write;

    // State Register
    always_ff @(posedge clk_sys or posedge rst) begin : state_reg_proc
        if (rst) begin
            curr_state <= ST_AHB2MS_IDLE;
        end else begin
            curr_state <= next_state;
        end
    end

    // FSM: Next State Logic
    always_comb begin : fsm_transition_proc
        next_state = curr_state;
        case (curr_state)
            ST_AHB2MS_IDLE: begin
                if (hsel) begin
                    next_state = ST_AHB2MS_SET_MS_REQ;
                end
            end

            ST_AHB2MS_SET_MS_REQ: begin
                if (i_ahb2ms_gnt) begin
                    next_state = ST_AHB2MS_WAIT_ON_GNT0;
                end
            end

            ST_AHB2MS_WAIT_ON_GNT0: begin
                if (!i_ahb2ms_gnt) begin
                    next_state = ST_AHB2MS_IDLE;
                end
            end

            default: begin
                next_state = ST_AHB2MS_XXX;
            end
        endcase
    end

    // FSM: Output Logic
    always_comb begin : fsm_output_proc
        case (curr_state)
            ST_AHB2MS_IDLE: begin
                hready      = 1'b1;
                s_sample    = 1'b1;
                d_req       = 1'b0;
                d_read      = 1'b0;
                d_write     = 1'b0;
            end

            ST_AHB2MS_SET_MS_REQ: begin
                hready      = 1'b0;
                s_sample    = 1'b0;
                d_req       = 1'b1;
                d_read      = ~r_hwrite;
                d_write     =  r_hwrite;
            end

            ST_AHB2MS_WAIT_ON_GNT0: begin
                hready      = ~i_ahb2ms_gnt;
                s_sample    = 1'b0;
                d_req       = 1'b0;
                d_read      = 1'b0;
                d_write     = 1'b0;
            end

            default: begin
                hready      = 1'bx;
                s_sample    = 1'bx;
                d_req       = 1'bx;
                d_read      = 1'bx;
                d_write     = 1'bx;
            end
        endcase
    end

endmodule