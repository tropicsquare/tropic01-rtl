/**************************************************************************************************
* TSMBIST - Address Counter
*
*   Address counter with preset and selectable direction od counting (UP or DOWN)
*   Sets o_addrcnt_atmin signal when the counter equals zero
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_addr_cnt import mbist_pkg::*; #(
        parameter int                                       G_MEM_DEPTH_MAX
    )(
        input       logic                                   clk_sys,
        input       logic                                   rst,
        // Preset
        input       logic [$clog2(G_MEM_DEPTH_MAX) : 0]     i_addrcnt_preset,
        input       logic                                   i_addrcnt_preset_en,
        // Enable and Direction
        input       logic                                   i_addrcnt_en,
        input       logic                                   i_addrcnt_dir,
        // Address
        output      logic [$clog2(G_MEM_DEPTH_MAX) : 0]     o_addrcnt,
        output      logic                                   o_addrcnt_atmin
    );

    logic [$clog2(G_MEM_DEPTH_MAX):0]       r_addr;
    logic [$clog2(G_MEM_DEPTH_MAX):0]       d_addr;
    logic                                   addrcnt_atmin;

    always_comb begin
        if ( i_addrcnt_preset_en ) begin
            d_addr = i_addrcnt_preset;
        end else if ( i_addrcnt_dir == C_UP ) begin
            d_addr = r_addr + 1;
        end else begin
            d_addr = ! addrcnt_atmin ? r_addr - 1 : '0;
        end
    end

    always_ff @(posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_addr <= '0;
        end else begin
            if ( i_addrcnt_en ) begin
                r_addr <= d_addr;
            end
        end
    end

    assign o_addrcnt        = r_addr;
    assign addrcnt_atmin    = (r_addr == 0);
    assign o_addrcnt_atmin  = addrcnt_atmin;

endmodule