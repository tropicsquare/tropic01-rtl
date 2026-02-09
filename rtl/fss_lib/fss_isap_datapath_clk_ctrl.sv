/**************************************************************************************************
* ISAP Datapath - Clock controller
*
* Implements clock gating for ISAP Core and Datapath Routing.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_isap_datapath_clk_ctrl import ts_isap_k_128_pkg::*; import fss_pkg::*;(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            rst                     ,
        input  logic            clk_sys_stealed         ,
        output logic            clk_sys_isap            ,
        output logic            clk_sys_routing         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Conditions enabling clocks for the ISAP core
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  t_isap_cctrl     cctrl                   ,
        input  logic            isap_busy               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Conditions enabling clocks for the ISAP routing
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            scratchpad_128_ce       ,
        input  logic [3:0]      scratchpad_32_ce        ,
        input  logic            isap_key_ce             ,
        input  logic            kbus_req_set            ,
        input  logic            kbus_req_clr            ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            scan_mode
    );

    logic clk_en_isap                                   ;
    logic clk_en_routing                                ;

    logic finish_ass_data_q                             ;
    logic data_in_valid_q                               ;

    // Loading input data and finishing Associated data require clock one cycle more, but they
    // don't set busy!
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            data_in_valid_q <= '0;
        end else begin
            data_in_valid_q <= cctrl.data_in_valid;
            finish_ass_data_q <= cctrl.finish_ass_data;
        end
    end

    assign clk_en_isap = isap_busy                     |
                         cctrl.data_in_valid           |
                         data_in_valid_q               |
                         cctrl.compute_share_c         |
                         cctrl.init_enc                |
                         cctrl.init_mac                |
                         cctrl.compute_enc_permutation |
                         cctrl.compute_mac_permutation |
                         cctrl.finish_ass_data         |
                         finish_ass_data_q             |
                         cctrl.finish_mac              ;

    assign clk_en_routing = scratchpad_128_ce          |
                            scratchpad_32_ce[0]        |
                            scratchpad_32_ce[1]        |
                            scratchpad_32_ce[2]        |
                            scratchpad_32_ce[3]        |
                            isap_key_ce                |
                            kbus_req_set               |
                            kbus_req_clr               ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock gate for ISAP core
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE                ("BYPASS")
    ) i_clk_gate_latch_and_dft_isap_core (
        .clk_in                     (clk_sys_stealed),
        .clk_en                     (clk_en_isap),
        .tst_en                     (scan_mode),

        .clk_out                    (clk_sys_isap)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock gate for ISAP datapath routing
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
        .G_FPGA_TYPE                ("BYPASS")
    ) i_clk_gate_latch_and_dft_routing (
        .clk_in                     (clk_sys_stealed),
        .clk_en                     (clk_en_routing),
        .tst_en                     (scan_mode),

        .clk_out                    (clk_sys_routing)
    );

endmodule