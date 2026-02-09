/**************************************************************************************************
* OTP Subsystem Interrupt Generate
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module otpss_int_gen (
    input  logic        progd               ,
    input  logic        cmdd                ,
    input  logic        progd_int_en        ,
    input  logic        cmdd_int_en         ,

    output logic        int_otpss
);
    
    assign int_otpss = (progd & progd_int_en) | (cmdd & cmdd_int_en);

endmodule