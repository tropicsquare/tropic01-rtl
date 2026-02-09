/**************************************************************************************************
* Keccak - FIPS PUB 202 - Tropic Square implementation
***************************************************************************************************
*
* Generic implementation with Keccak state trippled (shares A,B,C) to protect against SC attacks.
* Implementation according to article:
*   Changing of the Guards: a simple and efficient method for achieving uniformity in threshold
*   sharing, Joan Daemen.
*
* Configurable:
*       "b"         - state width
*       "rate"      - rate of the sponge function (part dedicated to data)
* See parameters description below.
*
***************************************************************************************************
* Operation protocol:
***************************************************************************************************
*   Inputs:
*       Loading input to Keccak state is done by data_in_valid = 1 for single cycle. At the same
*       cycle data_in data_in_type shall be driven to valid value. Each cycle when data_in_valid = 1
*       loads P_DATA_WIDTH of input to keccak state. Loading can be done in consecutive cycles.
*       There are following input types:
*           - Share A   - Random number (P_DATA_WIDTH bits)
*           - Share B   - Random number (P_DATA_WIDTH bits)
*           - Data      - Data input to Keccak calculation (P_DATA_WIDTH bits)
*           - Guard     - Random number (4 bits)
*
*   Outputs:
*       Reading output from Keccak state is done by get_output = 1. When get_output = 1 in cycle N,
*       Keccak state provides P_DATA_WIDTH bits data output in cycle N + 2. All of the following
*       outputs are provided simultaneously:
*           - Data      - Data output of Keccak calculation
*           - Data A    - Data from share A
*           - Data B    - Data from share B
*           - Data C    - Data from share C
*
*       When get_output = 1 in cycle N, the output data are valid in cycle N+2.
*
*   Control procedure:
*       1. Let N = (25 * P_LANE_WIDTH) / P_DATA_WIDTH
*       2. Let M = (P_RATE * 8) / P_DATA_WIDTH
*       3. Load share A x N times (data_in[31:0]=random value, data_in_type=C_KCK_DIN_SHARE_A)
*       4. Load share B x N times (data_in[31:0]=random value, data_in_type=C_KCK_DIN_SHARE_B)
*       5. Load mask for changing of the guard x 1 time
*               (data_in[3:0]=random value, data_in_type=C_KCK_DIN_GUARDS)
*       6. Compute share C (set compute_share_c=1 for single cycle. Keccak sets busy=1 in the next
*           cycle, wait until busy=0)
*       7. Load input data, M times (data_in_type=C_KCK_DIN_DATA)
*       8. Compute permutation (set compute_permutation=1 for single cycle. Keccak sets busy=1 in
*           the next cycle, wait until busy=0).
*       9. Read output data, M times.
*
*       Functions building upon Keccak usually require padding of input data to blocks with
*       multiple of "rate". Loading such padding is done as part of Step 6.
*
*       When data stream is longer than "rate" bytes, it shall be split into chunks of "rate"
*       size. To process such stream, repeat Step 6 and 7 for each chunk of input data. After
*       each chunk was loaded, execute single permutation (Step 7).
*
*       When busy=1, data_in_valid, get_output, compute_permutation and compute_share_c must be 0.
*
*   Data padding;
*       When loading input data, always whole "rate" part of the state must be loaded. User shall
*       pad the input data:
*           - Single bit of '1' after last bit of the data
*           - Variable amount '0' bits to fill all but last bit of the "rate"
*           - Single bit of '1' (last bit of the "rate")
*
*       E.g. when P_RATE = 136, DATA_WIDTH = 32, and input message to be processed is 5 bytes:
*               0xAA 0xBB 0xCC 0xDD 0xEE
*            Then the "data_in[31:0]" loaded will be:
*               1.  0xDD 0xCC 0xBB 0xAA
*               2.  0x00 0x00 0x01 0xEE
*               3.  0x00 0x00 0x00 0x00
*                       ...
*               33. 0x00 0x00 0x00 0x00
*               34. 0x80 0x00 0x00 0x00
*
*       Such padding is required to be compliant with FIPS PUB 202
*
***************************************************************************************************
* Implementation considerations:
***************************************************************************************************
*   Keccak states A,B,C (each is 5x5xP_LANE_WIDTH) are implemented from DFFs without set/reset.
*   This is to reduce area. When keeping the procedure above, all states will correctly
*   initialize. If your design is flooding with Xs, its likely that you don't control the
*   core correctly. !!! DO NOT USE ANY FORCES OF X VALUES !!!
*
***************************************************************************************************
* Testability considerations:
***************************************************************************************************
*   Datapath of this core is intended to be excluded from scan chain for security reasons.
*   It shall be tested by functional test. All control signals going from controller to
*   datapath are bypassed in scan mode to provide observability of signals feeding into
*   non-scanned design part.
*
***************************************************************************************************
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_keccak_top #(
        // With of lane in Keccak state [bits]
        // Valid values:
        //      1   -   Keccak 25
        //      2   -   Keccak 50
        //      4   -   Keccak 100
        //      8   -   Keccak 200
        //      16  -   Keccak 400
        //      32  -   Keccak 800
        //      64  -   Keccak 1600
        parameter int P_LANE_WIDTH          = 64,

        // Width of input/output data [bits],
        // Must meet condition:
        //      ((25 * P_LANE_WIDTH) % P_DATA_WIDTH) == 0
        parameter int P_DATA_WIDTH          = 32,

        // Rate of Keccak function [bytes]
        // Must meet conditions:
        //      P_RATE < (25 * P_LANE_WIDTH)
        //      ((P_RATE * 8) % P_DATA_WIDTH) == 0
        parameter int P_RATE                = 136,

        // Number of Keccak rounds
        // Must meet condition:
        //   0 < P_NUM_ROUNDS <= 24
        // Note: Default value is as defined for Keccak-f[p] in FIPS PUB 202
        parameter int P_NUM_ROUNDS          = 12 + 2 * $clog2(P_LANE_WIDTH - 1)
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

        output logic                        busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [P_DATA_WIDTH-1:0]     data_in,

        output logic [P_DATA_WIDTH-1:0]     data_out,
        output logic [P_DATA_WIDTH-1:0]     data_out_a,
        output logic [P_DATA_WIDTH-1:0]     data_out_b,
        output logic [P_DATA_WIDTH-1:0]     data_out_c,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Error output - Indicates bit flip on FSM state vector
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        bit_flip_err
    );

    // Datapath control signals from controller
    logic                       sel_perm;
    logic                       sel_r_tail;
    logic                       sel_r_data_in;
    logic                       sel_c_data_in_a_b;
    logic                       sel_c_data_in_c;
    logic                       sel_xor_mask;
    logic                       state_a_rate_ce;
    logic                       state_a_capacity_ce;
    logic                       state_b_rate_ce;
    logic                       state_b_capacity_ce;
    logic                       state_c_rate_ce;
    logic                       state_c_capacity_ce;
    logic                       guards_pload;
    logic                       guards_ce;
    logic [4:0]                 round_nr;
    logic                       data_out_reg_ce;

    // Datapath control signals from controller (after scan mode gating)
    logic                       sel_perm_scan;
    logic                       sel_r_tail_scan;
    logic                       sel_r_data_in_scan;
    logic                       sel_c_data_in_a_b_scan;
    logic                       sel_c_data_in_c_scan;
    logic                       sel_xor_mask_scan;
    logic                       state_a_rate_ce_scan;
    logic                       state_a_capacity_ce_scan;
    logic                       state_b_rate_ce_scan;
    logic                       state_b_capacity_ce_scan;
    logic                       state_c_rate_ce_scan;
    logic                       state_c_capacity_ce_scan;
    logic                       guards_pload_scan;
    logic                       guards_ce_scan;
    logic [4:0]                 round_nr_scan;
    logic                       data_out_reg_ce_scan;
    logic [P_DATA_WIDTH-1:0]    data_in_scan;

    // Datapath outputs (raw before scan mux)
    logic [P_DATA_WIDTH-1:0]     data_out_i;
    logic [P_DATA_WIDTH-1:0]     data_out_a_i;
    logic [P_DATA_WIDTH-1:0]     data_out_b_i;
    logic [P_DATA_WIDTH-1:0]     data_out_c_i;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Controller
    ///////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_controller #(
        .P_LANE_WIDTH           (P_LANE_WIDTH),
        .P_DATA_WIDTH           (P_DATA_WIDTH),
        .P_RATE                 (P_RATE),
        .P_NUM_ROUNDS           (P_NUM_ROUNDS)
    ) ts_keccak_controller_inst (

        // Clock and synchronized reset
        .clk                    (clk),
        .rst                    (rst),

        // Control / Status from out of the core
        .data_in_valid          (data_in_valid),
        .data_in_type           (data_in_type),
        .compute_permutation    (compute_permutation),
        .compute_share_c        (compute_share_c),
        .get_output             (get_output),

        .busy                   (busy),

        // Datapath control signals
        .sel_perm               (sel_perm),
        .sel_r_tail             (sel_r_tail),
        .sel_r_data_in          (sel_r_data_in),
        .sel_c_data_in_a_b      (sel_c_data_in_a_b),
        .sel_c_data_in_c        (sel_c_data_in_c),

        .sel_xor_mask           (sel_xor_mask),
        .state_a_rate_ce        (state_a_rate_ce),
        .state_a_capacity_ce    (state_a_capacity_ce),
        .state_b_rate_ce        (state_b_rate_ce),
        .state_b_capacity_ce    (state_b_capacity_ce),
        .state_c_rate_ce        (state_c_rate_ce),
        .state_c_capacity_ce    (state_c_capacity_ce),
        .guards_pload           (guards_pload),
        .guards_ce              (guards_ce),
        .round_nr               (round_nr),
        .data_out_reg_ce        (data_out_reg_ce),

        // Error output - Indicates bit flip on FSM state vector
        .bit_flip_err           (bit_flip_err)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Scan wrapper
    ///////////////////////////////////////////////////////////////////////////////////////////////
    scan_wrapper #(
        .G_INPUT_WIDTH          (P_DATA_WIDTH + 20),
        .G_OUTPUT_WIDTH         (4 * P_DATA_WIDTH)
    ) scan_wrapper_inst (

        // Scan mode control
        .scan_mode              (scan_mode),

        // Inputs to datapath
        .input_sigs             ({sel_perm,
                                  sel_r_tail,
                                  sel_r_data_in,
                                  sel_c_data_in_a_b,
                                  sel_c_data_in_c,
                                  sel_xor_mask,
                                  state_a_rate_ce,
                                  state_a_capacity_ce,
                                  state_b_rate_ce,
                                  state_b_capacity_ce,
                                  state_c_rate_ce,
                                  state_c_capacity_ce,
                                  guards_pload,
                                  guards_ce,
                                  round_nr,
                                  data_out_reg_ce,
                                  data_in}),

        .input_sigs_scan        ({sel_perm_scan,
                                  sel_r_tail_scan,
                                  sel_r_data_in_scan,
                                  sel_c_data_in_a_b_scan,
                                  sel_c_data_in_c_scan,
                                  sel_xor_mask_scan,
                                  state_a_rate_ce_scan,
                                  state_a_capacity_ce_scan,
                                  state_b_rate_ce_scan,
                                  state_b_capacity_ce_scan,
                                  state_c_rate_ce_scan,
                                  state_c_capacity_ce_scan,
                                  guards_pload_scan,
                                  guards_ce_scan,
                                  round_nr_scan,
                                  data_out_reg_ce_scan,
                                  data_in_scan}),

        // Outputs from datapath
        .output_sigs            ({data_out_i,
                                  data_out_a_i,
                                  data_out_b_i,
                                  data_out_c_i}),

        .output_sigs_scan       ({data_out,
                                  data_out_a,
                                  data_out_b,
                                  data_out_c})
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Datapath
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_datapath #(
        .P_LANE_WIDTH           (P_LANE_WIDTH),
        .P_DATA_WIDTH           (P_DATA_WIDTH),
        .P_RATE                 (P_RATE),
        .P_NUM_ROUNDS           (P_NUM_ROUNDS)
    ) ts_keccak_datapath_no_scan_inst (

        // Clock and synchronized reset
        .clk                    (clk),
        .rst                    (rst),

        // Control signals
        .sel_perm               (sel_perm_scan),
        .sel_r_tail             (sel_r_tail_scan),
        .sel_r_data_in          (sel_r_data_in_scan),
        .sel_c_data_in_a_b      (sel_c_data_in_a_b_scan),
        .sel_c_data_in_c        (sel_c_data_in_c_scan),
        .sel_xor_mask           (sel_xor_mask_scan),
        .state_a_rate_ce        (state_a_rate_ce_scan),
        .state_a_capacity_ce    (state_a_capacity_ce_scan),
        .state_b_rate_ce        (state_b_rate_ce_scan),
        .state_b_capacity_ce    (state_b_capacity_ce_scan),
        .state_c_rate_ce        (state_c_rate_ce_scan),
        .state_c_capacity_ce    (state_c_capacity_ce_scan),
        .guards_pload           (guards_pload_scan),
        .guards_ce              (guards_ce_scan),
        .round_nr               (round_nr_scan),
        .data_out_reg_ce        (data_out_reg_ce_scan),

        // Datapath input / output
        .data_in                (data_in_scan),

        .data_out               (data_out_i),
        .data_out_a             (data_out_a_i),
        .data_out_b             (data_out_b_i),
        .data_out_c             (data_out_c_i)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on

endmodule