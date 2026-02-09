/**************************************************************************************************
* TMAC - Tropic Square implementation
***************************************************************************************************
*
*   TMAC stands for Tropic Message Authentication Code. It is a custom MAC function inspired
*   by KMAC. It uses KECCAK permutation function with 400 bits state and rate of 18 bytes.
*   Reffer to TMAC Specification.
*
***************************************************************************************************
*
*   Underlying Keccak calculation is protected against side channel attacks according to article:
*   Changing of the Guards: a simple and efficient method for achieving uniformity in threshold
*   sharing, Joan Daemen.
*
***************************************************************************************************
* Operation protocol:
***************************************************************************************************
*
*   Inputs:
*       Input data is 816 bits wide paralel bus. The input data are not registered inside
*       TMAC Core. It is responsibility of the user to keep the input data stable when seting 
*       req = 1 and while busy = 1.
*       
*   Outputs:
*       Reading output from TMAC is done by seting control signal get_output = 1 and req = 1.
*       TMAC then squeez 256 bits of output from the underlying Keccak core and stores it inside.
*       When busy 1 -> 0, data_out is valid and stays valid until next request or reset. 
*
*   Control procedure:
*       1. Prepare 816 bits of random data on data_in for Keccak Core shares A, B and for the guard.
*       2. Set init = 1 and req = 1 and wait until busy=1. After TMAC sets busy=1,
*          wait until busy=0.
*       3. Prepare key $K$ on data_in[255:0]. Prepare $N$ on data_in[263:256].
*       4. Set compute_initstr = 1 and req = 1 and wait until busy=1. After TMAC sets busy=1,
*          wait until busy=0.
*       5. Prepare 18 bytes chunk of $X$ on data_in[143:0].
*       6. Set update = 1 and req = 1 and wait until busy=1. After TMAC sets busy=1,
*          wait until busy=0.
*       7. If there is still data to process, go to 5.
*       8. Set get_output = 1 and req = 1 and wait until busy=1. After TMAC sets busy=1,
*          wait until busy=0.
*       9. Now, data_out contains result of TMAC function.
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

module ts_tmac_top (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk,
        input  logic            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Manufacturing testability
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            scan_mode,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            req,
        input  logic            init,
        input  logic            compute_initstr,
        input  logic            update,
        input  logic            get_output,

        output logic            busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [815:0]    data_in,
        output logic [255:0]    data_out,

        output logic [15:0]     kck_data_out_a,      // Outputs of Keccak shares for SC analysis //
        output logic [15:0]     kck_data_out_b,      // Outputs of Keccak shares for SC analysis //
        output logic [15:0]     kck_data_out_c,      // Outputs of Keccak shares for SC analysis //

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Error output - Indicates bit flip on FSM state vector of KECCAK Core
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            bit_flip_err
    );

    logic           kck_data_in_valid;
    logic [3:0]     kck_data_in_type;
    logic           kck_compute_permutation;
    logic           kck_compute_share_c;
    logic           kck_get_output;
    logic           kck_busy;
    logic [15:0]    kck_data_in;
    logic [15:0]    kck_data_out;

    logic           dtmx_sel_initstr;
    logic           dtmx_sel_block;
    logic           outr_write;
    logic           initstr_part;
    logic [5:0]     index;

    logic           kck_bit_flip_err;
    logic           tmac_bit_flip_err;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_tmac_controller ts_tmac_controller_inst (
        // Clock and synchronized reset
        .clk                        (clk),
        .rst                        (rst),

        // Control signals from outside of the core
        .req                        (req),
        .init                       (init),
        .compute_initstr            (compute_initstr),
        .update                     (update),
        .get_output                 (get_output),

        // Control signals to Keccak permutation and data selector
        .kck_data_in_valid          (kck_data_in_valid),
        .kck_data_in_type           (kck_data_in_type),
        .kck_compute_permutation    (kck_compute_permutation),
        .kck_compute_share_c        (kck_compute_share_c),
        .kck_get_output             (kck_get_output),

        .dtmx_sel_initstr           (dtmx_sel_initstr),
        .dtmx_sel_block             (dtmx_sel_block),
        .outr_write                 (outr_write),
        .initstr_part               (initstr_part),
        .index                      (index),

        // Status signals
        .kck_busy                   (kck_busy),
        .busy                       (busy),

        // Error output - Indicates bit flip on FSM state vector
        .bit_flip_err               (tmac_bit_flip_err)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Input data mux
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_tmac_data_mux ts_tmac_data_mux_inst (
        .data_in                    (data_in),
        .index                      (index),
        .initstr_part               (initstr_part),
        .sel_initstr                (dtmx_sel_initstr),
        .sel_block                  (dtmx_sel_block),
        .kck_data                   (kck_data_in)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_tmac_out_reg ts_tmac_out_reg_inst (
        // Clock and synchronized reset
        .clk                        (clk),
        .rst                        (rst),

        .data_in                    (kck_data_out),
        .index                      (index[3:0]),
        .write                      (outr_write),

        // Output data
        .data_out                   (data_out)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak b=400, r=18 permutation
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ts_keccak_top #(
        .P_LANE_WIDTH               (16),       // Keccak 400
        .P_DATA_WIDTH               (16),       // Input data width 16 bits
        .P_RATE                     (18),       // 18 bytes rate
        .P_NUM_ROUNDS               (20)        // 20 runds
    ) ts_tmac_keccak_top_inst (
        // Clock and synchronized reset
        .clk                        (clk),
        .rst                        (rst),

        // Manufacturing testability
        .scan_mode                  (scan_mode),

        // Control / Status signals
        .data_in_valid              (kck_data_in_valid),
        .data_in_type               (kck_data_in_type),
        .compute_permutation        (kck_compute_permutation),
        .compute_share_c            (kck_compute_share_c),
        .get_output                 (kck_get_output),
        .busy                       (kck_busy),

        // Datapath input / output
        .data_in                    (kck_data_in),
        .data_out                   (kck_data_out),

        .data_out_a                 (kck_data_out_a),
        .data_out_b                 (kck_data_out_b),
        .data_out_c                 (kck_data_out_c),

        // Error output - Indicates bit flip on FSM state vector
        .bit_flip_err               (kck_bit_flip_err)
    );

    assign bit_flip_err = kck_bit_flip_err | tmac_bit_flip_err;
    
endmodule