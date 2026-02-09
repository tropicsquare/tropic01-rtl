/**************************************************************************************************
* Security Center - Single bit lock for Scan signal.
*
* This cell ungates control signal from outside of chip by information read from within the chip
* (life-cycle controller). Output of this cell shall be used to drive single bit control signals
* within the chip (e.g. scan_mode, gating of scan_en, etc...)
*
* By default after power-up, the scan mode cannot be allowed until "signal_allowed" is not
* set. From that moment on, the scan-mode is allowed.
*
* DFT insertion:
*       Any instance of this cell SHALL NOT BE SCANNED.
*
* Timing:
*       Any path going from signal_allowed_q can be False path. It is assumed that before
*       setting SCAN_MODE pad to 1, life-cycle controller will boot. Only then the design
*       transfers to Scan mode, and whole scan chain is reset via SCAN_RST before shift-in.
*
* ATPG:
*       "b" Input of "gate_and_2_inst" can be set to case_analysis 1 for ATPG generation purposes.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_scan_lock #(
        parameter logic [31:0] G_LOCK_KEY
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys,
        input  logic                            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Values from outside of chip
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            test_mode,
        input  logic                            signal_from_pad,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Life-cycle information
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                     lock_bus,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Resulting control signal
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            signal_gated
    );

    logic [31:0] lock_bus_gated;
    logic        lock_bus_ored;

    logic        signal_allowed_q;
    logic        signal_allowed_d;

    logic        test_mode_en;
    logic        test_mode_gated;

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Comparator with lock_bus
    //////////////////////////////////////////////////////////////////////////////////////////////
    genvar i;
    for (i = 0; i < 32; i++) begin
        gate_xor_2 gate_xor_2_inst (
            .a  (lock_bus[i]),
            .b  (G_LOCK_KEY[i]),

            .y  (lock_bus_gated[i])
        );
    end

    assign lock_bus_ored = (|lock_bus_gated);


    //////////////////////////////////////////////////////////////////////////////////////////////
    // Flop that holds the allowed value for signal.
    //
    // This is needed since once the signal is allowed, it can't be dis-allowed until next power
    // cycle! This makes sure that even if "lock_bus" input is scanned, and toggles randomly,
    // the signal is still ungated, and scan operation can work correctly !
    //////////////////////////////////////////////////////////////////////////////////////////////
    assign signal_allowed_d = (signal_gated) ? 1'b1 : (!lock_bus_ored);

    always_ff @(posedge rst or posedge clk_sys)
    begin
        if (rst) begin
            signal_allowed_q <= 1'b0;
        end else begin
            signal_allowed_q <= signal_allowed_d;
        end
    end

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Enable Test mode contribution by metal
    //////////////////////////////////////////////////////////////////////////////////////////////
    mopt #(
        .G_VALUE    (1)
    ) mopt_inst (
        .mopt_val   (test_mode_en)
    );

    gate_and_2 gate_and_2_test_mode_inst (
        .a          (test_mode_en),
        .b          (test_mode),

        .y          (test_mode_gated)
    );

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Explicit gater
    //
    // Override by "test_mode" is here only for MPW2, for production it will be thrown out.
    //////////////////////////////////////////////////////////////////////////////////////////////
    gate_and_2 gate_and_2_inst (
      .a            (signal_from_pad),
      .b            (signal_allowed_q | test_mode_gated),

      .y            (signal_gated)
    );

endmodule