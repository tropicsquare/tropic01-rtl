/**************************************************************************************************
* MAC and destroy - Key register
*
* Description:
*       Register to hold result of MAC-And-Destroy sequence.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module macandd_result_register import macandd_pkg::*; (

        //////////////////////////////////////////////////////////////////////////////////////////
        // Reset and clock
        //////////////////////////////////////////////////////////////////////////////////////////
        input  logic                              clk_sys_stealed,
        input  logic                              rst,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Register map configuration
        //////////////////////////////////////////////////////////////////////////////////////////
        // CONFIG register
        input  logic [7:0]                        config_fail,
        input  logic [7:0]                        config_ok,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        //////////////////////////////////////////////////////////////////////////////////////////

        // Result register content
        output logic [7:0]                        result_byte,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        //////////////////////////////////////////////////////////////////////////////////////////
        input  logic                              result_set_fail,
        input  logic                              result_set_ok
    );

    logic [7:0]     result_reg_d;
    logic [7:0]     result_reg_q;

    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            result_reg_q <= 8'hC3; // Default is as-if failed, does not matter indeed
        end else begin
            if (result_set_fail) begin
                result_reg_q <= config_fail;
            end else if (result_set_ok) begin
                result_reg_q <= config_ok;
            end
        end
    end

    assign result_byte = result_reg_q;

endmodule