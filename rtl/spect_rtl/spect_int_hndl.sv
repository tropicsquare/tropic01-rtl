/**************************************************************************************************
* SPECT - CONTROLLER - Interrupt Handler
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  Raises done and error interrupts if they are set by SPECT core controller and enabled
*  in config. reg. INT_ENA
*
**************************************************************************************************/

module spect_int_hndl (
    input  logic    i_status_done_r,
    input  logic    i_status_err_r,
    input  logic    i_int_ena_int_done_en_r,
    input  logic    i_int_ena_int_err_en_r,
    output logic    o_int_done,
    output logic    o_int_err
);

    assign o_int_done = i_int_ena_int_done_en_r & i_status_done_r;
    assign o_int_err  = i_int_ena_int_err_en_r & i_status_err_r;

endmodule
