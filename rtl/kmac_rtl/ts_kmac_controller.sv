/**************************************************************************************************
* KMAC - Tropic Square implementation
*
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_kmac_controller import ts_keccak_pkg::*; #(
        // Width of input/output data [bits]
        parameter int P_DATA_WIDTH          = 32,

        // Rate of underlying Keccak permutation [bytes].
        parameter int P_RATE                = 136,

        // Width of counter
        parameter int P_CNT_WIDTH           = 6
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals from outside of the core
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        data_in_valid,
        input  logic [3:0]                  data_in_type,
        input  logic                        compute_permutation,
        input  logic                        key_in_valid,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control signals to Keccak permutation and data selector
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        kck_data_in_valid,
        output logic [3:0]                  kck_data_in_type,
        output logic                        kck_compute_permutation,

        output logic                        sel_t,
        output logic                        sel_padded_key,
        output logic [P_CNT_WIDTH-1:0]      data_index,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                        busy_keccak,
        output logic                        busy,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Error output - Indicates bit flip on FSM state vector
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                        bit_flip_err
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic                   fsm_data_in_valid;
    logic [3:0]             fsm_data_in_type;
    logic                   fsm_compute_permutation;

    logic                   busy_set;
    logic                   busy_clr;

    logic                   bit_flip_err_set;
    logic                   bit_flip_err_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Index counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [P_CNT_WIDTH-1:0] index_cnt_d;
    logic [P_CNT_WIDTH-1:0] index_cnt_q;
    logic                   index_cnt_ce;
    logic                   index_cnt_is_expired;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Controller FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    typedef enum logic [5:0] {
        ST_KMAC_IDLE                        = 6'b000001,
        ST_KMAC_LOAD_CUST_STRING            = 6'b000010,
        ST_KMAC_LOAD_CUST_STRING_FINISH     = 6'b000100,
        ST_KMAC_MSG_PERM_START              = 6'b001000,
        ST_KMAC_MSG_PERM_WAIT               = 6'b010000,
        ST_KMAC_LOAD_KEY                    = 6'b100000
    } t_keccak_ctrl_fsm;

    t_keccak_ctrl_fsm           curr_state;
    t_keccak_ctrl_fsm           next_state;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        next_state = curr_state;

        case (curr_state)
        ST_KMAC_IDLE:
            begin
                if (key_in_valid) begin
                    next_state = ST_KMAC_LOAD_CUST_STRING;
                end
            end

        ST_KMAC_LOAD_CUST_STRING:
            begin
                if (index_cnt_is_expired) begin
                    next_state = ST_KMAC_LOAD_CUST_STRING_FINISH;
                end
            end

        ST_KMAC_LOAD_CUST_STRING_FINISH:
            begin
                next_state = ST_KMAC_MSG_PERM_START;
            end

        ST_KMAC_MSG_PERM_START:
            begin
                next_state = ST_KMAC_MSG_PERM_WAIT;
            end

        ST_KMAC_MSG_PERM_WAIT:
            begin
                if (!busy_keccak) begin
                    next_state = ST_KMAC_LOAD_KEY;
                end
            end

        ST_KMAC_LOAD_KEY:
            begin
                if (index_cnt_is_expired) begin
                    next_state = ST_KMAC_IDLE;
                end
            end

        default:
            next_state = ST_KMAC_IDLE;

        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Current state
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        index_cnt_ce = 1'b0;
        index_cnt_d = index_cnt_q + 1;

        fsm_data_in_valid = 1'b0;
        fsm_data_in_type = '0;
        fsm_compute_permutation = 1'b0;

        sel_t = 1'b0;
        sel_padded_key = 1'b0;

        busy_set = 1'b0;
        busy_clr = 1'b0;

        bit_flip_err_set = 1'b0;

        case (curr_state)
        ST_KMAC_IDLE:
            begin
                if (key_in_valid) begin
                    index_cnt_ce = 1'b1;
                    index_cnt_d = '0;
                    busy_set = 1'b1;
                end
            end

        ST_KMAC_LOAD_CUST_STRING:
            begin
                fsm_data_in_valid = 1'b1;
                fsm_data_in_type = C_KCK_DIN_DATA;

                sel_t = 1'b1;
                index_cnt_ce = 1'b1;

                if (index_cnt_is_expired) begin
                    index_cnt_d = '0;
                end
            end

        ST_KMAC_LOAD_CUST_STRING_FINISH:
            begin
            end

        ST_KMAC_MSG_PERM_START:
            begin
                fsm_compute_permutation = 1'b1;
            end

        ST_KMAC_MSG_PERM_WAIT:
            begin
            end

        ST_KMAC_LOAD_KEY:
            begin
                fsm_data_in_valid = 1'b1;
                fsm_data_in_type = C_KCK_DIN_DATA;

                sel_padded_key = 1'b1;
                index_cnt_ce = 1'b1;

                if (index_cnt_is_expired) begin
                    busy_clr = 1'b1;
                end
            end

        default:
        begin
            bit_flip_err_set = 1'b1;
            busy_clr = 1'b1;
        end

        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            curr_state <= ST_KMAC_IDLE;
        end else begin
            curr_state <= next_state;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Index counter
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign index_cnt_is_expired =
        (index_cnt_q == unsigned'(((P_RATE * 8) / P_DATA_WIDTH) - 1)) ? 1'b1 : 1'b0;

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            index_cnt_q <= '0;
        end else begin
            if (index_cnt_ce) begin
                index_cnt_q <= index_cnt_d;
            end
        end
    end

    assign data_index = index_cnt_q;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Busy indication
    ///////////////////////////////////////////////////////////////////////////////////////////////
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

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Control signals to Keccak permutation
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign kck_data_in_valid = data_in_valid | fsm_data_in_valid;

    assign kck_data_in_type = (fsm_data_in_valid) ? fsm_data_in_type : data_in_type;

    assign kck_compute_permutation = fsm_compute_permutation | compute_permutation;

endmodule