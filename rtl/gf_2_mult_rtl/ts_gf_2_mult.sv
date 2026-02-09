/**************************************************************************************************
***************************************************************************************************
* Multiplier in GF(2^m) field
*
*  Inputs:
*   - X, Y - Inputs to be multiplied
*
*  Outputs:
*   - Multiplication result
*
***************************************************************************************************
* Control procedure
***************************************************************************************************
* To multiply two numbers in GF(2^m) do following:
*   1. Set "operand_x" and "operand_y" to valid values.
*   2. Set "compute_mult=1" for single cycle
*   3. Multiplier sets "busy=1".
*   4. Wait until "busy=0".
*   5. "result" now contains multiplication result
*
***************************************************************************************************
* Input data format
***************************************************************************************************
* When "operand_x", "operand_y" and "result" are considered as polynomials in GF(2^P_WIDTH) with
* "a" being variable, these ports are interpreted like so:
*   operand_x[0] * a^0 + operand_x[1] * a^1 ... + operand_x[P_WIDTH-1] * a^(P_WIDTH-1)
*
* This-way LSB bit of the polynomial is the "highest" index bit, and in digital waveform it
* is printed on left. Such bit order matches endianity of GF(2^128) in AES-GCM
*
* Note that input/output data are "logic [0:P_WIDTH-1]", which is slightly non-usual in HW
* design. The reason is to match the convention used in AES-GCM where x0x1x2...x127 where bit
* x[0] is left-most bit.
*
***************************************************************************************************
* Testability considerations:
***************************************************************************************************
*
* The multiplier shall be fully scanned. The area overhead of bypass logic if the multiplier was
* removed from scan chains is bigger than the additional area introduced by scan flops. Due to
* this, scan_wrapper is not used in this block.
*
***************************************************************************************************
* Security considerations:
***************************************************************************************************
*
* The implementation is constant time, but it is not masked!
*
***************************************************************************************************
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_gf_2_mult #(
        // Operand width
        parameter int                       P_WIDTH,

        // Field determining polynomial - One bit wider than operand width
        parameter logic [0:P_WIDTH]         P_POLYNOMIAL
    )(

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control / Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        compute_mult,

        output logic                        busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath input / output
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [0:P_WIDTH-1]          operand_x,
        input  logic [0:P_WIDTH-1]          operand_y,

        output logic [0:P_WIDTH-1]          result,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Error output - Indicates bit flip on FSM state vector
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        bit_flip_err,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Random value for register pre-charge
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                 rubbish
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Control FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    //
    // Encoding generated with:
    // $ ./util/design/sparse-fsm-encode.py -d 3 -m 4 -n 5 \
    //      -s 3266251041 --language=sv
    //
    // Hamming distance histogram:
    //
    //  0: --
    //  1: --
    //  2: --
    //  3: |||||||||||||||||||| (66.67%)
    //  4: |||||||||| (33.33%)
    //  5: --
    //
    // Minimum Hamming distance: 3
    // Maximum Hamming distance: 4
    // Minimum Hamming weight: 1
    // Maximum Hamming weight: 4

    typedef enum logic [4:0] {
        ST_IDLE      = 5'b01011,
        ST_SETUP_1   = 5'b10000,
        ST_SETUP_2   = 5'b00110,
        ST_COMPUTE   = 5'b11101
    } t_fsm;

    t_fsm                       curr_state;
    t_fsm                       next_state;
    logic                       curr_state_ce;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Control signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                       preload_z_and_v;
    logic                       precharge_z_and_v;

    logic                       busy_set;
    logic                       busy_clr;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Datapath signals
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Counter to measure duration of comutation
    logic [$clog2(P_WIDTH)-1:0] cnt_d;
    logic [$clog2(P_WIDTH)-1:0] cnt_q;
    logic                       cnt_expired;
    logic                       cnt_ce;

    // Register to hold intermediate result
    logic [0:P_WIDTH-1]         z_d;
    logic [0:P_WIDTH-1]         z_q;
    logic                       z_ce;

    // Register to hold multiplier
    logic [0:P_WIDTH-1]         v_d;
    logic [0:P_WIDTH-1]         v_q;
    logic                       v_ce;

    logic [0:P_WIDTH-1]         v_shifted;
    logic [0:P_WIDTH-1]         v_xor_val;

    logic [0:P_WIDTH-1]         rubbish_expanded;

    // Bit flip
    logic                       bit_flip_err_set;
    logic                       bit_flip_err_q;


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Control logic
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (curr_state)
        ST_IDLE:
            next_state = ST_SETUP_1;
        ST_SETUP_1:
            next_state = ST_SETUP_2;
        ST_SETUP_2:
            next_state = ST_COMPUTE;
        ST_COMPUTE:
            next_state = ST_IDLE;
        default:
            next_state = ST_IDLE;
        endcase
    end

    always_comb
    begin
        curr_state_ce = '0;

        busy_set = '0;
        busy_clr = '0;

        cnt_d = cnt_q + 1;
        cnt_ce = 1'b0;

        v_ce = '0;
        z_ce = '0;

        bit_flip_err_set = 1'b0;
        preload_z_and_v = 1'b0;
        precharge_z_and_v = 1'b0;

        case (curr_state)
        ST_IDLE:
        begin
            if (compute_mult) begin
                curr_state_ce = 1'b1;
                busy_set = 1'b1;
            end
        end

        ST_SETUP_1:
        begin
            curr_state_ce = 1'b1;

            preload_z_and_v = 1'b1;
            precharge_z_and_v = 1'b1;

            v_ce = 1'b1;
            z_ce = 1'b1;
        end

        ST_SETUP_2:
        begin
            curr_state_ce = 1'b1;

            cnt_d = 0;
            cnt_ce = 1'b1;

            preload_z_and_v = 1'b1;

            v_ce = 1'b1;
            z_ce = 1'b1;
        end

        ST_COMPUTE:
        begin
            cnt_ce = 1'b1;

            v_ce = 1'b1;
            if (operand_y[cnt_q]) begin
                z_ce = 1'b1;
            end

            if (cnt_expired) begin
                curr_state_ce = 1'b1;
                busy_clr = 1'b1;
            end
        end

        default:
        begin
            bit_flip_err_set = 1'b1;
            curr_state_ce = 1'b1;
            busy_clr = 1'b1;
        end

        endcase
    end

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            curr_state <= ST_IDLE;
        end else begin
            if (curr_state_ce) begin
                curr_state <= next_state;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Datapath
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Counter
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            cnt_q <= '0;
        end else begin
            if (cnt_ce) begin
                cnt_q <= cnt_d;
            end
        end
    end

    assign cnt_expired = (cnt_q == unsigned'(P_WIDTH) - 1) ? 1'b1 : 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Z register
    ///////////////////////////////////////////////////////////////////////////////////////////

    assign rubbish_expanded = {(P_WIDTH/32){rubbish}};

    assign z_d = (precharge_z_and_v) ? rubbish_expanded :
                   (preload_z_and_v) ? '0 :
                                       z_q ^ v_q;

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            z_q <= '0;
        end else begin
            if (z_ce) begin
                z_q <= z_d;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // V register
    ///////////////////////////////////////////////////////////////////////////////////////////

    assign v_shifted = {1'b0, v_q[0:P_WIDTH-2]};

    assign v_xor_val = (v_q[127]) ? P_POLYNOMIAL[0:P_WIDTH-1] : '0;

    assign v_d = (precharge_z_and_v) ? rubbish_expanded :
                   (preload_z_and_v) ? operand_x :
                                       v_shifted ^ v_xor_val;

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            v_q <= '0;
        end else begin
            if (v_ce) begin
                v_q <= v_d;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////
    // Busy flag
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            busy <= 1'b0;
        end else begin
            if (busy_set) begin
                busy <= 1'b1;
            end else if (busy_clr) begin
                busy <= 1'b0;
            end
        end
    end

    assign result = z_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registered bit_flip_error
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            bit_flip_err_q <= 1'b0;
        end else begin
            if (bit_flip_err_set) begin
                bit_flip_err_q <= 1'b1;
            end
        end
    end

    assign bit_flip_err = bit_flip_err_q;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////

    // synthesis translate_off
    // synthesis translate_on

endmodule