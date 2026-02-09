/**************************************************************************************************
* ISAP Controller - Handshake handler
*
* Implements:
*   - Handshake initiator for RBUS, KBUS and RAM Buffer handshake interfaces.
*   - Started by ISAP controller FSM (hsk_start, hsk_kind)
*   - Signals back to ISAP controller:
*       - When GNT signal on the active handshake interface was raised and ISAP Controller FSM
*         can thus sample the read data (hsk_sample).
*       - When handshake finished and ISAP Controller FSM can proceed (hsk_done).
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_isap_controller_hsk_handler import ts_isap_k_128_pkg::*; import fss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys_stealed     ,
        input  logic            rst                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interface to ISAP Controller FSM
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            hsk_start           ,
        input  t_isap_hsk_kind  hsk_kind            ,
        output logic            hsk_done            ,
        output logic            hsk_sample          ,
        input  logic            rbus_fresh_d        ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Interface to Datapath and Handshake interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////

        // KBUS
        output logic            kbus_req            ,
        input  logic            kbus_gnt            ,
        output logic            kbus_req_set        ,
        output logic            kbus_req_clr        ,

        // RBUS
        output logic            rbus_req            ,
        input  logic            rbus_gnt            ,
        output logic            rbus_fresh          ,

        // RAM Buffer interface
        output logic            isap_ram_req        ,
        input  logic            isap_ram_gnt        ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Other
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            bit_flip_err
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // One-hot FSM
    //
    // One-hot encoding chosen because hsk_sample and hsk_done are then directly outputed from
    // a flip-flop.
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // States are enumerated as int constants on purpose because HSK handler is truly one-hot
    // encoded FSM to keep paths between hsk handler and ISAP controller FSM short.
    localparam int unsigned S_IDLE                  = 0;
    localparam int unsigned S_REQ_UP                = 1;
    localparam int unsigned S_WAIT_GNT_UP           = 2;
    localparam int unsigned S_REQ_DOWN              = 3;
    localparam int unsigned S_WAIT_GNT_DOWN         = 4;
    localparam int unsigned S_DONE                  = 5;

    logic [5:0]             curr_state              ;
    logic [5:0]             next_state              ;
    logic                   curr_state_ce           ;

    logic                   rbus_req_set            ;
    logic                   rbus_req_clr            ;

    logic                   isap_ram_req_set        ;
    logic                   isap_ram_req_clr        ;

    t_isap_hsk_kind         hsk_kind_q              ;
    logic                   hsk_kind_ce             ;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Next state decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        unique case (1'b1)
        curr_state[S_IDLE]:
            next_state = 1'b1 << S_REQ_UP;

        curr_state[S_REQ_UP]:
            next_state = 1'b1 << S_WAIT_GNT_UP ;

        curr_state[S_WAIT_GNT_UP]:
            next_state = 1'b1 << S_REQ_DOWN;

        curr_state[S_REQ_DOWN]:
            next_state = 1'b1 << S_WAIT_GNT_DOWN;

        curr_state[S_WAIT_GNT_DOWN]:
            next_state = 1'b1 << S_DONE;

        curr_state[S_DONE]:
            next_state = 1'b1 << S_IDLE;

        default:
            next_state = 1'b1 << S_IDLE;
        endcase;
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Output decoder
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin

        kbus_req_set = '0;
        kbus_req_clr = '0;

        rbus_req_set = '0;
        rbus_req_clr = '0;

        isap_ram_req_set = '0;
        isap_ram_req_clr = '0;

        hsk_done = '0;
        hsk_sample = '0;
        hsk_kind_ce = '0;

        curr_state_ce = '0;
        bit_flip_err = '0;

        unique case (1'b1)
        curr_state[S_IDLE]:
        begin
            if (hsk_start) begin
                curr_state_ce = 1'b1;
                hsk_kind_ce = 1'b1;
            end
        end

        curr_state[S_REQ_UP]:
        begin
            curr_state_ce = 1'b1;
            case (hsk_kind_q)
            C_ISAP_HSK_RBUS:    rbus_req_set     = 1'b1;
            C_ISAP_HSK_KBUS:    kbus_req_set     = 1'b1;
            default:            isap_ram_req_set = 1'b1;
            endcase;
        end

        curr_state[S_WAIT_GNT_UP]:
        begin
            case (hsk_kind_q)
            C_ISAP_HSK_RBUS:
                if (rbus_gnt) begin
                    curr_state_ce = 1'b1;
                end
            C_ISAP_HSK_KBUS:
                if (kbus_gnt) begin
                    curr_state_ce = 1'b1;
                end
            default:
                if (isap_ram_gnt) begin
                    curr_state_ce = 1'b1;
                end
            endcase;
        end

        curr_state[S_REQ_DOWN]:
        begin
            curr_state_ce = 1'b1;
            hsk_sample = 1'b1;
            case (hsk_kind_q)
            C_ISAP_HSK_RBUS:    rbus_req_clr     = 1'b1;
            C_ISAP_HSK_KBUS:    kbus_req_clr     = 1'b1;
            default:            isap_ram_req_clr = 1'b1;
            endcase;
        end

        curr_state[S_WAIT_GNT_DOWN]:
        begin
            case (hsk_kind_q)
            C_ISAP_HSK_RBUS:
                if (~rbus_gnt) begin
                    curr_state_ce = 1'b1;
                end
            C_ISAP_HSK_KBUS:
                if (~kbus_gnt) begin
                    curr_state_ce = 1'b1;
                end
            default:
                if (~isap_ram_gnt) begin
                    curr_state_ce = 1'b1;
                end
            endcase;
        end

        curr_state[S_DONE]:
        begin
            hsk_done = 1'b1;
            curr_state_ce = 1'b1;
        end

        default:
        begin
            bit_flip_err = 1'b1;
            curr_state_ce = 1'b1;
        end

        endcase;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // State register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            curr_state <= (1'b1 << S_IDLE);
        end else begin
            if (curr_state_ce) begin
                curr_state <= next_state;
            end
        end
    end

    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            hsk_kind_q <= C_ISAP_HSK_RBUS;
        end else begin
            if (hsk_kind_ce) begin
                hsk_kind_q <= hsk_kind;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Handshake buses requests
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            kbus_req            <= '0;
            rbus_req            <= '0;
            rbus_fresh          <= '0;
            isap_ram_req        <= '0;
        end else begin
            if (kbus_req_set) begin
                kbus_req        <= 1'b1;
            end else if (kbus_req_clr) begin
                kbus_req        <= 1'b0;
            end

            if (rbus_req_set) begin
                rbus_req        <= 1'b1;
                rbus_fresh      <= rbus_fresh_d;
            end else if (rbus_req_clr) begin
                rbus_req        <= 1'b0;
                rbus_fresh      <= 1'b0;
            end

            if (isap_ram_req_set) begin
                isap_ram_req    <= 1'b1;
            end else if (isap_ram_req_clr) begin
                isap_ram_req    <= 1'b0;
            end
        end
    end

endmodule