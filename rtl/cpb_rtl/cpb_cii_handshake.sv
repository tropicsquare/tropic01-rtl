/***************************************************************************************************
* Command Processing Block - CII Handshake
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_cii_handshake
  import cpb_pkg::*;
(
  input  logic                 clk_sys_stealed,
  input  logic                 rst,
  ////////////////////////////////////////////////////////////////////
  // CII interface (only controll signals)
  ////////////////////////////////////////////////////////////////////
  input  logic                 cii_req,
  output logic                 cii_gnt,
  input  logic                 cii_write,
  // Control and status registers
  input  logic                 config_epck,
  input  T_STATUS_REG          status_reg,
  ////////////////////////////////////////////////////////////////////
  // Contro signals to Mailbox
  ////////////////////////////////////////////////////////////////////
  output logic                 cmd_buffer_write,
  output logic                 res_buffer_read_data,
  output logic                 res_buffer_read_rua,
  output logic                 res_buffer_read_zero,
  output logic                 res_buffer_read_rand,
  ////////////////////////////////////////////////////////////////////
  // Control signals to REGISTER_MAP
  ////////////////////////////////////////////////////////////////////
  output logic                 status_rua_clear,
  // CII counters
  output logic        [15 : 0] cii_counters_write_cnt,
  output logic        [15 : 0] cii_counters_read_cnt,
  ////////////////////////////////////////////////////////////////////
  // Error output
  ////////////////////////////////////////////////////////////////////
  output logic                 bit_flip_err
);

  // CII Handshake FSM
  // encoding generated with ot_sparse_encoding.py script with mimimum Hamming distance d_min = 4
  // command : python ot_sparse_encoding.py -d 4 -m 4 -n 6

  typedef enum logic [5:0] {
    S_IDLE   = 6'b011110,
    S_MBX_OP = 6'b101011,
    S_GNT    = 6'b100100,
    S_FIN    = 6'b010001
  } T_FSM_STATE;

  T_FSM_STATE          state_q;
  T_FSM_STATE          state_d;

  // CII WRITE  capture register
  logic                write_ce;
  logic                write_q;

  // CII_GNT register
  logic                cii_gnt_d;
  logic                cii_gnt_q;

  // CII counters
  logic                cnt_clear;  // clear READ and WRITE counters

  logic                write_cnt_incr;
  logic       [15 : 0] write_cnt_q;
  logic       [15 : 0] write_cnt_d;

  logic                read_cnt_incr;
  logic       [15 : 0] read_cnt_q;
  logic       [15 : 0] read_cnt_d;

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
        if (cii_req) begin
          if (config_epck & (~status_reg.pcd) & cii_write) begin
            // FSM will wait until Privilige Check is done
            state_d = S_IDLE;
          end else begin
            state_d = S_MBX_OP;
          end
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_MBX_OP: begin
        state_d = S_GNT;
      end
      ////////////////////////////////////////////////////////////////////
      S_GNT: begin
        if (~cii_req) begin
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

  assign op_enabled = config_epck & status_reg.pcd & (~status_reg.cna);

  always_comb begin : b_fsm_output
    // dafault output
    write_ce             = 1'b0;

    cnt_clear            = 1'b0;
    write_cnt_incr       = 1'b0;
    read_cnt_incr        = 1'b0;

    cmd_buffer_write     = 1'b0;
    res_buffer_read_data = 1'b0;
    res_buffer_read_rua  = 1'b0;
    res_buffer_read_zero = 1'b0;
    res_buffer_read_rand = 1'b0;

    status_rua_clear     = 1'b0;

    cii_gnt_d            = 1'b0;

    bit_flip_err         = 1'b0;

    unique case (state_q)
      S_IDLE: begin
        // clear WRITE/READ counters when there is new L3 Command (~STATUS[PCD])
        cnt_clear = cii_req & (~status_reg.pcd) & config_epck;
        // capture CII operation
        write_ce  = cii_req;
      end
      ////////////////////////////////////////////////////////////////////
      S_MBX_OP: begin
        // CMD_BUFFER_WRITE
        cmd_buffer_write = write_q & op_enabled;
        // RES_BUFFER READ
        res_buffer_read_data = (~write_q) & op_enabled;
        res_buffer_read_rua = (~write_q) & (~op_enabled) & status_reg.rua;
        res_buffer_read_zero = (~write_q) & (~op_enabled) & (~status_reg.rua);
      end
      ////////////////////////////////////////////////////////////////////
      S_GNT: begin
        cii_gnt_d = 1'b1;
      end
      ////////////////////////////////////////////////////////////////////
      S_FIN: begin
        res_buffer_read_rand = ~write_q;
        write_cnt_incr       = write_q;
        read_cnt_incr        = ~write_q;
        status_rua_clear     = ~write_q;
      end
      ////////////////////////////////////////////////////////////////////
      default: begin
        bit_flip_err = 1'b1;
      end
    endcase
  end

  ////////////////////////////////////////////////////////////////////
  // CII_WRITE register
  ////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_write_reg
    if (rst) begin
      write_q <= 1'b0;
    end else if (write_ce) begin
      write_q <= cii_write;
    end else begin
      write_q <= write_q;
    end
  end

  ////////////////////////////////////////////////////////////////////
  // CII_GNT register
  ////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_cii_gnt
    if (rst) begin
      cii_gnt_q <= 1'b0;
    end else begin
      cii_gnt_q <= cii_gnt_d;
    end
  end

  ////////////////////////////////////////////////////////////////////
  // CII counters
  ////////////////////////////////////////////////////////////////////

  assign read_cnt_d  = read_cnt_q + 1;
  assign write_cnt_d = write_cnt_q + 1;

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_read_cnt
    if (rst) begin
      read_cnt_q <= '0;
    end else if (cnt_clear) begin
      read_cnt_q <= '0;
    end else if (read_cnt_incr) begin
      read_cnt_q <= read_cnt_d;
    end
  end

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_write_cnt
    if (rst) begin
      write_cnt_q <= '0;
    end else if (cnt_clear) begin
      write_cnt_q <= '0;
    end else if (write_cnt_incr) begin
      write_cnt_q <= write_cnt_d;
    end
  end

  ////////////////////////////////////////////////////////////////////
  // Output assignments
  ////////////////////////////////////////////////////////////////////

  assign cii_gnt                = cii_gnt_q;
  assign cii_counters_read_cnt  = read_cnt_q;
  assign cii_counters_write_cnt = write_cnt_q;

endmodule
