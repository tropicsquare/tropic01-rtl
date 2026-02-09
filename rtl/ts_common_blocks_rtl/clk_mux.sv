/**************************************************************************************************
** Clock multiplexor - Balanced delay
**
** !!! WARNING: NOT GLITCH FREE !!!
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module clk_mux #(
        // Has no effect in RTL implementation, only to keep interface the same as for FPGA
        parameter G_FPGA_TYPE = "LOGIC"
    )(
        input  logic a,
        input  logic b,
        input  logic sel,

        output logic y
    );

    // Note: This mux is not intended to be synthesized on ASIC. Instead,
    //       technology specific clock mux cell shall be placed!!

    // Note: This RTL model propagates X even with X-optimistic simulation.

    // Note: If synthesized (despite the warning not to do it), then this
    //       description might not infer mux cell without further pragmas!

    always_comb
    begin
        if (sel == 1'b0) begin
            y = a;
        end else if (sel == 1'b1) begin
            y = b;
        end else begin
            y = 1'bX;
        end
    end

endmodule