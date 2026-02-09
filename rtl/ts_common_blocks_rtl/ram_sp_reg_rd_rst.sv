/**************************************************************************************************
** Single port RAM wit registered read
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ram_sp_reg_rd_rst #(
        parameter int G_DATA_WIDTH  = 32,
        parameter int G_DEPTH       = 256,
        parameter int G_ADDR_WIDTH  = 8
    )(
        input  logic                        clk,
        input  logic                        rst,
        input  logic [G_DATA_WIDTH - 1 : 0] data_in,
        input  logic [G_ADDR_WIDTH - 1 : 0] address,
        input  logic                        write,
        input  logic                        read,
        output logic [G_DATA_WIDTH - 1 : 0] data_out
    );

    logic [G_DATA_WIDTH - 1 : 0] mem[0 : G_DEPTH - 1];

    /**********************************************************************************************
    ** Write port
    **********************************************************************************************/
    // Note: Use `always` instead of `always_ff` on purpose to avoid memory init via cross module
    //       reference !!
    always @(posedge clk or posedge rst)
    begin
        if (rst) begin
            mem <= '{G_DEPTH{'{G_DATA_WIDTH{1'b0}}}};
        end else if (write) begin
            mem[address] <= data_in;
        end
    end

    /**********************************************************************************************
    ** Read port
    **********************************************************************************************/
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            data_out <= '{G_DATA_WIDTH{1'b0}};
        end else if (read) begin
            data_out <= mem[address];
        end
    end    

endmodule