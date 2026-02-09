/**************************************************************************************************
** GIT Hash cell - Converts TS_GIT_HASH_CELL_INPUT define to 32 bit metal value.
**
** WARNING: TS_GIT_HASH_CELL_INPUT needs to be defined by compilation flow that uses this source
**          file! It shall correspond to GIT hash value of underlying repository!
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module socctrl_git_hash(
        output logic [31:0] git_hash
    );

`ifndef TS_GIT_HASH_CELL_INPUT

    initial
    begin
        $fatal("TS_GIT_HASH_CELL_INPUT define is not defined but git_hash_cell is used!");
    end

`else

    localparam logic [31:0] G_GIT_HASH = 32'h`TS_GIT_HASH_CELL_INPUT;

    mopt_vect #(
        .G_WIDTH  (32),
        .G_VALUE  (G_GIT_HASH)
    ) mopt_vect_inst (
        .mopt_val (git_hash)
    );

`endif

endmodule