/**************************************************************************************************
* SPECT - DTPH - Flag Register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module spect_flag_reg
    import spect_pkg::*;
    import spect_dtph_pkg::*;
(
    input  logic        clk_sys     ,
    input  logic        rst         ,

    input  logic        i_flag      ,
    output logic        o_flag      ,

    input  logic        i_we        ,

    input  logic        i_prchg_en  ,
    input  logic        rubbish
);

    logic ce;
    logic d;

    assign ce = i_we | i_prchg_en;
    assign d = (i_prchg_en == 1'b1) ? rubbish : i_flag;

    tr_maj_reg_ce tr_maj_inst (
        .clk        (clk_sys)   ,
        .rst        (rst)       ,
        .clk_en     (ce)        ,
        .data_in    (d)         ,
        .data_out   (o_flag)
    );

endmodule