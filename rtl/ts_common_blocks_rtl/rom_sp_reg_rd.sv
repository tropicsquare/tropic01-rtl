/**************************************************************************************************
** Single port ROM with registered read
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module rom_sp_reg_rd #(
        parameter int       G_DATA_WIDTH    = 32,
        parameter int       G_DEPTH         = 256,
        parameter int       G_ADDR_WIDTH    = 8,
        // Explicit "string" type must not be used for parameter due to missing support in Vivado!
        parameter           G_PRELOAD_FILE  = ""
    )(
        input  logic                        clk,
        input  logic [G_ADDR_WIDTH - 1 : 0] address,
        input  logic                        read,
        output logic [G_DATA_WIDTH - 1 : 0] data_out
    );

    logic[G_DATA_WIDTH - 1 : 0] mem[0 : G_DEPTH - 1];
    
    /**********************************************************************************************
    ** ROM initializations
    **********************************************************************************************/
    initial
    begin
        $readmemh(G_PRELOAD_FILE, mem);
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