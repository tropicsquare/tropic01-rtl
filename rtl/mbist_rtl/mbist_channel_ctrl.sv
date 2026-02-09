/**************************************************************************************************
* TSMBIST - Channel Controller
*
*   -   Controlls chip enable signals and channel enable signals for all channels.
*
*   -   o_channel_en[I] = 1 if channel I is active => the channel is selected for the test and
*       current address is within the addres range of the channel.
*
*   -   Sets o_cs for particular channel if the channel is active and chip select is
*       enabled by mbist controller.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_channel_ctrl #(
        parameter   int                 G_NUM_CHANNELS,
        parameter   int                 G_MEM_DEPTHS [G_NUM_CHANNELS],
        parameter   int                 G_ADDR_WIDTH
    )(
        input       logic [G_ADDR_WIDTH : 0]            i_addr,
        input       logic                               i_en,
        input       logic [G_NUM_CHANNELS-1 : 0]        i_channel_sel,
        output      logic [G_NUM_CHANNELS-1 : 0]        o_cs,
        output      logic [G_NUM_CHANNELS-1 : 0]        o_channel_en
    );

    logic [G_NUM_CHANNELS-1 : 0]    en;

    genvar chnl;
    generate
        for (chnl = 0; $unsigned(chnl) < G_NUM_CHANNELS; chnl++ ) begin
            assign en[chnl] = ( i_addr < G_MEM_DEPTHS[chnl] & i_channel_sel[chnl] );
            assign o_cs[chnl] = en[chnl] & i_en;
        end
    endgenerate

    assign o_channel_en = en;

endmodule