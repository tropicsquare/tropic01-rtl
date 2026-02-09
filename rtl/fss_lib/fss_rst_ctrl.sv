/**************************************************************************************************
* FLASH subsystem rst controler
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_rst_ctrl (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock reset and scan mode
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys         ,
        input  logic            rst             ,
        input  logic            scan_mode       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reset contributors
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [2:0]      power_state     ,
        input  logic            fss_en          ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Reset outputs
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            rst_fctrl       ,
        output logic            rst_mctrl

    );

    logic                   fctrl_rst_cond  ;

    assign                  fctrl_rst_cond  =  ~(power_state [0] &
                                                 power_state [1] &
                                                 power_state [2] &
                                                 fss_en           );
    rst_reg #(
        .G_RST_VALUE        (1'b1           )
    ) i_fctrl_rst_reg (
        .rst                (rst            ),
        .clk                (clk_sys        ),

        .tst_en             (scan_mode      ),

        .d                  (fctrl_rst_cond ),
        .q                  (rst_fctrl      )
    );

    rst_reg #(
        .G_RST_VALUE        (1'b1           )
    ) i_mctrl_rst_reg (
        .rst                (rst            ),
        .clk                (clk_sys        ),

        .tst_en             (scan_mode      ),

        .d                  (fctrl_rst_cond ),
        .q                  (rst_mctrl      )
    );

endmodule