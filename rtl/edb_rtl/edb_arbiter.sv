/**************************************************************************************************
* EDB - Arbiter
*
*   -   chooses an active channel with the lowest index among all channels that have requested 
*       for the entropy
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module edb_arbiter import edb_pkg::*;#(
        parameter int                                       G_NUM_RBUS_SLAVES,
        parameter logic                                     P_ONE = 0
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                                        clk_sys,
        input  logic                                        rst,
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                                        enable,
        input  logic                                        rbus_req [G_NUM_RBUS_SLAVES],

        output logic [$clog2(G_NUM_RBUS_SLAVES+P_ONE)-1:0]  channel,
        output logic                                        done
    );    


    always_comb begin 
        done = 0;
        if (enable && rbus_req[channel]) begin
            done = 1;
        end
    end

    genvar i;

    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            channel <= 0;
        end else begin 
            if (enable && !done) begin
                channel <= 0;
                for (int unsigned i = G_NUM_RBUS_SLAVES; i > 0; i--) begin
                    if (rbus_req[i-1]) begin
                        channel <= i - 1;
                    end
                end
            end
        end
    end

endmodule
