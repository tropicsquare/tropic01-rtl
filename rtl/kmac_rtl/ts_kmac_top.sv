/**************************************************************************************************
* KMAC - NIST SP 800-185 - Tropic Square implementation
***************************************************************************************************
*
* Generic implementation with configurable:
*   - P_RATE        - KMAC128 / KMAC256
*   - P_S, P_S_SIZE - Customization string and its length (up to 189 bytes long)
*   - P_KEY_WIDTH   - Width of the key (2 - 1560 bits long)
*
* Underlying Keccak calculation is protected against side channel attacks according to article:
*   Changing of the Guards: a simple and efficient method for achieving uniformity in threshold
*   sharing, Joan Daemen.
*
***************************************************************************************************
* Operation protocol:
***************************************************************************************************
*   Inputs:
*       Loading input to KMAC state is done by data_in_valid = 1. At the same cycle data_in
*       and data_in_type shall be driven to valid value. Each cycle when data_in_valid = 1 loads
*       P_DATA_WIDTH of input to KMAC state. There are following input types:
*           - Share A   - Random number (P_DATA_WIDTH bits)
*           - Share B   - Random number (P_DATA_WIDTH bits)
*           - Data      - Data input to Keccak calculation (P_DATA_WIDTH bits)
*           - Guard     - Random number (4 bits, data_in[3:0])
*
*       Key is loaded by setting key_in_valid = 1. At the same time, valid key shall be set on
*       key_in input. Then KMAC sets busy = 1, and user shall wait until busy = 0. While busy = 1,
*       usr shall keep key_in stable.
*
*   Outputs:
*       Reading output from KMAC is done by get_output = 1. When get_output = 1 in cycle N,
*       KMAC provides P_DATA_WIDTH bits data output in cycle N + 2. All of the following
*       outputs are provided simultaneously:
*           - Data      - Data output of Keccak calculation
*           - Data A    - Data from share A
*           - Data B    - Data from share B
*           - Data C    - Data from share C
*
*       When get_output = 1 in cycle N, the output data are valid in cycle N+2.
*
*   Control procedure:
*       1. Let N = 1600 / P_DATA_WIDTH
*       2. Let M = (P_RATE * 8) / P_DATA_WIDTH
*       3. Load share A x N times (data_in[31:0]=random value, data_in_type=C_KCK_DIN_SHARE_A)
*       4. Load share B x N times (data_in[31:0]=random value, data_in_type=C_KCK_DIN_SHARE_B)
*       5. Load mask for changing of the guard x 1 time
*               (data_in[3:0]=random value, data_in_type=C_KCK_DIN_GUARDS)
*       6. Compute share C (set compute_share_c=1 for single cycle. KMAC sets busy=1 in the next
*          cycle, wait until busy=0)
*       7. Load Key (set valid key on key_in and set key_in_valid = 1. KMAC sets busy = 1 in the
*          next cycle. Wait until busy = 0).
*       8. Compute permutation (set compute_permutation=1 for single cycle. KMAC sets busy=1 in
*          the next cycle, wait until busy=0).
*       9. Load input data, M times (data_in_type=C_KCK_DIN_DATA)
*      10. Compute permutation (set compute_permutation=1 for single cycle. KMAC sets busy=1 in
*          the next cycle, wait until busy=0).
*      11. Read output data, M times.
*
*       Loading input data requires following padding to be placed after the input data:
*           - Encoding of output length (right_encode(L) according to NIST SP 800-15)
*           - 2 bits of 0, see definition of KMAC in Section 4 of NIST SP 800-185
*           - 10***01 padding according to FIPS PUB 202
*
*       When data stream is longer than "rate" bytes, it shall be split into chunks of "rate"
*       size. To process such stream, repeat Step 8 and 9 for each chunk of input data. After
*       each chunk was loaded, execute single permutation (Step 9).
*
*       When busy=1, data_in_valid, get_output, compute_permutation and compute_share_c must be 0.
*
***************************************************************************************************
* Implementation considerations:
***************************************************************************************************
*   States of underlying Keccak permutation (A,B,C) are implemented from DFFs without set/reset.
*   This is to reduce area. When keeping the procedure above, all states will correctly
*   initialize. If your design is flooding with Xs, its likely that you don't control the
*   core correctly. !!! DO NOT USE ANY FORCES OF X VALUES !!!
*
***************************************************************************************************
* Testability considerations:
***************************************************************************************************
*   Datapath of underlying Keccak permutation this core is intended to be excluded from scan chain
*   for security reasons. It shall be tested by functional test. All control signals going from
*   controller to datapath are bypassed in scan mode to provide observability of signals feeding
*   into non-scanned design part.
*
***************************************************************************************************
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_kmac_top #(
        // Width of input/output data [bits],
        // Must meet condition:
        //      (P_DATA_WIDTH % 8) == 0
        parameter int P_DATA_WIDTH          = 32,

        // Width of the key [bits]
        // Must meet condition:
        //  1 < P_KEY_WIDTH < 1560
        parameter int P_KEY_WIDTH           = 256,

        // Rate of underlying Keccak permutation [bytes]. Set to one of:
        //      - 136 for KMAC256
        //      - 168 for KMAC128
        parameter int P_RATE                = 136,

        // LENGTH of customization string [bytes]. Must meet:
        //  P_S_SIZE < 1584 / 8
        parameter int P_S_SIZE              = 2,

        // Customization string (S)
        parameter logic[7:0] P_S[P_S_SIZE]  = {8'h00, 8'h01}
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Manufacturing testability
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        scan_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        data_in_valid,
        input  logic [3:0]                  data_in_type,
        input  logic                        compute_permutation,
        input  logic                        compute_share_c,
        input  logic                        get_output,
        input  logic                        key_in_valid,

        output logic                        busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [P_DATA_WIDTH-1:0]     data_in,
        input  logic [P_KEY_WIDTH-1:0]      key_in,

        output logic [P_DATA_WIDTH-1:0]     data_out,
        output logic [P_DATA_WIDTH-1:0]     data_out_a,
        output logic [P_DATA_WIDTH-1:0]     data_out_b,
        output logic [P_DATA_WIDTH-1:0]     data_out_c,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Error output - Indicates bit flip on FSM state vectors
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        bit_flip_err
    );

    // Key and customization string are being loaded P_DATA_WIDTH bits at a time
    localparam P_CNT_WIDTH          = $clog2(1600 / P_DATA_WIDTH);

    // Controller outputs to data mux
    logic                           sel_t;
    logic                           sel_padded_key;
    logic [P_CNT_WIDTH-1:0]         data_index;

    // Controller outputs to Keccak permutation
    logic                           kck_data_in_valid;
    logic [3:0]                     kck_data_in_type;
    logic                           kck_compute_permutation;

    logic [P_DATA_WIDTH-1:0]        kck_data;

    logic                           busy_keccak;
    logic                           busy_kmac;

    logic                           bit_flip_err_keccak;
    logic                           bit_flip_err_kmac;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_kmac_controller #(
        .P_DATA_WIDTH               (P_DATA_WIDTH),
        .P_RATE                     (P_RATE),
        .P_CNT_WIDTH                (P_CNT_WIDTH)
    ) ts_kmac_controller_inst (
        // Clock and synchronized reset
        .clk                        (clk),
        .rst                        (rst),

        // Control signals from outside of the core
        .data_in_valid              (data_in_valid),
        .data_in_type               (data_in_type),
        .compute_permutation        (compute_permutation),
        .key_in_valid               (key_in_valid),

        // Control signals to Keccak permutation and data selector
        .kck_data_in_valid          (kck_data_in_valid),
        .kck_data_in_type           (kck_data_in_type),
        .kck_compute_permutation    (kck_compute_permutation),

        .sel_t                      (sel_t),
        .sel_padded_key             (sel_padded_key),
        .data_index                 (data_index),

        .busy                       (busy_kmac),
        .busy_keccak                (busy_keccak),

        .bit_flip_err               (bit_flip_err_kmac)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Input data mux
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_kmac_data_mux #(
        .P_DATA_WIDTH               (P_DATA_WIDTH),
        .P_KEY_WIDTH                (P_KEY_WIDTH),
        .P_RATE                     (P_RATE),
        .P_S_SIZE                   (P_S_SIZE),
        .P_S                        (P_S),
        .P_CNT_WIDTH                (P_CNT_WIDTH)
    ) ts_kmac_data_mux_inst (
        // Control signals
        .sel_t                      (sel_t),
        .sel_padded_key             (sel_padded_key),
        .data_index                 (data_index),

        // Datapath inputs/outputs
        .key_in                     (key_in),
        .data_in                    (data_in),
        .kck_data                   (kck_data)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak b=1600 permutation
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_top #(
        .P_LANE_WIDTH               (64),
        .P_DATA_WIDTH               (P_DATA_WIDTH),
        .P_RATE                     (P_RATE),
        .P_NUM_ROUNDS               (24)
    ) ts_keccak_top_inst (

        // Clock and synchronized reset
        .clk                        (clk),
        .rst                        (rst),

        // Manufacturing testability
        .scan_mode                  (scan_mode),

        // Control / Status signals
        .data_in_valid              (kck_data_in_valid),
        .data_in_type               (kck_data_in_type),
        .compute_permutation        (kck_compute_permutation),
        .compute_share_c            (compute_share_c),
        .get_output                 (get_output),

        .busy                       (busy_keccak),

        // Datapath input / output
        .data_in                    (kck_data),

        .data_out                   (data_out),
        .data_out_a                 (data_out_a),
        .data_out_b                 (data_out_b),
        .data_out_c                 (data_out_c),

        // Error output - Indicates bit flip on FSM state vector
        .bit_flip_err               (bit_flip_err_keccak)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Propagation to outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign busy = busy_keccak | busy_kmac;
    assign bit_flip_err = bit_flip_err_keccak | bit_flip_err_kmac;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on


endmodule