/**************************************************************************************************
* Secure Channel Block - Handshake handler
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module scb_handshake_handler import scb_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            clk_sys_stealed,
        input  logic            rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Configuration from register map
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [7:0]      kbus_params_kslot,
        input  logic [7:0]      kbus_params_ktype,
        input  logic [7:0]      kbus_params_koff,

        input  logic            mode_cidr,

        output logic            status_kberr_hwset,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control/Status signals from FSM
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            kbus_req_set,
        input  logic            kbus_req_clr,

        input  logic            ci_req_set,
        input  logic            ci_req_clr,

        input  logic            fsm_rbus_req_set,
        input  logic            fsm_rbus_req_clr,
        input  logic            fsm_rbus_fresh,
        output logic            fsm_rbus_gnt,

        input  logic [3:0]      cnt,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RBUS port from AES-GCM
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic            aes_gcm_rbus_req,
        output logic            aes_gcm_rbus_gnt,
        input  logic            aes_gcm_rbus_fresh,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Buses to/from outside of SCB
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            kbus_req,
        input  logic            kbus_gnt,
        output logic [3:0]      kbus_opcode,
        output logic [7:0]      kbus_type,
        output logic [7:0]      kbus_slot,
        output logic [7:0]      kbus_offset,
        input  logic            kbus_error,

        output logic            rbus_req,
        input  logic            rbus_gnt,
        output logic            rbus_fresh,

        output logic            ci_req,
        input  logic            ci_gnt,
        output logic [7:0]      ci_address,
        output logic            ci_write,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Other signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic            bit_flip_err,
        input  logic [31:0]     rubbish
    );

    // RBUS Arbiter
    typedef enum logic [2:0] {
        ARB_NONE = 3'b001,
        ARB_GCM  = 3'b010,
        ARB_FSM  = 3'b100
    } t_rbus_arb;

    t_rbus_arb      arb_q;

    logic [7:0]     cnt_offset;

    logic [7:0]     kbus_offset_d;

    logic           fsm_rbus_fresh_q;
    logic           fsm_rbus_req_q;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Counter offseting address of KBUS/CI transfers
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign cnt_offset = {2'b0, cnt, 2'b0};

    ///////////////////////////////////////////////////////////////////////////////////////////
    // KBUS
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign kbus_offset_d = kbus_params_koff + cnt_offset;

    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            kbus_req    <= '0;
            kbus_opcode <= '0;
            kbus_type   <= '0;
            kbus_slot   <= '0;
            kbus_offset <= '0;
        end else begin
            if (kbus_req_set) begin
                kbus_req    <= 1'b1;
                kbus_opcode <= P_KBUS_READ_OP;
                kbus_type   <= kbus_params_ktype;
                kbus_slot   <= kbus_params_kslot;
                kbus_offset <= kbus_offset_d;
            end else if (kbus_req_clr) begin
                kbus_req    <= 1'b0;
                kbus_opcode <= rubbish[3:0];
                kbus_type   <= rubbish[15:8];
                kbus_slot   <= rubbish[23:16];
                kbus_offset <= rubbish[31:24];
            end
        end
    end

    assign status_kberr_hwset = (kbus_gnt && kbus_error) ? 1'b1 : 1'b0;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // RBUS - Arbitrate between RBUS master in GCM and FSM.
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Request from FSM
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            fsm_rbus_req_q <= 1'b0;
            fsm_rbus_fresh_q <= 1'b0;
        end else begin
            if (fsm_rbus_req_set) begin
                fsm_rbus_req_q <= 1'b1;
                fsm_rbus_fresh_q <= fsm_rbus_fresh;
            end else if (fsm_rbus_req_clr) begin
                fsm_rbus_req_q <= 1'b0;
                fsm_rbus_fresh_q <= 1'b0;
            end
        end
    end

    // Arbiter between GCM RBUS master and FSM
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            arb_q <= ARB_NONE;
        end else begin

            // Upon transfer start, select one of the sources
            if (fsm_rbus_req_q) begin
                arb_q <= ARB_FSM;
            end else if (aes_gcm_rbus_req) begin
                arb_q <= ARB_GCM;

            // Upon transfer end, reset back to none
            end else if (!rbus_gnt) begin
                arb_q <= ARB_NONE;
            end
        end
    end

    // Multiplex the handshake interface between GCM and FSM
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            rbus_req <= '0;
            fsm_rbus_gnt <= '0;
            aes_gcm_rbus_gnt <= '0;
            rbus_fresh <= '0;
        end else begin
            case (arb_q)
            ARB_NONE:
            begin
                rbus_req <= '0;
                fsm_rbus_gnt <= '0;
                aes_gcm_rbus_gnt <= '0;
                rbus_fresh <= aes_gcm_rbus_fresh;
            end

            ARB_GCM:
            begin
                rbus_req <= aes_gcm_rbus_req;
                fsm_rbus_gnt <= '0;
                aes_gcm_rbus_gnt <= rbus_gnt;
                rbus_fresh <= '0;
            end

            ARB_FSM:
            begin
                rbus_req <= fsm_rbus_req_q;
                fsm_rbus_gnt <= rbus_gnt;
                aes_gcm_rbus_gnt <= '0;
                rbus_fresh <= fsm_rbus_fresh_q;
            end

            default:
            begin
                rbus_req <= '0;
                fsm_rbus_gnt <= '0;
                aes_gcm_rbus_gnt <= '0;
                rbus_fresh <= aes_gcm_rbus_fresh;
            end

            endcase;
        end
    end

    always_comb
    begin
        case (arb_q)
        ARB_NONE:
            bit_flip_err = 1'b0;
        ARB_GCM:
            bit_flip_err = 1'b0;
        ARB_FSM:
            bit_flip_err = 1'b0;
        default:
            bit_flip_err = 1'b1;
        endcase;
    end

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Command Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            ci_req <= '0;
            ci_address <= '0;
            ci_write <= '0;
        end else begin
            if (ci_req_set) begin
                ci_req <= 1'b1;
                ci_write <= mode_cidr;
                ci_address <= cnt_offset;
            end else if (ci_req_clr) begin
                ci_req <= 1'b0;
                ci_write <= 1'b0;
                ci_address <= rubbish[3:0];
            end
        end
    end

endmodule

