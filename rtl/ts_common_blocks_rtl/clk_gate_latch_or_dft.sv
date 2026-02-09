/**************************************************************************************************
** Latch + OR clock gate with DFT support
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module clk_gate_latch_or_dft #(
    parameter G_FPGA_TYPE = "BUFG"  // bypass clock gate for FPGA target
) (
        input  logic clk_in,
        input  logic clk_en,
        input  logic tst_en,

        output logic clk_out
    );

    logic clk_en_q;

    // Note:
    //  System Verilog implementation needs no delta*cycle glitches protection due to scheduler!

    /**********************************************************************************************
    ** Latching clock enable
    **********************************************************************************************/
    always_latch
    begin
        if (clk_in == 1'b1) begin
            clk_en_q = !(clk_en | tst_en);
        end
    end

    /**********************************************************************************************
    ** Gating itself
    **********************************************************************************************/
    always_comb
    begin
        clk_out = clk_en_q | clk_in;
    end

    /**********************************************************************************************
    ** Assertions
    **********************************************************************************************/

    // This check is self-verification code only! It makes sure that design which integrates this
    // clock gating cell properly drives its clock enable signal! It shall not be synthesize (it
    // is not synthesizable code)!

    // The block should be ignored by synthesis tool thanks to // synthesis translate_off pragma!
    // If that does not help, define TS_CMN_BLOCKS_SYNTHESIS as macro and the code will be
    // conditionally not compile!

    // The check verifies that with Latch+OR gating, enable signal does not change upon rising
    // edge of clock, it shall change around rising edge of clock. With Latch+OR gating, enable
    // shall change after falling edge and destination flip flop shall be clocked on falling edge!

// synthesis translate_off
`ifndef TS_CMN_BLOCKS_SYNTHESIS

    specify
        specparam setup = 10;
        specparam hold = 10;

        $setup(clk_en, posedge clk_in, setup);
        $hold(clk_en, posedge clk_in, hold);
    endspecify

`endif
// synthesis translate_on

endmodule