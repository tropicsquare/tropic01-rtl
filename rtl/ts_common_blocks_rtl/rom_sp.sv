/**************************************************************************************************
** Single port ROM
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module rom_sp #(
        parameter int       G_DATA_WIDTH    = 32,
        parameter int       G_DEPTH         = 256,
        parameter int       G_ADDR_WIDTH    = 8,
        // Explicit "string" type must not be used for parameter due to missing support in Vivado!
        parameter           G_PRELOAD_FILE  = ""
    )(
        input  logic [G_ADDR_WIDTH - 1 : 0] address,
        output logic [G_DATA_WIDTH - 1 : 0] data_out
    );

    logic[G_DATA_WIDTH - 1 : 0] mem[0 : G_DEPTH - 1];
    
    /**********************************************************************************************
    ** ROM initializations
    **********************************************************************************************/
    initial
    begin
        $readmemh(G_PRELOAD_FILE, mem, 0, G_DEPTH);
    end

    /**********************************************************************************************
    ** Read port
    **********************************************************************************************/
    assign data_out = mem[address];

endmodule