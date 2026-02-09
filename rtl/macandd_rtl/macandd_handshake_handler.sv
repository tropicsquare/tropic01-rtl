/**************************************************************************************************
* MAC and destroy - Handshake handler
*
*   Description:
*       Receives requests from MACANDD controller FSM and initiates handshake on following
*       interfaces:
*           - Command Processing Block (Read and Write)
*           - Flash (Read and Write)
*           - Random Number (Read)
*           - Key (Read)
*       Signals back moments in time on during handshake sequence:
*           - hsh_req_set       - Request is about to be set
*           - hsh_req_clr       - Request is about to be cleared
*           - hsh_read_sample   - Read data are valid.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module macandd_handshake_handler import macandd_pkg::*; (

        // Reset and clock
        input   logic                           clk_sys_stealed,
        input   logic                           rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Communication with MAC-and-Destroy controller
        ///////////////////////////////////////////////////////////////////////////////////////////
        
        // Start / Done indication
        input   logic                           hsh_start,
        output  logic                           hsh_done,

        // Signals for control of signals coupled with handshake interface
        output  logic                           hsh_req_set,
        output  logic                           hsh_req_clr,
        output  logic                           hsh_read_sample,

        // Handshake interface type
        input   t_hs_ifc_type                   hs_ifc_type,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Handshake interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////
    
        // CPB interface
        output logic                            macandd_data_req,
        input  logic                            macandd_data_gnt,

        // KHU interface
        output logic                            macandd_key_req,
        input  logic                            macandd_key_gnt,

        // RNG interface
        output logic                            macandd_rng_req,
        input  logic                            macandd_rng_gnt,

        // Flash interface
        output logic                            macandd_flash_req,
        input  logic                            macandd_flash_gnt,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Status signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            err_hsh
    );

    // We choose one hot-encoding so that hsh_req and hsh_clr automata outut corresponds
    // to a single flip-flop! This-way hsh_req and hsh_clr have shortest possible paths
    // on the way to main controller!
    typedef enum logic [5:0] {
        S_HSKH_IDLE         = 6'b000001,

        S_HSKH_REQ_SET      = 6'b000010,
        S_HSKH_GNT_WAIT_1   = 6'b000100,
        S_HSKH_REQ_CLR      = 6'b001000,
        S_HSKH_GNT_WAIT_0   = 6'b010000,

        // This state is not strictly necessary, but it is a reserve of one clock cycle in
        // communication with MAC And Destroy controller!
        S_HSKH_GNT_DONE     = 6'b100000
    } t_macandd_handshake_handler_fsm;

    // Automata
    t_macandd_handshake_handler_fsm   curr_state;
    t_macandd_handshake_handler_fsm   next_state;

    logic                             gnt_muxed;
    logic                             hsh_read_sample_d;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Choose source for Grant based on currently used handshake interface
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        gnt_muxed = 1'b0;

        case (hs_ifc_type)
            C_HSK_CPB:
                gnt_muxed = macandd_data_gnt;
            C_HSK_FLASH:
                gnt_muxed = macandd_flash_gnt;
            C_HSK_RNG:
                gnt_muxed = macandd_rng_gnt;
            C_HSK_KEY:
                gnt_muxed = macandd_key_gnt;
        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // FSM
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        err_hsh = 1'b0;

        case (curr_state)
            S_HSKH_IDLE:
                if (hsh_start) begin
                    next_state = S_HSKH_REQ_SET;
                end else begin
                    next_state = S_HSKH_IDLE;
                end

            S_HSKH_REQ_SET:
                next_state = S_HSKH_GNT_WAIT_1;

            S_HSKH_GNT_WAIT_1:
                if (gnt_muxed) begin
                    next_state = S_HSKH_REQ_CLR;
                end else begin
                    next_state = S_HSKH_GNT_WAIT_1;
                end

            S_HSKH_REQ_CLR:
                next_state = S_HSKH_GNT_WAIT_0;

            S_HSKH_GNT_WAIT_0:
                if (!gnt_muxed) begin
                    next_state = S_HSKH_GNT_DONE;
                end else begin
                    next_state = S_HSKH_GNT_WAIT_0;
                end
            
            S_HSKH_GNT_DONE:
                next_state = S_HSKH_IDLE;

            default:
                begin
                    next_state = S_HSKH_IDLE;
                    err_hsh = 1'b1;
                end
        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Current state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        hsh_req_set = 1'b0;
        hsh_req_clr = 1'b0;
        hsh_read_sample_d = 1'b0;

        hsh_done = 1'b0;
    
        // This coding style should give truly one-hot encoded state machine!
        // This-way hsh_req_set, hsh_req_clr and hsh_done should be direct output of a flop!
        unique0 case (1'b1)
            // S_HSKH_REQ_SET
            curr_state[1]:
                hsh_req_set = 1'b1;

            // S_HSKH_GNT_WAIT_1
            curr_state[2]:
                // We sample data provided by target when gnt=1, this is when initiator should
                // have provided the data to us! We register the hsh_read_sample not to have
                // path from GNT going deep into the design! We can afford it, since in the
                // next cycle req is still 1, and cleared only after that cycle. Thus external
                // provided of data valid with gnt must still hold the data valid to comply
                // with the handshake protocol!
                if (gnt_muxed) begin
                    hsh_read_sample_d = 1'b1;
                end
            
            // S_HSKH_REQ_CLR
            curr_state[3]:
                hsh_req_clr = 1'b1;

            // S_HSKH_GNT_DONE
            curr_state[5]:
                hsh_done = 1'b1;

        endcase
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            curr_state <= S_HSKH_IDLE;
        end else begin
            curr_state <= next_state;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Outputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register read sample
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            hsh_read_sample <= 1'b0;
        end else begin
            hsh_read_sample <= hsh_read_sample_d;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Request signals for handshake interfaces
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            macandd_data_req    <= 1'b0;
            macandd_key_req     <= 1'b0;
            macandd_rng_req     <= 1'b0;
            macandd_flash_req   <= 1'b0;
        end else begin
            
            if (hsh_req_set) begin
                case (hs_ifc_type)
                    C_HSK_CPB:
                        macandd_data_req    <= 1'b1;
                    C_HSK_FLASH:
                        macandd_flash_req   <= 1'b1;
                    C_HSK_RNG:
                        macandd_rng_req     <= 1'b1;
                    C_HSK_KEY:
                        macandd_key_req     <= 1'b1;
                endcase

            end else if (hsh_req_clr) begin
                case (hs_ifc_type)
                    C_HSK_CPB:
                        macandd_data_req    <= 1'b0;
                    C_HSK_FLASH:
                        macandd_flash_req   <= 1'b0;
                    C_HSK_RNG:
                        macandd_rng_req     <= 1'b0;
                    C_HSK_KEY:
                        macandd_key_req     <= 1'b0;
                endcase

            // By default assign previous value explicitly, no need to auto-gate!
            end else begin
                macandd_data_req    <= macandd_data_req;
                macandd_flash_req   <= macandd_flash_req;
                macandd_rng_req     <= macandd_rng_req;
                macandd_key_req     <= macandd_key_req;
            end
        end
    end

endmodule