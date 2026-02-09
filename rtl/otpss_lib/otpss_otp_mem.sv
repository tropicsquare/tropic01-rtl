/**************************************************************************************************
* OTP Memory Macro Wrapper -- Synthesizable model
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module otpss_otp_mem import otpss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset (for FPGA model only)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys                     ,
        input  logic                    rst                         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OTP Memory Macro Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  t_omm_sigs               omm_sigs                    ,
        input  logic [10:0]             omm_pa                      ,
        input  logic [31:0]             omm_pdin                    ,
        output logic [31:0]             omm_pdout                   ,

        inout  wire                     PENVDD2_VDD2                ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    scan_mode                       // Unused in FPGA model
    );

    omm_behav_model otp_macro_inst (
        .SIG1                             (omm_pa                     ),
        .SIG2                           (omm_sigs.SIG8              ),
        .SIG3                            (omm_sigs.SIG2               ),
        .SIG4                           (omm_pdin                   ),
        .SIG5                          (omm_pdout                  ),
        .SIG6                            (omm_sigs.SIG9               ),
        .SIG7                            (omm_sigs.SIG7               ),
        .SIG8                          (omm_sigs.SIG5             ),
        .SIG9                           (omm_sigs.SIG4              ),
        .SIG10                            (omm_sigs.SIG3               ),
        .SIG11                            (omm_sigs.SIG6               ),
        .SIG12                          (omm_sigs.SIG1             ),
        .SIG13                          (PENVDD2_VDD2               ),
        // FPGA only signals
        .clk_fpga                       (clk_sys                    ),
        .reset_fpga                     (rst                        )
    );

endmodule