/**************************************************************************************************
* SPECT - DTPH - Data register for KBUS and MEME interface
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module spect_ifc_reg (
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic        clk_sys         ,
    input  logic        rst             ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Data Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [31:0] i_data          ,
    input  logic        i_en            ,
    input  logic        i_prchg_en      ,
    output logic [31:0] o_data          ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Rubbish Input
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [31:0] rubbish
);

    logic [31:0] d_data;
    logic [31:0] r_data;

    assign d_data = (i_prchg_en == 1'b1) ? rubbish : i_data;

    always_ff @( posedge clk_sys or posedge rst ) begin : ifc_reg_proc
        if (rst) begin
            r_data <= '0;
        end
        else if (i_en) begin
            r_data <= d_data;
        end
    end

    assign o_data = r_data;

endmodule