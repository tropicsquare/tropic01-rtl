/***************************************************************************************************
* Command Processing Block - CPB COI handshake for ony COI interface
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_coi_handshake_coi
  import cpb_pkg::*;
(
  input  logic        clk_sys_stealed,
  input  logic        rst,
  ////////////////////////////////////////////////////////////////////
  // COI interface (only controll signals)
  ////////////////////////////////////////////////////////////////////
  input  logic        coi_req,
  output logic        coi_gnt,
  input  logic        coi_write,
  // Control and status registers
  input  T_STATUS_REG status_reg,
  input  logic        config_epck,
  input  logic        coi_idx_ohot,
  input  logic        debug_enable,
  ////////////////////////////////////////////////////////////////////
  // Contro signals to Command and Result buffers
  ////////////////////////////////////////////////////////////////////
  // Control signals output
  output logic        res_buffer_write,
  output logic        cmd_buffer_read_data,
  output logic        cmd_buffer_read_zero,
  output logic        cmd_buffer_read_rand,
  ////////////////////////////////////////////////////////////////////
  // Error output
  ////////////////////////////////////////////////////////////////////
  output  logic       bit_flip_err
);

  // COI Handshake FSM
  // encoding generated with ot_sparse_encoding.py script with mimimum Hamming distance d_min = 4
  // command : python ot_sparse_encoding.py -d 4 -m 4 -n 6

  typedef enum logic [5:0] {
    S_IDLE   = 6'b011110,
    S_MBX_OP = 6'b101011,
    S_GNT    = 6'b100100,
    S_FIN    = 6'b010001
  } T_FSM_STATE;

  T_FSM_STATE state_q;
  T_FSM_STATE state_d;

  // CII WRITE  capture register
  logic       write_ce;
  logic       write_q;

  // COI_GNT register
  logic       coi_gnt_d;
  logic       coi_gnt_q;

  // W/R operation enabled
  logic       op_enabled;

  ////////////////////////////////////////////////////////////////////
  // FSM state register
  ////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_fsm_seq
    if (rst) begin
      state_q <= S_IDLE;
    end else begin
      state_q <= state_d;
    end
  end

  ////////////////////////////////////////////////////////////////////
  // FSM next state logic
  ////////////////////////////////////////////////////////////////////

  always_comb begin : b_fsm_next_state
    // default stay in the same state
    state_d = state_q;

    case (state_q)
      ////////////////////////////////////////////////////////////////////
      S_IDLE: begin
        if (coi_req) begin
            state_d = S_MBX_OP;
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_MBX_OP: begin
        state_d = S_GNT;
      end
      ////////////////////////////////////////////////////////////////////
      S_GNT: begin
        if (~coi_req) begin
          state_d = S_FIN;
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_FIN: begin
        state_d = S_IDLE;
      end
    endcase
  end

  ////////////////////////////////////////////////////////////////////
  // FSM output logic
  ////////////////////////////////////////////////////////////////////

  assign op_enabled = config_epck & ((~status_reg.cna & status_reg.pcd & coi_idx_ohot) |
                                    debug_enable);

  always_comb begin : b_fsm_output
    // dafault output
    write_ce             = 1'b0;

    res_buffer_write     = 1'b0;
    cmd_buffer_read_data = 1'b0;
    cmd_buffer_read_zero = 1'b0;
    cmd_buffer_read_rand = 1'b0;

    coi_gnt_d            = 1'b0;

    bit_flip_err         = 1'b0;

    unique case (state_q)
      S_IDLE: begin
        // capture COI operation when there is new REQUEST
        write_ce = coi_req;
      end
      ////////////////////////////////////////////////////////////////////
      S_MBX_OP: begin

        // RES BUFFER_WRITE (coi_idx_ohot select only COI == PCR_RES[COI_ID])
        res_buffer_write     = write_q & op_enabled;
        // CMD BUFFER READ
        cmd_buffer_read_data = (~write_q) & op_enabled;
        // CMR BUFFER READ ZEROS
        cmd_buffer_read_zero = (~write_q) & (~op_enabled);
      end
      ////////////////////////////////////////////////////////////////////
      S_GNT: begin
        coi_gnt_d = 1'b1;
      end
      ////////////////////////////////////////////////////////////////////
      S_FIN: begin
        cmd_buffer_read_rand = ~write_q;
      end
      ////////////////////////////////////////////////////////////////////
      default: begin
        bit_flip_err = 1'b1;
      end
    endcase
  end

  ////////////////////////////////////////////////////////////////////
  // COI_WRITE register
  ////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_write_reg
    if (rst) begin
      write_q <= 1'b0;
    end else if (write_ce) begin
      write_q <= coi_write;
    end else begin
      write_q <= write_q;
    end
  end

  ////////////////////////////////////////////////////////////////////
  // COI_GNT register
  ////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_coi_gnt
    if (rst) begin
      coi_gnt_q <= 1'b0;
    end else begin
      coi_gnt_q <= coi_gnt_d;
    end
  end

  ////////////////////////////////////////////////////////////////////
  // Output assignments
  ////////////////////////////////////////////////////////////////////

  assign coi_gnt = coi_gnt_q;

endmodule
