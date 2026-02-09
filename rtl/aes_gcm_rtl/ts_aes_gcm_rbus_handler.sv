/**************************************************************************************************
***************************************************************************************************
*
*  RBUS Handler
*
***************************************************************************************************
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_aes_gcm_rbus_handler (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Controller interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        rbh_start,
        input  logic                        rbh_fresh,
        output logic                        rbh_sample,
        output logic                        rbh_done,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AES Core interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        aes_entropy_req,
        output logic                        aes_entropy_ack,
        output logic [31:0]                 aes_entropy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RBUS interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        rbus_req,
        input  logic                        rbus_gnt,
        output logic                        rbus_fresh,
        input  logic [31:0]                 rbus_data,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Error statuses
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        bit_flip_err
    );

    // Encoding generated with:
    // $ ./util/design/sparse-fsm-encode.py -d 4 -m 5 -n 7 \
    //      -s 2829597918 --language=sv
    //
    // Hamming distance histogram:
    //
    //  0: --
    //  1: --
    //  2: --
    //  3: --
    //  4: |||||||||||||||||||| (90.00%)
    //  5: --
    //  6: || (10.00%)
    //  7: --
    //
    // Minimum Hamming distance: 4
    // Maximum Hamming distance: 6
    // Minimum Hamming weight: 2
    // Maximum Hamming weight: 6
    //
    typedef enum logic [6:0] {
        S_IDLE          = 7'b0100001,

        S_CTRL_PHASE_1  = 7'b0010111,
        S_CTRL_PHASE_2  = 7'b1001110,

        S_AES_PHASE_1   = 7'b1111011,
        S_AES_PHASE_2   = 7'b0011000
    } t_rbh_fsm;

    t_rbh_fsm curr_state;
    t_rbh_fsm next_state;
    logic     curr_state_ce;

    logic     rbus_req_set;
    logic     rbus_req_clr;
    logic     rbus_fresh_d;

    logic     aes_entropy_ack_set;
    logic     aes_entropy_ack_clr;

    logic     aes_entropy_ce;

    logic     bit_flip_err_set;
    logic     bit_flip_err_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        case (curr_state)
        S_IDLE:
            // If controller asks for random data, it has always priority because it does not
            // have an interface to stall it! A proper operation is guaranteed when a controller
            // that drives rbh_* signals does following handling:
            //   - Set rbh_start=1 (and at the same time rbh_fresh=1)
            //   - Wait until rbh_done=1
            //   At some point in time when waiting for rbh_done=1, the controller shall sample
            //   rbus_data in cycle when rbh_sample=1
            if (rbh_start) begin
                next_state = S_CTRL_PHASE_1;
            end else begin
                next_state = S_AES_PHASE_1;
            end

        S_CTRL_PHASE_1:
            next_state = S_CTRL_PHASE_2;

        S_CTRL_PHASE_2:
            next_state = S_IDLE;

        S_AES_PHASE_1:
            next_state = S_AES_PHASE_2;

        S_AES_PHASE_2:
            next_state = S_IDLE;

        default:
            next_state = S_IDLE;
        endcase;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Current state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        curr_state_ce = '0;

        rbus_req_set = '0;
        rbus_req_clr = '0;

        rbus_fresh_d = rbus_fresh;
        bit_flip_err_set = '0;

        rbh_done = '0;
        rbh_sample = '0;

        aes_entropy_ack_set = '0;
        aes_entropy_ack_clr = '0;

        aes_entropy_ce = '0;

        case (curr_state)
        S_IDLE:
        begin
            if (rbh_start | aes_entropy_req) begin
                curr_state_ce = 1'b1;
                rbus_req_set = 1'b1;

                if (rbh_start) begin
                    rbus_fresh_d = rbh_fresh;
                end else begin
                    rbus_fresh_d = 1'b1;
                end
            end
        end

        S_CTRL_PHASE_1:
        begin
            if (rbus_gnt) begin
                curr_state_ce = 1'b1;
                rbus_req_clr = 1'b1;
                rbus_fresh_d = 1'b0;
                rbh_sample = 1'b1;
            end
        end

        S_CTRL_PHASE_2:
        begin
            if (!rbus_gnt) begin
                curr_state_ce = 1'b1;
                rbh_done = 1'b1;
            end
        end

        S_AES_PHASE_1:
            if (rbus_gnt) begin
                curr_state_ce = 1'b1;
                aes_entropy_ack_set = 1'b1;
                aes_entropy_ce = 1'b1;
                rbus_req_clr = 1'b1;
                rbus_fresh_d = 1'b0;
            end

        S_AES_PHASE_2:
            if (!rbus_gnt & !aes_entropy_req) begin
                curr_state_ce = 1'b1;
                aes_entropy_ack_clr = 1'b1;
            end

        default:
        begin
            curr_state_ce = 1'b1;
            bit_flip_err_set = 1'b1;
            rbh_done = 1'b1;
        end

        endcase;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            curr_state <= S_IDLE;
        end else begin
            if (curr_state_ce) begin
                curr_state <= next_state;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Request and Fresh flops
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            rbus_req <= '0;
            rbus_fresh <= '0;
            aes_entropy_ack <= '0;

        end else begin

            if (rbus_req_set) begin
                rbus_req <= 1'b1;
            end else if (rbus_req_clr) begin
                rbus_req <= 1'b0;
            end else begin
                rbus_req <= rbus_req;
            end

            if (aes_entropy_ack_set) begin
                aes_entropy_ack <= 1'b1;
            end else if (aes_entropy_ack_clr) begin
                aes_entropy_ack <= 1'b0;
            end else begin
                aes_entropy_ack <= aes_entropy_ack;
            end

            rbus_fresh <= rbus_fresh_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registered random data for AES entropy request
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            aes_entropy <= '0;
        end else begin
            if (aes_entropy_ce) begin
                aes_entropy <= rbus_data;
            end
        end
    end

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

endmodule

