/**************************************************************************************************
* OTP Subsystem Internal Reset Generate
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module otpss_rst_gen (
    input  logic        clk_sys         ,
    input  logic        rst             ,
    input  logic        scan_mode       ,

    input  logic        vdd_2v5_en      ,

    output logic        internal_rst
);

    logic rst_gen;

    assign rst_gen = !vdd_2v5_en;

    rst_reg #(
        .G_RST_VALUE        (1'b1           )
    ) rst_reg_inst (
        .clk                (clk_sys        ),
        .rst                (rst            ),
        .tst_en             (scan_mode      ),

        .d                  (rst_gen        ),
        .q                  (internal_rst   )
    );
    
endmodule