/**************************************************************************************************
* MAC and destroy - RANDOM1, PREV_RANDOM_VALUE register
*
* Decription:
*       Holds random values RANDOM1 and PREV_RANDOM_NUMBER.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module macandd_random_1_2_register import macandd_pkg::*; (

        // Reset and clock
        input  logic                            clk_sys_stealed,
        input  logic                            rst,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        //////////////////////////////////////////////////////////////////////////////////////////

        // Data input from flash memory
        input  logic [31:0]                     macandd_flash_read_data,    

        // Random number from RNG
        input  logic [31:0]                     macandd_rng_val,

        // Output values
        output logic [31:0]                     random_1_val,
        output logic [31:0]                     prev_random_number,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        //////////////////////////////////////////////////////////////////////////////////////////
        // Clock enables for individual registers
        input  logic                            random_1_val_ce,
        input  logic                            prev_random_number_ce
    );


    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            random_1_val <= 32'h00000000;
            prev_random_number <= 32'h00000000;
        end else begin
            
            // Newly requested RANDOM1
            if (random_1_val_ce) begin
                random_1_val <= macandd_rng_val;
            end

            // Buffering of previous random number value into "prev_random_number"
            if (prev_random_number_ce) begin
                prev_random_number <= macandd_flash_read_data;
            end
        end
    end

endmodule