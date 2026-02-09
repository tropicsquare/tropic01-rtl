/***************************************************************************************************
* Key Distribution Block - Controller (address decoding)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_controller
  import kdb_pkg::*;
#(
    parameter int            G_NUM_KBUS_SLAVES,
    parameter int            G_NUM_DMI_MASTERS,
    parameter int            G_NUM_CONFIG_MEM_ENTRIES,
    parameter logic [31 : 0] G_DMI_LOW_ADDRESSES     [G_NUM_DMI_MASTERS],
    parameter logic [31 : 0] G_DMI_ADDRESSES_MASK    [G_NUM_DMI_MASTERS],

    // local params
    localparam P_NUM_MASTERS = G_NUM_DMI_MASTERS + C_NUM_NONDMI_MASTERS
) (
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                                       clk_sys_stealed,
  input  logic                                       rst,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // CMEM interface
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                                       cmem_match,
  input  T_CMEM_UNPACKED                             cmem_data,
  output logic                                       cmem_req,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // KBUS slaves
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic           [G_NUM_KBUS_SLAVES - 1 : 0] decode_start,
  output logic           [G_NUM_KBUS_SLAVES - 1 : 0] decode_finish,
  output logic           [    P_NUM_MASTERS - 1 : 0] decode_request,
  output logic           [                   31 : 0] decode_address,
  input  logic           [                    7 : 0] kbus_type              [G_NUM_KBUS_SLAVES],
  input  logic           [                    7 : 0] kbus_slot              [G_NUM_KBUS_SLAVES],
  input  logic           [                    7 : 0] kbus_offset            [G_NUM_KBUS_SLAVES],
  ///////////////////////////////////////////////////////////////////////////////////////////
  // Crossbar
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic           [    P_NUM_MASTERS - 1 : 0] master_granted,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // To/From Register Map
  ///////////////////////////////////////////////////////////////////////////////////////////
  input  logic                                       config_mode_debug,
  input  logic                                       config_mode_normal,
  output logic                                       status_ktype_err_set,
  output logic                                       status_mem_map_err_set,
  output logic                                       status_deadlock_set,
  output logic           [                    7 : 0] status_act_ktype,
  ///////////////////////////////////////////////////////////////////////////////////////////
  // To/From Register Map
  ///////////////////////////////////////////////////////////////////////////////////////////
  output logic                                       bit_flip_err_controller
);

  // encoding generated with ot_sparse_encoding.py script with mimimum Hamming distance d_min = 4
  // command : python ot_sparse_encoding.py -d 4 -m 9 -n 8

  typedef enum logic [7 : 0] {
    S_IDLE            = 8'b11100110,
    S_SET_MODE        = 8'b11001101,
    S_GET_CONFIG      = 8'b11010011,
    S_GET_SLAVE_TYPE  = 8'b00100000,
    S_GET_DMI_MASTER  = 8'b00001110,
    S_GET_DMI_ADDRESS = 8'b10011000,
    S_DEBUG           = 8'b01111100,
    S_DEADLOCK_DETECT = 8'b10111111,
    S_ACK             = 8'b01101011
  } T_FSM_STATES;


  T_FSM_STATES                             fsm_state_q;
  T_FSM_STATES                             fsm_state_c;

  // Combo logic
  logic                                    request_error_c;
  logic                                    request_error_nomode_c;
  logic                                    status_ktype_err_set_c;
  logic                                    status_mem_map_err_set_c;
  logic                                    status_deadlock_set_c;
  logic                                    request_debug_c;
  logic                                    request_puf_c;
  logic                                    request_dmi_c;
  logic                                    status_act_ktype_ce;
  logic                                    kbus_select_ce;
  logic                                    dmi_addr_capture;
  logic                                    puf_challenge_capture;

  // KBUS mux with one-hot select
  logic        [                    7 : 0] kbus_type_mux;
  logic        [                    7 : 0] kbus_slot_mux;
  logic        [                    7 : 0] kbus_offset_mux;

  // PUF offset comparator
  logic                                    puf_request_comp;
  // DMI address range comparator
  logic        [G_NUM_DMI_MASTERS - 1 : 0] dmi_addr_match;

  // DMI address/PUF challenge calculation
  logic        [                   31 : 0] dmi_mask_mux;
  logic        [                   31 : 0] dmi_addr;
  logic        [                   31 : 0] puf_challenge;

  // status_act_ktype register
  logic        [                    7 : 0] status_act_ktype_q;

  // KBUS selection register
  logic        [G_NUM_KBUS_SLAVES - 1 : 0] kbus_select_q;
  logic        [G_NUM_KBUS_SLAVES - 1 : 0] kbus_select_c;

  // Decoded master to which transaction has to be wired
  logic        [    P_NUM_MASTERS - 1 : 0] decode_request_q;

  // KBUS address/challeng register
  logic        [                   31 : 0] decode_address_q;

  ///////////////////////////////////////////////////////////////////////////////////////////
  // FSM state register
  ///////////////////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_fsm_state_reg
    if (rst) begin
      fsm_state_q <= S_IDLE;
    end else begin
      fsm_state_q <= fsm_state_c;
    end
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // FSM combo logic
  ///////////////////////////////////////////////////////////////////////////////////////////

  always_comb begin : b_fsm_next

    // default FSM state assignment
    fsm_state_c              = fsm_state_q;

    // combinatorial signals dafault
    cmem_req                 = 1'b0;
    kbus_select_ce           = 1'b0;
    status_act_ktype_ce      = 1'b0;

    request_error_nomode_c   = 1'b0;
    status_ktype_err_set_c   = 1'b0;
    status_mem_map_err_set_c = 1'b0;
    status_deadlock_set_c    = 1'b0;
    request_debug_c          = 1'b0;
    request_puf_c            = 1'b0;
    request_dmi_c            = 1'b0;

    dmi_addr_capture         = 1'b0;
    puf_challenge_capture    = 1'b0;
    decode_finish            = '0;

    bit_flip_err_controller  = 1'b0;

    unique case (fsm_state_q)
      S_IDLE: begin
        if (decode_start) begin
          kbus_select_ce = 1'b1;
          fsm_state_c = S_SET_MODE;
        end
      end
      ///////////////////////////////////////////////////////////////////////////////////////////
      S_SET_MODE: begin
        status_act_ktype_ce = 1'b1;
        fsm_state_c         = S_GET_CONFIG;

        unique0 case (1'b1)
          config_mode_debug: begin
            fsm_state_c = S_DEBUG;
          end
          config_mode_normal: begin
            fsm_state_c = S_GET_CONFIG;
          end
          default: begin
            request_error_nomode_c = 1'b1;
            fsm_state_c            = S_ACK;
          end
        endcase
      end
      ///////////////////////////////////////////////////////////////////////////////////////////
      S_GET_CONFIG: begin
        cmem_req = 1'b1;
        if (cmem_match) begin
          fsm_state_c = S_GET_SLAVE_TYPE;
        end else begin
          status_ktype_err_set_c = 1'b1;
          fsm_state_c            = S_ACK;
        end
      end
      ///////////////////////////////////////////////////////////////////////////////////////////
      S_GET_SLAVE_TYPE: begin
        if (puf_request_comp) begin
          request_puf_c         = 1'b1;
          puf_challenge_capture = 1'b1;
          fsm_state_c           = S_DEADLOCK_DETECT;
        end else begin
          fsm_state_c = S_GET_DMI_MASTER;
        end
      end
      ///////////////////////////////////////////////////////////////////////////////////////////
      S_GET_DMI_MASTER: begin
        if (dmi_addr_match) begin
          request_dmi_c = 1'b1;
          fsm_state_c   = S_GET_DMI_ADDRESS;
        end else begin
          status_mem_map_err_set_c = 1'b1;
          fsm_state_c              = S_ACK;
        end
      end
      ///////////////////////////////////////////////////////////////////////////////////////////
      S_GET_DMI_ADDRESS: begin
        dmi_addr_capture = 1'b1;
        fsm_state_c      = S_DEADLOCK_DETECT;
      end
      ///////////////////////////////////////////////////////////////////////////////////////////
      S_DEADLOCK_DETECT: begin
        if (decode_request_q & master_granted) begin
          status_deadlock_set_c = 1'b1;
        end
        fsm_state_c = S_ACK;
      end

      ///////////////////////////////////////////////////////////////////////////////////////////
      S_DEBUG: begin
        request_debug_c = 1'b1;
        fsm_state_c     = S_ACK;
      end
      ///////////////////////////////////////////////////////////////////////////////////////////
      S_ACK: begin
        decode_finish = kbus_select_q;
        fsm_state_c   = S_IDLE;
      end
      ///////////////////////////////////////////////////////////////////////////////////////////
      default: begin
        bit_flip_err_controller = 1'b1;
      end
    endcase
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // KBUS/GENERIC multiplexers with one-hot select
  ///////////////////////////////////////////////////////////////////////////////////////////

  kdb_ohot_mux #(
      .G_WORD_WIDTH(8),
      .G_WORD_COUNT(G_NUM_KBUS_SLAVES)
  ) i_kdb_ohot_mux_kbus_type (
      .select  (kbus_select_q),
      .words_in(kbus_type),
      .word_out(kbus_type_mux)
  );

  kdb_ohot_mux #(
      .G_WORD_WIDTH(8),
      .G_WORD_COUNT(G_NUM_KBUS_SLAVES)
  ) i_kdb_ohot_mux_kbus_slot (
      .select  (kbus_select_q),
      .words_in(kbus_slot),
      .word_out(kbus_slot_mux)
  );

  kdb_ohot_mux #(
      .G_WORD_WIDTH(8),
      .G_WORD_COUNT(G_NUM_KBUS_SLAVES)
  ) i_kdb_ohot_mux_kbus_offset (
      .select  (kbus_select_q),
      .words_in(kbus_offset),
      .word_out(kbus_offset_mux)
  );

  kdb_ohot_mux #(
      .G_WORD_WIDTH(32),
      .G_WORD_COUNT(G_NUM_DMI_MASTERS)
  ) i_kdb_ohot_mux_dmi_mask (
      .select  (decode_request_q[C_DMI_BASE_MASTER_IDX+:G_NUM_DMI_MASTERS]),

      // This is Hard-coded for Tropic01 to since the original version can't be handled by verilator
      .words_in({32'h0007_FFFF, 32'h0000_FFFF}),
      .word_out(dmi_mask_mux)
  );

  ///////////////////////////////////////////////////////////////////////////////////////////
  // PUF interface comparator
  ///////////////////////////////////////////////////////////////////////////////////////////

  assign puf_request_comp = (kbus_offset_mux >= cmem_data.puf_offset) ^ cmem_data.puf_lp;

  ///////////////////////////////////////////////////////////////////////////////////////////
  // DMI address range comparator
  ///////////////////////////////////////////////////////////////////////////////////////////

  // This is hard-coded for Tropic01 since the commented original version below does not
  // work in verilator !!
  //
  // {C_FSS_ADDR_LOW,           C_OTP_ADDR_LOW}
  // {C_DMI_ADDRESSES_MASK_FSS, C_DMI_ADDRESSES_MASK_OTPSS}

  assign dmi_addr_match[0] = &(32'h0007_FFFF | (32'h05000000 ~^ cmem_data.dmi_base_address));
  assign dmi_addr_match[1] = &(32'h0000_FFFF | (32'h06000000 ~^ cmem_data.dmi_base_address));

  //generate
  //  genvar i;
  //  for (i = 0; i < G_NUM_DMI_MASTERS; i++) begin
  //    assign dmi_addr_match[i] = &(G_DMI_ADDRESSES_MASK[i] | (G_DMI_LOW_ADDRESSES[i] ~^ cmem_data.dmi_base_address));
  //  end
  //endgenerate

  ///////////////////////////////////////////////////////////////////////////////////////////
  // DMI addres/PUF challange calculation and register
  ///////////////////////////////////////////////////////////////////////////////////////////

  // OFFSET and SLOT part of DMI address shold not overlap, it should be possible to just
  // bitwise OR them
  assign dmi_addr = (cmem_data.dmi_base_address & dmi_mask_mux) +
                    ((kbus_slot_mux << cmem_data.slot_size) | kbus_offset_mux);

  assign puf_challenge = {cmem_data.puf_challenge, kbus_slot_mux, kbus_offset_mux[7:5]};


  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_decode_address_reg
    if (rst) begin
      decode_address_q <= '0;
    end else if (dmi_addr_capture) begin
      decode_address_q <= dmi_addr;
    end else if (puf_challenge_capture) begin
      decode_address_q <= puf_challenge;
    end
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // Master request register
  ///////////////////////////////////////////////////////////////////////////////////////////

  assign request_error_c = status_ktype_err_set_c    |
                           status_mem_map_err_set_c   |
                           status_deadlock_set_c |
                           request_error_nomode_c;

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_request_reg
    if (rst) begin
      decode_request_q <= '0;
    end else begin
      unique0 case (1'b1)
        request_error_c: begin
          decode_request_q                     <= '0;
          decode_request_q[C_ERROR_MASTER_IDX] <= 1'b1;
        end
        ///////////////////////////////////////////////////////////////////////////////////////////
        request_debug_c: begin
          decode_request_q                     <= '0;
          decode_request_q[C_DEBUG_MASTER_IDX] <= 1'b1;
        end
        ///////////////////////////////////////////////////////////////////////////////////////////
        request_puf_c: begin
          decode_request_q                   <= '0;
          decode_request_q[C_PUF_MASTER_IDX] <= 1'b1;
        end
        ///////////////////////////////////////////////////////////////////////////////////////////
        request_dmi_c: begin
          // only one DMI master should ever match
          decode_request_q                                           <= '0;
          decode_request_q[C_DMI_BASE_MASTER_IDX+:G_NUM_DMI_MASTERS] <= dmi_addr_match;
        end
      endcase
    end
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // Status KTYPE register
  ///////////////////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_ktype_reg
    if (rst) begin
      status_act_ktype_q <= '0;
    end else if (status_act_ktype_ce) begin
      status_act_ktype_q <= kbus_type_mux;
    end
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // KBUS select register and arbiter
  ///////////////////////////////////////////////////////////////////////////////////////////

  // fixed priority arbiter, lower index KBUS has higher priority
  always_comb begin : b_kbus_arbiter
    kbus_select_c = '0;
    foreach (kbus_select_c[i]) begin
      if (decode_start[i]) begin
        kbus_select_c[i] = 1'b1;
        break;
      end
    end
  end

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_kbus_select_reg
    if (rst) begin
      kbus_select_q <= '0;
    end else if (kbus_select_ce) begin
      kbus_select_q <= kbus_select_c;
    end
  end

  ///////////////////////////////////////////////////////////////////////////////////////////
  // Output assignments
  ///////////////////////////////////////////////////////////////////////////////////////////

  assign status_act_ktype       = status_act_ktype_q;
  assign status_ktype_err_set   = status_ktype_err_set_c;
  assign status_mem_map_err_set = status_mem_map_err_set_c;
  assign status_deadlock_set    = status_deadlock_set_c;

  assign decode_request         = decode_request_q;
  assign decode_address         = decode_address_q;

endmodule
