/**************************************************************************************************
* TSMBIST - Interrupt Handler
*
*   -   Sets interrupt when conditions are fulfuled.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_interrupt_handler (
        input   logic       i_done,
        input   logic       i_done_en,
        input   logic       i_paused,
        input   logic       i_paused_en,
        output  logic       o_int
    );

    assign o_int = (i_done & i_done_en) | (i_paused & i_paused_en);
    
endmodule