/**************************************************************************************************
** AHB to RAM memory interface decoder
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ahb_to_ram_sp_reg_rd #(
        parameter int G_ADDR_WIDTH = 10
    )(
        // Clock and Reset
        input  logic                     clk,
        input  logic                     rst,

        // AHB bus
        input  logic                     hsel,
        input  logic                     hwrite,
        input  logic [G_ADDR_WIDTH-1:0]  haddr,
        input  logic [31:0]              hwdata,
        output logic [31:0]              hrdata,
        input  logic [2:0]               hsize,
        input  logic                     hready_in,
        output logic                     hready,

        // RAM Interface
        output logic                    ram_write,
        output logic                    ram_read,
        output logic [G_ADDR_WIDTH-1:0] ram_address,
        output logic [31:0]             ram_write_data,
        input  logic [31:0]             ram_read_data
    );

    logic [G_ADDR_WIDTH-1:0]    haddr_q;

    logic                       ram_write_d;
    logic                       ram_read_d;
    logic                       ram_write_q;
    logic                       ram_read_q;

    always_comb
    begin
        ram_write_d = hsel & hwrite;
        ram_read_d = hsel & (!hwrite);
    end

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            haddr_q <= 0;
            ram_write_q <= 1'b0;
            ram_read_q <= 1'b0;
        end else begin
            // We can only enable address sampling with HREADY, not HWRITE, HSEL! If we enabled
            // this, we could cause dead-lock on read-after-write transfers.
            if (hready_in) begin
                haddr_q <= haddr;
            end

            // These must be always sampled to avoid dead-lock when stalling via hready on
            // read-after-write!
            ram_write_q <= ram_write_d;
            ram_read_q <= ram_read_d;
        end    
    end

    /**********************************************************************************************
    ** Stall on read-after write access to RAM
    **********************************************************************************************/
    always_comb
    begin
        if (ram_write_q == 1'b1 & ram_read_d == 1'b1) begin
            hready = 1'b0;
        end else begin
            hready = 1'b1;
        end
    end


    /**********************************************************************************************
    ** Propagation to outputs
    **********************************************************************************************/
    assign ram_write = ram_write_q;

    always_comb
    begin
        // Do not perform read when there is delayed write and we are stalling, no need!
        if (ram_read_d == 1'b1 & ram_write_q == 1'b0) begin
            ram_read = 1'b1;
        end else begin
            ram_read = 1'b0;
        end

        if (ram_write_q) begin
            ram_address = haddr_q;
        end else begin
            ram_address = haddr;
        end
    end


    assign ram_write_data = hwdata;
    assign hrdata = ram_read_data;

endmodule