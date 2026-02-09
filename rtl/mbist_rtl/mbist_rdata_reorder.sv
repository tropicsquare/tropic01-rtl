/**************************************************************************************************
* TSMBIST - Read Data Reorder
*
*   -   Reorderes 1D Read Data (contains conacatenated rdata of all channels) in to 2D array
*       of dimensions G_NUM_CHANNELS x G_MEM_WIDTH_MAX.
*
*   -   Reaorederd Data [I] contains rdata of Ith channel widend with 0 to width of G_MEM_WIDTH_MAX
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_rdata_reorder import mbist_pkg::*; #(
        parameter   int                                 G_NUM_CHANNELS,
        parameter   int                                 G_MEM_WIDTHS [G_NUM_CHANNELS],
        parameter   int                                 G_MEM_WIDTH_SUM,
        parameter   int                                 G_MEM_WIDTH_MAX
    )(
        input       logic [G_MEM_WIDTH_SUM-1 : 0]       i_rdata,
        output      logic [G_MEM_WIDTH_MAX-1 : 0]       o_rdata_reordered [G_NUM_CHANNELS-1 : 0]
    );

    int lwidx [G_NUM_CHANNELS-1:0];

    genvar chnl;
    generate
        for (chnl = 0; chnl < G_NUM_CHANNELS; chnl++) begin
            if (chnl == 0)
                assign lwidx[chnl] = 0;
            else
                assign lwidx[chnl] = lwidx[chnl-1] + G_MEM_WIDTHS[chnl-1];

            always_comb begin
                o_rdata_reordered[chnl] = i_rdata[lwidx[chnl] +: G_MEM_WIDTHS[chnl]];
            end
        end
    endgenerate

endmodule