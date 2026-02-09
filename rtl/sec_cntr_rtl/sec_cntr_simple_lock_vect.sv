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

module sec_cntr_simple_lock_vect #(
        parameter logic [31:0]                  G_LOCK_KEY,
        parameter int                           G_WIDTH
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
        output logic [G_WIDTH-1:0]              signal_gated
    );

    logic [31:0]                lock_bus_gated;

    logic [G_WIDTH-1:0]         test_mode_en;
    logic [G_WIDTH-1:0]         test_mode_gated;

    genvar i,j,k;

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Comparator with Lock_bus
    //////////////////////////////////////////////////////////////////////////////////////////////
    for (j = 0; j < 32; j++) begin
        gate_xor_2 gate_xor_2_inst (
            .a  (lock_bus[j]),
            .b  (G_LOCK_KEY[j]),

            .y  (lock_bus_gated[j])
        );
    end

    //////////////////////////////////////////////////////////////////////////////////////////////
    // Per-bit gating logic
    //////////////////////////////////////////////////////////////////////////////////////////////
    for (i = 0; i < G_WIDTH; i++) begin

        //////////////////////////////////////////////////////////////////////////////////////////////
        // Enable Test mode contribution by metal
        //////////////////////////////////////////////////////////////////////////////////////////////
        mopt #(
            .G_VALUE    (1)
        ) mopt_inst (
            .mopt_val   (test_mode_en[i])
        );

        gate_and_2 gate_and_2_test_mode_inst (
            .a          (test_mode_en[i]),
            .b          (test_mode),

            .y          (test_mode_gated[i])
        );

        //////////////////////////////////////////////////////////////////////////////////////////////
        // Explicit gater
        //
        // We only gate each signal of the enabled vector single bit compare of lock_bus. This is
        // least area effort that needs a single fib to unlock single bit of the ouput bus!
        //
        // There is no need to compare all 32 bits of lock_bus to unlock each single bit of output
        // bus. For 32 bit bus, this would result e.g. in 1024 XOR gates + 32 OR trees -> Area overkill
        // and not bring any additional security, since fibbing output of such comparator could
        // ungate single bit of the output bus. This is de-factor the same as in current solution.
        //
        // Override by "test_mode" if enable by metal.
        //////////////////////////////////////////////////////////////////////////////////////////////
        gate_or_2 gate_or_2_inst (
            .a          (~(lock_bus_gated[31 - (i % 32)])),
            .b          (test_mode_gated[i]),

            .y          (signal_gated[i])
        );

    end

endmodule