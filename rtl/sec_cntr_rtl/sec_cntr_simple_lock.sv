/**************************************************************************************************
* Security Center - Single bit lock / enable for non-scan signal
*
* This cell create an enable signal for a test-feature available only in "Virgin" life-cycle state.
*
* DFT insertion:
*       No exceptions. This cell has no sequential cells, no special scan considerations are needed.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module sec_cntr_simple_lock #(
        parameter logic [31:0]                  G_LOCK_KEY
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Values from outside of chip
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            test_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Life-cycle information
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                     lock_bus,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Resulting control signal
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            signal_gated
    );

    logic [31:0]   lock_bus_gated;
    logic          lock_bus_ored;

    logic          test_mode_en;
    logic          test_mode_gated;

    genvar         i,j;

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Comparator with Lock_bus
    //////////////////////////////////////////////////////////////////////////////////////////////
    for (i = 0; i < 32; i++) begin
        gate_xor_2 gate_xor_2_inst (
            .a  (lock_bus[i]),
            .b  (G_LOCK_KEY[i]),

            .y  (lock_bus_gated[i])
        );
    end

    assign lock_bus_ored = (|lock_bus_gated);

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
    // Override by "test_mode" if enable by metal.
    //////////////////////////////////////////////////////////////////////////////////////////////
    gate_or_2 gate_or_2_inst (
        .a          (~lock_bus_ored),
        .b          (test_mode_gated),

        .y          (signal_gated)
    );

endmodule