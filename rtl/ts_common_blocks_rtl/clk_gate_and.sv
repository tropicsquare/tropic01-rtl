/**************************************************************************************************
** AND clock gate
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module clk_gate_and #(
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
        clk_out = clk_en & clk_in;
    end

    /**********************************************************************************************
    ** Assertions
    **********************************************************************************************/

    // This check is self-verification code only! It makes sure that design which integrates this
    // clock gating cell properly drives its clock enable signal! It shall not be synthesize (it
    // is not synthesizable code)!

    // The block should be ignored by synthesis tool thanks to // synthesis translate_off pragma!
    // If that does not help, define TS_CMN_BLOCKS_SYNTHESIS as macro and the code will
    // conditionally not compile!

    // The check verifies that with AND gating, enable signal does not change upon rising
    // edge of clock, it shall change around falling edge of clock. With AND gating, enable
    // shall change after falling edge and destination flip flop shall be clocked on rising edge!

// synthesis translate_off
`ifndef TS_CMN_BLOCKS_SYNTHESIS

    specify
        specparam setup = 10;
        specparam hold = 10;

        $setup(posedge clk_in, clk_en, setup);
        $hold(posedge clk_in, clk_en, hold);
    endspecify

`endif
// synthesis translate_on

endmodule