/**************************************************************************************************
** AND clock gate
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module clk_gate_or #(
    parameter G_FPGA_TYPE = "BUFG"  // bypass clock gate for FPGA target
) (
        input  logic clk_in,
        input  logic clk_en,

        output logic clk_out
    );

    // Note:
    //  System Verilog implementation needs no delta*cycle glitches protection due to scheduler!

    /**********************************************************************************************
    ** Gating itself
    **********************************************************************************************/
    always_comb
    begin
        clk_out = (!clk_en) | clk_in;
    end

    // The check verifies that with OR gating, enable signal does not change upon falling
    // edge of clock, it shall change around rising edge of clock. With OR gating, enable
    // shall change after rising edge and destination flip flop shall be clocked on falling edge!

// synthesis translate_off
`ifndef TS_CMN_BLOCKS_SYNTHESIS

    specify
        specparam setup = 10;
        specparam hold = 10;

        $setup(negedge clk_in, clk_en, setup);
        $hold(negedge clk_in, clk_en, hold);
    endspecify

`endif
// synthesis translate_on

endmodule