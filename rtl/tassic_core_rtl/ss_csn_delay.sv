    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SS Chip select delayer - Behavioral model
    ///////////////////////////////////////////////////////////////////////////////////////////////

    module ss_csn_delay (
        input logic clk_sys,
        input logic ss_csn,
        output logic ss_csn_delayed
    );

    logic [15:0] delay;

    assign delay[0] = ss_csn;

    genvar i;
    for (i=0; i<15; i++) begin : delay_line_gen
        delay_line_1 delay_line_1_inst (
            .data_in    (delay[i]),
            .data_out   (delay[i+1])
        );
    end

    assign ss_csn_delayed = delay[15];

    endmodule
