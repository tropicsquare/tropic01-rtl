/***************************************************************************************************
* Command Processing Block - CPB Privilige Check controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_pcheck_ctrl
  import cpb_pkg::*;
(
  input  logic        clk_sys_stealed,
  input  logic        rst,
  ////////////////////////////////////////////////////////////////////
  // CII interface (control signals)
  ////////////////////////////////////////////////////////////////////
  input  logic        cii_req,
  input  logic        cii_write,
  ////////////////////////////////////////////////////////////////////
  // from REGISTER MAP
  ////////////////////////////////////////////////////////////////////
  input  logic        config_epck,
  input  T_STATUS_REG status_reg,        // registered state
  ////////////////////////////////////////////////////////////////////
  // Control signal outputs to DATAPATH
  ////////////////////////////////////////////////////////////////////
  output logic        pcheck_ongoing,
  //
  output logic        dmem_read,
  output logic        dmem_addr_clear,
  output logic        dmem_addr_incr,
  //
  output logic        shift_cnt_load,
  output logic        shift_cnt_decr,
  //
  output logic        cmd_val_load,
  output logic        cmd_val_shift,
  ////////////////////////////////////////////////////////////////////
  // Control signals output to REGISTER MAP
  ////////////////////////////////////////////////////////////////////
  output logic        status_pcd_set,    // set STATUS[PCD] when Privilege check is done
  output logic        status_cna_eval,
  //
  output logic        status_pcr_clear,
  output logic        status_pcr_eval,   // evaluate new STATUS[PCR] value
  //
  output logic        status_rua_eval,   // evaluate new STATUS[RUA] value
  //
  output logic        status_sec_clear,
  output logic        status_sec_eval,   // evaluate new STATUS[SEC] value
  ////////////////////////////////////////////////////////////////////
  // state from DATAPATH
  ////////////////////////////////////////////////////////////////////
  input  logic        dmem_addr_last,
  input  logic        shift_cnt_zero,
  ////////////////////////////////////////////////////////////////////
  // Error
  ////////////////////////////////////////////////////////////////////
  output logic         bit_flip_err
);

  // COI Handshake FSM
  // encoding generated with ot_sparse_encoding.py script with mimimum Hamming distance d_min = 4
  // command : python ot_sparse_encoding.py -d 4 -m 7 -n 7

  typedef enum logic [6:0] {
    S_IDLE            = 7'b1111000,
    S_INIT            = 7'b1011111,
    S_PRELOAD_SHIFT   = 7'b1000010,
    S_READ_DESC       = 7'b0001001,
    S_SHIFT           = 7'b1100101,
    S_ACCESS_CHECK    = 7'b0010100,
    S_FINISH          = 7'b0101110
  } T_FSM_STATES;

  // FSM state register
  T_FSM_STATES fsm_state_q;
  T_FSM_STATES fsm_state_d;

  /////////////////////////////////////////////////////////////////////////////
  // FSM state register
  /////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_fsm_state_reg
    if (rst) begin
      fsm_state_q <= S_IDLE;
    end else begin
      fsm_state_q <= fsm_state_d;
    end
  end

  /////////////////////////////////////////////////////////////////////////////
  // Next state decoder
  /////////////////////////////////////////////////////////////////////////////

  always_comb begin : b_fsm_comb
    case (fsm_state_q)
      S_IDLE: begin
        // New check to be run
        if (cii_req & cii_write & (~status_reg.pcd) & config_epck) begin
          fsm_state_d = S_INIT;
        end else begin
          fsm_state_d = S_IDLE;
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_INIT: begin
        fsm_state_d = S_READ_DESC;
      end
      ////////////////////////////////////////////////////////////////////
      S_READ_DESC: begin
        fsm_state_d = S_PRELOAD_SHIFT;
      end
      ////////////////////////////////////////////////////////////////////
      S_PRELOAD_SHIFT: begin
        fsm_state_d = S_SHIFT;
      end
      ////////////////////////////////////////////////////////////////////
      S_SHIFT: begin
        if (shift_cnt_zero) begin
          fsm_state_d = S_ACCESS_CHECK;
        end else begin
          fsm_state_d = S_SHIFT;
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_ACCESS_CHECK: begin
        if (dmem_addr_last) begin
          fsm_state_d = S_FINISH;
        end else begin
          fsm_state_d = S_READ_DESC;
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_FINISH: begin
        fsm_state_d = S_IDLE;
      end
      ////////////////////////////////////////////////////////////////////
      default: begin
        fsm_state_d = S_IDLE;
      end
    endcase
  end

  /////////////////////////////////////////////////////////////////////////////
  // FSM output decoder
  /////////////////////////////////////////////////////////////////////////////

  always_comb begin : b_fsm_out

    // DATAPATH
    pcheck_ongoing   = 1'b1;

    dmem_read        = 1'b0;
    dmem_addr_clear  = 1'b0;
    dmem_addr_incr   = 1'b0;

    shift_cnt_load   = 1'b0;
    shift_cnt_decr   = 1'b0;

    cmd_val_load     = 1'b0;
    cmd_val_shift    = 1'b0;

    // REGISTER MAP
    status_pcd_set   = 1'b0;  // set STATUS[PCD] when Privilege check is done
    status_cna_eval  = 1'b0;

    status_pcr_clear = 1'b0;
    status_pcr_eval  = 1'b0;  // evaluate new STATUS[PCR] value

    status_rua_eval  = 1'b0;  // evaluate new STATUS[RUA] value

    status_sec_clear = 1'b0;
    status_sec_eval  = 1'b0;  // evaluate new STATUS[SEC] value

    bit_flip_err     = 1'b0;

    unique case (fsm_state_q)
      S_IDLE: begin
        pcheck_ongoing = 1'b0;
      end
      ////////////////////////////////////////////////////////////////////
      S_INIT: begin
        dmem_addr_clear  = 1'b1;
        status_pcr_clear = 1'b1;
        status_sec_clear = 1'b1;
      end
      ////////////////////////////////////////////////////////////////////
      S_READ_DESC: begin
        dmem_read = 1'b1;
      end
      ////////////////////////////////////////////////////////////////////
      S_PRELOAD_SHIFT: begin
        shift_cnt_load = 1'b1;
        cmd_val_load   = 1'b1;
      end
      ////////////////////////////////////////////////////////////////////
      S_SHIFT: begin
        shift_cnt_decr = 1'b1;
        cmd_val_shift  = ~shift_cnt_zero;
      end
      ////////////////////////////////////////////////////////////////////
      S_ACCESS_CHECK: begin
        dmem_addr_incr  = 1'b1;
        status_pcr_eval = 1'b1;
        status_sec_eval = 1'b1;
      end
      ////////////////////////////////////////////////////////////////////
      S_FINISH: begin
        status_pcd_set  = 1'b1;
        status_cna_eval = 1'b1;
        status_rua_eval = 1'b1;
      end
      default: begin
        bit_flip_err    = 1'b1;
      end
    endcase
  end

endmodule
