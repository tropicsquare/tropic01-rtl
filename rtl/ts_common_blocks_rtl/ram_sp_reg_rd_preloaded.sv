/**************************************************************************************************
** Single port RAM wit registered read
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ram_sp_reg_rd_preloaded #(
        parameter int                       G_DATA_WIDTH    = 32,
        parameter int                       G_DEPTH         = 256,
        parameter int                       G_ADDR_WIDTH    = 8,
        parameter string                    G_PRELOAD_FILE  = ""
    )(
        input  logic                        clk,
        input  logic [G_DATA_WIDTH - 1 : 0] data_in,
        input  logic [G_ADDR_WIDTH - 1 : 0] address,
        input  logic                        write,
        input  logic                        read,
        output logic [G_DATA_WIDTH - 1 : 0] data_out
    );

    logic [G_DATA_WIDTH - 1 : 0] mem[0 : G_DEPTH - 1];

    /**********************************************************************************************
    ** RAM preload
    **********************************************************************************************/
    initial
    begin
        $readmemh(G_PRELOAD_FILE, mem);
    end

    /**********************************************************************************************
    ** Write port
    **********************************************************************************************/
    // Note: Use `always` instead of `always_ff` on purpose to avoid memory init via cross module
    //       reference !!
    always @(posedge clk)
    begin
        if (write) begin
            mem[address] <= data_in;
        end
    end

    /**********************************************************************************************
    ** Read port
    **********************************************************************************************/
    always_ff @(posedge clk)
    begin
        if (read) begin
            data_out <= mem[address];
        end
    end

endmodule