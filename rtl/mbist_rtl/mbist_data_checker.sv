/**************************************************************************************************
* TSMBIST - Data Checker
*
*   -   Checks Read Data againts the expected data.
*
*   -   The input data are mbist_rdata reordered to 2D array G_NUM_CHANNELS x G_MEM_WIDTH_MAX.
*       See mbist_rdata_reorder.
*
*   -   Contains error vector register (error value for all channels) and register for
*       current error value (1 bit for all channels - indicates error during current
*       read transaction).
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_data_checker import mbist_pkg::*; #(
        parameter   int                             G_NUM_CHANNELS,
        parameter   int                             G_MEM_WIDTHS [G_NUM_CHANNELS],
        parameter   int                             G_MEM_WIDTH_MAX,
        parameter   int                             G_MEM_WIDTH_SUM
    )(
        input       logic                           clk_sys,
        input       logic                           rst,
        // Data to Check
        input       logic [G_MEM_WIDTH_MAX-1 : 0]   i_dtch_expdata_wide,
        input       logic [G_MEM_WIDTH_MAX-1 : 0]   i_dtch_rdata_reordered [G_NUM_CHANNELS-1 : 0],
        input       logic [G_NUM_CHANNELS-1 : 0]    i_dtch_channel_en,
        // Error Vectors
        input       logic                           i_dtch_update,
        input       logic                           i_dtch_clr,
        output      logic [G_NUM_CHANNELS-1 : 0]    o_dtch_err_vec,
        output      logic                           o_dtch_err
    );

    logic   [G_NUM_CHANNELS-1 : 0]  curr_err_vec;
    logic   [G_NUM_CHANNELS-1 : 0]  d_err_vec;
    logic   [G_NUM_CHANNELS-1 : 0]  r_err_vec;

    logic                           d_err;
    logic                           r_err;

    genvar chnl;
    generate
        for ( chnl = 0; chnl < G_NUM_CHANNELS; chnl++ ) begin
            always_comb begin
                if ( i_dtch_clr ) begin
                    curr_err_vec[chnl] = '0;
                end else begin
                    // check the channel rdata with i_dtch_expdata_wide of width of the current channel
                    if ( i_dtch_channel_en[chnl] ) begin
                        if (i_dtch_rdata_reordered[chnl][G_MEM_WIDTHS[chnl]-1:0] ==
                            i_dtch_expdata_wide[G_MEM_WIDTHS[chnl]-1:0])
                        begin
                            curr_err_vec[chnl] = 1'b0;
                        end else begin
                            curr_err_vec[chnl] = 1'b1;
                        end
                    end else begin
                        curr_err_vec[chnl] = 1'b0;
                    end
                end
            end
        end
    endgenerate

    assign d_err_vec = i_dtch_clr ? '0 : (curr_err_vec | r_err_vec);

    always_ff @( posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_err_vec <= '0;
        end else begin
            if ( i_dtch_update ) begin
                r_err_vec <= d_err_vec;
            end
        end
    end

    assign d_err = i_dtch_clr ? '0 : !(curr_err_vec == '0);

    always_ff @( posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_err <= 1'b0;
        end else begin
            if ( i_dtch_update ) begin
                r_err <= d_err;
            end
        end
    end

    assign o_dtch_err_vec = r_err_vec;
    assign o_dtch_err = r_err;

endmodule