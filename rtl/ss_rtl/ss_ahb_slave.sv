/**************************************************************************************************
* Serial subsystem - AHB slave
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ss_ahb_slave import ss_pkg::*; #(
        parameter int G_FLAT_REQQ_ADDR_SIZE = 6,
        parameter int G_FLAT_RSPQ_ADDR_SIZE = 6
    )(
        // Clocks and resets
        input logic                              clk_sys,
        input logic                              rst,

        // AHB interface
        input  logic                             ahb_hsel,
        input  logic                             ahb_hwrite,
        input  logic [15:0]                      ahb_haddr,
        input  logic [2:0]                       ahb_hsize,
        input  logic [31:0]                      ahb_hwdata,
        input  logic [1:0]                       ahb_htrans,
        input  logic                             ahb_hready,

        output logic [31:0]                      ahb_hrdata,
        output logic                             ahb_hready_out,

        // Register map AHB decoded
        output logic                             ahb_hsel_reg_map,
        input  logic                             ahb_hready_reg_map,
        input  logic [31:0]                      ahb_hrdata_reg_map,

        // Flat Request queue access interface
        output logic [G_FLAT_REQQ_ADDR_SIZE-1:0] reqq_flat_addr,
        output logic                             reqq_flat_read,
        input  logic [31:0]                      reqq_read_data,

        // Flat Response queue access interface
        output logic [G_FLAT_RSPQ_ADDR_SIZE-1:0] rspq_flat_addr,
        output logic                             rspq_flat_write,
        output logic [31:0]                      rspq_flat_write_data
    );

    // Internal chip-selects and their registered versions
    logic        ahb_hsel_reqq_flat;
    logic        ahb_hsel_rspq_flat;

    logic        ahb_hsel_reg_map_q;
    logic        ahb_hsel_reqq_flat_q;
    logic        ahb_hsel_rspq_flat_q;

    // Ready indication from each slave
    logic        ahb_hready_reqq;
    logic        ahb_hready_rspq;

    // Read data from each slave
    logic [31:0] hrdata_flat_rspq;

    logic [31:0] ahb_hrdata_reqq_flat;

    /**********************************************************************************************
     **********************************************************************************************
     * AHB Master to Slave logic
     **********************************************************************************************
     *********************************************************************************************/

    /**********************************************************************************************
     * HADDR decode + gating by HSEL
     *      0x0000 - 0x0FFF - Decode address on AHB
     *      0x1000 - 0x1FFF - Request queue direct access
     *      0x2000 - 0x2FFF - Response queue direct access
     *********************************************************************************************/
    always_comb
    begin
        ahb_hsel_reg_map = 1'b0;
        ahb_hsel_reqq_flat = 1'b0;
        ahb_hsel_rspq_flat = 1'b0;

        if (ahb_hsel) begin

            if (ahb_haddr >= 16'h0000 && ahb_haddr <= C_SS_LAST_REG)
                ahb_hsel_reg_map = 1'b1;

            if (ahb_haddr >= 16'h1000 && ahb_haddr <= 16'h1FFF)
                ahb_hsel_reqq_flat = 1'b1;

            if (ahb_haddr >= 16'h2000 && ahb_haddr <= 16'h2FFF)
                ahb_hsel_rspq_flat = 1'b1;
        end
    end

    /**********************************************************************************************
     * AHB chip select registering
     *********************************************************************************************/
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            ahb_hsel_reg_map_q <= 1'b0;
            ahb_hsel_reqq_flat_q <= 1'b0;
            ahb_hsel_rspq_flat_q <= 1'b0;

        end else if (ahb_hready) begin
            ahb_hsel_reg_map_q <= ahb_hsel_reg_map;
            ahb_hsel_reqq_flat_q <= ahb_hsel_reqq_flat;
            ahb_hsel_rspq_flat_q <= ahb_hsel_rspq_flat;
        end
    end

    /**********************************************************************************************
     * Bridge to RAM interface for Flat Request Queue access
     *********************************************************************************************/
    ahb_to_ram_sp_reg_rd #(
        .G_ADDR_WIDTH(G_FLAT_RSPQ_ADDR_SIZE)
    ) ahb_to_ram_sp_reg_rd_reqq_flat_inst (
        // Clock and Reset
        .clk                (clk_sys),
        .rst                (rst),

        // AHB bus
        .hsel               (ahb_hsel_reqq_flat),
        .hwrite             (ahb_hwrite),
        .haddr              (ahb_haddr[G_FLAT_REQQ_ADDR_SIZE+1:2]),
        .hwdata             (ahb_hwdata),
        .hrdata             (ahb_hrdata_reqq_flat),
        .hsize              (ahb_hsize),
        .hready_in          (ahb_hready),
        .hready             (ahb_hready_reqq),

        // RAM Interface
        .ram_write          (),                   // No write to Request Queue
        .ram_read           (reqq_flat_read),
        .ram_address        (reqq_flat_addr),
        .ram_write_data     (),              // No write to Request Queue
        .ram_read_data      (reqq_read_data)
    );


    /**********************************************************************************************
     * Bridge to RAM interface for Flat Response Queue access
     *********************************************************************************************/
    ahb_to_ram_sp_reg_rd #(
        .G_ADDR_WIDTH(G_FLAT_RSPQ_ADDR_SIZE)
    ) ahb_to_ram_sp_reg_rd_rspq_flat_inst (
        // Clock and Reset
        .clk                (clk_sys),
        .rst                (rst),

        // AHB bus
        .hsel               (ahb_hsel_rspq_flat),
        .hwrite             (ahb_hwrite),
        .haddr              (ahb_haddr[G_FLAT_RSPQ_ADDR_SIZE+1:2]),
        .hwdata             (ahb_hwdata),
        .hrdata             (),
        .hsize              (ahb_hsize),
        .hready_in          (ahb_hready),
        .hready             (ahb_hready_rspq),

        // RAM Interface
        .ram_write          (rspq_flat_write),
        .ram_read           (),                       // No read from Response Queue
        .ram_address        (rspq_flat_addr),
        .ram_write_data     (rspq_flat_write_data),
        .ram_read_data      (32'h00000000)            // No read from Response Queue
    );


    /**********************************************************************************************
     **********************************************************************************************
     * AHB Slave to Master logic
     **********************************************************************************************
     *********************************************************************************************/

    /**********************************************************************************************
     * HREADY indication
     *********************************************************************************************/
    assign ahb_hready_out = (ahb_hsel_reg_map_q) ? ahb_hready_reg_map :
                            (ahb_hsel_reqq_flat_q) ? ahb_hready_reqq :
                            (ahb_hsel_rspq_flat_q) ? ahb_hready_rspq :
                            1'b1;


    /**********************************************************************************************
     * Read data muxing
     *********************************************************************************************/
    always_comb
    begin
        if (ahb_hsel_reg_map_q) begin
            ahb_hrdata = ahb_hrdata_reg_map;
        end else if (ahb_hsel_reqq_flat_q) begin
            ahb_hrdata = ahb_hrdata_reqq_flat;
        end else begin
            ahb_hrdata = 32'h00000000;
        end
    end

endmodule