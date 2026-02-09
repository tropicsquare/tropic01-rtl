/***************************************************************************************************
* Command Processing Block - AHB Bridge to CPB memory (Descriptor Memory, Result and Command Buffers)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_ahb_bridge (
  // Clock and Reset
  input  logic          clk_sys,
  input  logic          clk_sys_stealed,
  input  logic          rst,
  /////////////////////////////////////////////////////////////////////////////
  // from REGISTER MAP
  /////////////////////////////////////////////////////////////////////////////
  input  logic          status_pcd,
  input  logic [ 3 : 0] pcr_res_coi_id,
  input  logic          debug_enable,
  /////////////////////////////////////////////////////////////////////////////
  // AHB Bus
  /////////////////////////////////////////////////////////////////////////////
  input  logic          hsel_bridge,
  input  logic          hwrite,
  input  logic [15 : 0] haddr,
  input  logic [ 2 : 0] hsize,
  input  logic          hready_in,
  output logic          hready,
  input  logic [31 : 0] hwdata,
  output logic [31 : 0] hrdata,
  /////////////////////////////////////////////////////////////////////////////
  // Bridge interface to CPB memories
  /////////////////////////////////////////////////////////////////////////////
  output logic          bahb_read_dmem,
  output logic          bahb_read_cmd_buffer,
  output logic          bahb_read_res_buffer,
  output logic          bahb_write_dmem,
  output logic          bahb_write_cmd_buffer,
  output logic          bahb_write_res_buffer,
  //
  input  logic          bahb_ready_dmem,
  input  logic          bahb_ready_cmd_buffer,
  input  logic          bahb_ready_res_buffer,
  //
  output logic [15 : 0] bahb_address,
  output logic [31 : 0] bahb_wdata,
  //
  input  logic [31 : 0] bahb_rdata_dmem,
  input  logic [31 : 0] bahb_rdata_cmd_buffer,
  input  logic [31 : 0] bahb_rdata_res_buffer,
  ////////////////////////////////////////////////////////////////////
  // Others
  ////////////////////////////////////////////////////////////////////
  output logic          bit_flip_err,
  input  logic [31 : 0] lock_bus
);

  localparam int C_AHB_ADDR_WIDTH = 16;

  /////////////////////////////////////////////////////////////////////////////
  // Master FSM
  /////////////////////////////////////////////////////////////////////////////

  // encoding generated with ot_sparse_encoding.py script with mimimum Hamming distance d_min = 4
  // command : python ot_sparse_encoding.py -d 4 -m 4 -n 5

  typedef enum logic [5 : 0] {
    S_MFSM_IDLE  = 6'b011110,
    S_MFSM_REQ   = 6'b101011,
    S_MFSM_GNT   = 6'b100100
  } MFSM_STATE_T;

  MFSM_STATE_T                          mfsm_state_q;
  MFSM_STATE_T                          mfsm_state_d;

  // Capture AHB control signals
  logic                                 capture_ahb_ctrl;
  logic                                 write_q;
  logic        [C_AHB_ADDR_WIDTH-1 : 0] addr_q;

  logic                                 mfsm_req;
  logic                                 mfsm_bit_flip_err;

  /////////////////////////////////////////////////////////////////////////////
  // Slave FSM
  /////////////////////////////////////////////////////////////////////////////

  // encoding generated with ot_sparse_encoding.py script with mimimum Hamming distance d_min = 4
  // command : python ot_sparse_encoding.py -d 4 -m 3 -n 6

  typedef enum logic [5 : 0] {
    S_SFSM_IDLE      = 6'b111010,
    S_SFSM_OP        = 6'b010100,
    S_SFSM_WAIT_REQ0 = 6'b001001
  } SFSM_STATE_T;

  SFSM_STATE_T          sfsm_state_q;
  SFSM_STATE_T          sfsm_state_d;

  logic                 sfsm_gnt;
  logic                 bahb_write;
  logic                 bahb_read;
  logic                 bahb_ready;

  logic                 bahb_mailbox_access_granted;  // AHB access to Mailbox buffers is granted

  // capture read data
  logic        [31 : 0] bahb_rdata_d;
  logic                 sfsm_bit_flip_err;

  /////////////////////////////////////////////////////////////////////////////
  // Master FSM
  /////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys or posedge rst) begin : b_mfsm_seq
    if (rst) begin
      mfsm_state_q <= S_MFSM_IDLE;
    end else begin
      mfsm_state_q <= mfsm_state_d;
    end
  end

  always_comb begin : b_mfsm_comb
    // default comb output
    hready            = 1'b0;
    mfsm_req          = 1'b0;
    capture_ahb_ctrl  = 1'b0;

    // default status reg
    mfsm_state_d      = mfsm_state_q;
    mfsm_bit_flip_err = 1'b0;

    unique case (mfsm_state_q)
      S_MFSM_IDLE: begin
        hready = 1'b1;
        if (hsel_bridge & hready_in) begin
          mfsm_state_d     = S_MFSM_REQ;
          capture_ahb_ctrl = 1'b1;
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_MFSM_REQ: begin
        hready   = 1'b0;
        mfsm_req = 1'b1;
        if (sfsm_gnt) begin
          mfsm_state_d = S_MFSM_GNT;
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_MFSM_GNT: begin
        if (~sfsm_gnt) begin
          mfsm_state_d = S_MFSM_IDLE;
        end
      end
      ////////////////////////////////////////////////////////////////////
      default: begin
        mfsm_bit_flip_err = 1'b1;
      end
    endcase
  end

  /////////////////////////////////////////////////////////////////////////////
  // Capture AHB control
  /////////////////////////////////////////////////////////////////////////////

  // Capture AHB control signals

  always_ff @(posedge clk_sys or posedge rst) begin : b_ahb_ctrl
    if (rst) begin
      write_q <= 1'b0;
      addr_q  <= '0;
    end else if (capture_ahb_ctrl) begin
      write_q <= hwrite;
      addr_q  <= haddr;
    end
  end

  /////////////////////////////////////////////////////////////////////////////
  // Slave FSM
  /////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_sfsm_seq
    if (rst) begin
      sfsm_state_q <= S_SFSM_IDLE;
    end else begin
      sfsm_state_q <= sfsm_state_d;
    end
  end

  always_comb begin : b_sfsm_comb
    sfsm_gnt          = 1'b0;
    bahb_write        = 1'b0;
    bahb_read         = 1'b0;

    // default status reg
    sfsm_state_d      = sfsm_state_q;

    sfsm_bit_flip_err = 1'b0;

    unique case (sfsm_state_q)
      S_SFSM_IDLE: begin
        if (mfsm_req) begin
          sfsm_state_d = S_SFSM_OP;
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_SFSM_OP: begin
        // WRITE/READ operation
        bahb_write = write_q;
        bahb_read  = ~write_q;

        if (bahb_ready) begin
          sfsm_state_d = S_SFSM_WAIT_REQ0;
        end
      end
      ////////////////////////////////////////////////////////////////////
      S_SFSM_WAIT_REQ0: begin
        sfsm_gnt = 1'b1;

        if (~mfsm_req) begin
          sfsm_state_d = S_SFSM_IDLE;
        end
      end
      ////////////////////////////////////////////////////////////////////
      default: begin
        sfsm_bit_flip_err = 1'b1;
      end
    endcase
  end

  /////////////////////////////////////////////////////////////////////////////
  // Selec output operation and MUX data from slaves
  /////////////////////////////////////////////////////////////////////////////

  // AHB is only enable to access Mailbox if any condition holds:
  // - lock_bus == G_LOCK_KEY
  // - STATUS[PCD] & (PCR_RES[COI_ID] == 0)
  assign bahb_mailbox_access_granted = debug_enable || (status_pcd && !pcr_res_coi_id);

  always_comb begin : b_slave_sel
    bahb_read_dmem        = 1'b0;
    bahb_read_cmd_buffer  = 1'b0;
    bahb_read_res_buffer  = 1'b0;
    bahb_write_dmem       = 1'b0;
    bahb_write_cmd_buffer = 1'b0;
    bahb_write_res_buffer = 1'b0;

    bahb_ready            = 1'b0;

    case (addr_q[12:11])
      /////////////////////////////////////////////////////////////////////////////
      // DESCRIPTOR MEMORY
      // AHB has no access limitation
      2'b00: begin
        bahb_read_dmem  = bahb_read;
        bahb_write_dmem = bahb_write;
        bahb_ready      = bahb_ready_dmem;
        bahb_rdata_d    = bahb_rdata_dmem;
      end
      /////////////////////////////////////////////////////////////////////////////
      // COMMAND BUFFER (
      2'b10: begin
        if (bahb_mailbox_access_granted) begin
          bahb_read_cmd_buffer  = bahb_read;
          bahb_write_cmd_buffer = bahb_write;
          bahb_ready            = bahb_ready_cmd_buffer;
          bahb_rdata_d          = bahb_rdata_cmd_buffer;
        end else begin
          bahb_ready   = 1'b1;
          bahb_rdata_d = '0;
        end
      end
      /////////////////////////////////////////////////////////////////////////////
      // RESULT BUFFER
      default: begin
        if (bahb_mailbox_access_granted) begin
          bahb_read_res_buffer  = bahb_read;
          bahb_write_res_buffer = bahb_write;
          bahb_ready            = bahb_ready_res_buffer;
          bahb_rdata_d          = bahb_rdata_res_buffer;
        end else begin
          bahb_ready   = 1'b1;
          bahb_rdata_d = '0;
        end
      end
    endcase
  end

  /////////////////////////////////////////////////////////////////////////////
  // Output assignment
  /////////////////////////////////////////////////////////////////////////////

  assign bahb_address = addr_q;
  assign bahb_wdata   = hwdata;
  assign hrdata       = bahb_rdata_d;
  assign bit_flip_err = mfsm_bit_flip_err | sfsm_bit_flip_err;

endmodule
