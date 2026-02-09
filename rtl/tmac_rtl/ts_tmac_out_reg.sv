/**************************************************************************************************
* TMAC - Tropic Square implementation
*
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_tmac_out_reg (
    // Clock and synchronized reset
    input   logic           clk,
    input   logic           rst,

    // Input data and controll signals
    input   logic [15:0]    data_in,
    input   logic [3:0]     index,
    input   logic           write,

    // Output data
    output  logic [255:0]   data_out
);

    logic [15:0]   r_data [16];
    
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            for (int i = 0; i < 16; i++)
                r_data[i] <= '0;
        end else begin
            if (write) begin
                r_data[index] <= data_in; 
            end
        end
    end

    genvar i;
    generate
        for (i = 0; i < 16; i++) begin
            assign data_out[(i*16) +: 16] = {r_data[15-i][7:0], r_data[15-i][15:8]};
        end
    endgenerate

endmodule