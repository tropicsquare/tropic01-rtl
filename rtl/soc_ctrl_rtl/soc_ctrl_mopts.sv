/**************************************************************************************************
* SoC controller - Metal options
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module soc_ctrl_mopts import soc_ctrl_pkg::*; #(
        parameter logic [3:0]   G_CPUSS_IRQ_CTRL_REV_CODE,
        parameter logic [3:0]   G_CPUSS_TIMERS_REV_CODE,
        parameter logic [3:0]   G_SS_REV_CODE,
        parameter logic [3:0]   G_SPECT_REV_CODE,
        parameter logic [3:0]   G_MACANDD_REV_CODE,
        parameter logic [3:0]   G_SOCTRL_REV_CODE,
        parameter logic [3:0]   G_FSS_REV_CODE,
        parameter logic [3:0]   G_CPB_REV_CODE,
        parameter logic [3:0]   G_OTP_REV_CODE,
        parameter logic [3:0]   G_SECCNTR_REV_CODE,
        parameter logic [3:0]   G_MBIST_REV_CODE,
        parameter logic [3:0]   G_SCB_REV_CODE,
        parameter logic [3:0]   G_EDB_REV_CODE,
        parameter logic [3:0]   G_KDB_REV_CODE
    )(
        // Clocking and reset
        output logic [3:0]      cpuss_irq_ctrl_rev_code,
        output logic [3:0]      cpuss_timers_rev_code,
        output logic [3:0]      ss_rev_code,
        output logic [3:0]      spect_rev_code,
        output logic [3:0]      macandd_rev_code,
        output logic [3:0]      soctrl_rev_code,
        output logic [3:0]      fss_rev_code,
        output logic [3:0]      cpb_rev_code,
        output logic [3:0]      otp_rev_code,
        output logic [3:0]      sec_cntr_rev_code,
        output logic [3:0]      mbist_rev_code,
        output logic [3:0]      scb_rev_code,
        output logic [3:0]      edb_rev_code,
        output logic [3:0]      kdb_rev_code
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // IRQ Controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_CPUSS_IRQ_CTRL_REV_CODE)
    ) mopt_vect_irq_ctrl_rev_code (
        .mopt_val   (cpuss_irq_ctrl_rev_code)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Timers
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_CPUSS_TIMERS_REV_CODE)
    ) mopt_vect_timers_rev_code (
        .mopt_val   (cpuss_timers_rev_code)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Serial subsystem
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_SS_REV_CODE)
    ) mopt_vect_ss_rev_code (
        .mopt_val   (ss_rev_code)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPECT
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_SPECT_REV_CODE)
    ) mopt_vect_spect_rev_code (
        .mopt_val   (spect_rev_code)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MAC and Destroy
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_MACANDD_REV_CODE)
    ) mopt_vect_macandd_rev_code (
        .mopt_val   (macandd_rev_code)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SoC Controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_SOCTRL_REV_CODE)
    ) mopt_vect_socctrl_rev_code (
        .mopt_val   (soctrl_rev_code)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flash Subsystem
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_FSS_REV_CODE)
    ) mopt_vect_fss_rev_code (
        .mopt_val   (fss_rev_code[3:0])
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Command Processing Block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_CPB_REV_CODE)
    ) mopt_vect_cpb_rev_code (
        .mopt_val   (cpb_rev_code)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // OTP + OTP controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_OTP_REV_CODE)
    ) mopt_vect_otp_rev_code (
        .mopt_val   (otp_rev_code)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Security center
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_SECCNTR_REV_CODE)
    ) mopt_vect_sec_cntr_rev_code (
        .mopt_val   (sec_cntr_rev_code)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // MBIST
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_MBIST_REV_CODE)
    ) mopt_vect_mbist_rev_code (
        .mopt_val   (mbist_rev_code)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Secure Channel Block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_SCB_REV_CODE)
    ) mopt_vect_scb_rev_code (
        .mopt_val   (scb_rev_code)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Entropy Distribution Block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_EDB_REV_CODE)
    ) mopt_vect_edb_rev_code (
        .mopt_val   (edb_rev_code)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Key Distribution Block
    ///////////////////////////////////////////////////////////////////////////////////////////////
    mopt_vect #(
        .G_WIDTH    (4),
        .G_VALUE    (G_KDB_REV_CODE)
    ) mopt_vect_kdb_rev_code (
        .mopt_val   (kdb_rev_code)
    );


endmodule