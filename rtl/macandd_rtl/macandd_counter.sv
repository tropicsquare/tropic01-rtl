/**************************************************************************************************
* MAC and destroy - Counter
*
* Decription:
*       Counts events/duration in MAC-and-Destroy sequence (e.g. number of loaded data words).
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module macandd_counter import macandd_pkg::*; (

        // Reset and clock
        input   logic                           clk_sys_stealed,
        input   logic                           rst,

        // Control signals
        input  logic                            counter_ce,
        input  logic                            counter_clr,
        input  logic [5:0]                      counter_threshold,

        // Status signals
        output logic                            counter_expired,
        output logic [5:0]                      counter_val,
        output logic                            err_counter
    );

    logic [5:0]                                 counter_d;
    logic [5:0]                                 counter_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next value of counter
    ///////////////////////////////////////////////////////////////////////////////////////////////    
    always_comb
    begin
        if (counter_clr) begin
            counter_d = 6'b000000;
        end else begin
            counter_d = counter_q + 1;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Counter register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tr_maj_edet_reg_ce_vect #(
        .G_RESET_VALUE      (6'b000000),
        .G_WIDTH            (6)
    ) tr_maj_edet_reg_ce_vect_inst (
        .clk                (clk_sys_stealed),
        .rst                (rst),
        .clk_en             (counter_ce),

        .data_in            (counter_d),
        .data_out           (counter_q),

        .err_out            (err_counter)
    );
    
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Counter expired register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            counter_expired <= 1'b0;
        end else begin
            if (counter_ce) begin
                if (counter_d >= counter_threshold) begin
                    counter_expired <= 1'b1;
                end else begin
                    counter_expired <= 1'b0;
                end
            end
        end       
    end

    assign counter_val = counter_q;

endmodule