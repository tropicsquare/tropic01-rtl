/***************************************************************************************************
* Command Processing Block - Privilege Checker
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_priv_check
  import cpb_pkg::*;
#(
    parameter  int unsigned G_NUM_DESCRIPTORS,
    parameter  int          G_BAHB_ADDR_WIDTH,
    //
    localparam int C_DMEM_ADDR_WIDTH = $clog2(G_NUM_DESCRIPTORS)
) (
  input  logic                                     clk_sys_stealed,
  input  logic                                     rst,
  input  logic                                     scan_mode,
  ////////////////////////////////////////////////////////////////////
  // CII
  ////////////////////////////////////////////////////////////////////
  input  logic         [                    7 : 0] cmd_id,
  input  logic         [                   15 : 0] cmd_val,
  ////////////////////////////////////////////////////////////////////
  // Control signals inputs (from controler)
  ////////////////////////////////////////////////////////////////////
  input  logic                                     pcheck_ongoing,
  input  logic                                     dmem_read,
  input  logic                                     dmem_addr_clear,
  input  logic                                     dmem_addr_incr,
  //
  input  logic                                     shift_cnt_load,
  input  logic                                     shift_cnt_decr,
  //
  input  logic                                     cmd_val_load,
  input  logic                                     cmd_val_shift,
  //
  input  logic                                     status_pcr_clear,
  input  logic                                     status_pcr_eval,   // evaluate new STATUS[PCR] value
  ////////////////////////////////////////////////////////////////////
  // Datapath current state to CONTROLLER
  ////////////////////////////////////////////////////////////////////
  output logic                                     dmem_addr_last,
  output logic                                     shift_cnt_zero,
  ////////////////////////////////////////////////////////////////////
  // Current state from REGISTER MAP
  ////////////////////////////////////////////////////////////////////
  input  T_STATUS_REG                              status_reg,
  ////////////////////////////////////////////////////////////////////
  // Next state to REGISTER MAP
  ////////////////////////////////////////////////////////////////////
  output logic                                     dmem_sec,
  output T_PCR_RES_REG                             pcr_res_d,
  output logic                                     status_pcr_ce,
  output T_STATUS_PCR                              status_pcr_d,
  ////////////////////////////////////////////////////////////////////
  // Bridged interface from AHB (R/W operation with DMEM)
  ////////////////////////////////////////////////////////////////////
  input  logic                                     bahb_read,
  input  logic                                     bahb_write,
  output logic                                     bahb_ready,
  input  logic         [G_BAHB_ADDR_WIDTH - 1 : 0] bahb_address,
  input  logic         [                   31 : 0] bahb_wdata,
  output logic         [                   31 : 0] bahb_rdata
  //
`ifdef TS_MBIST
  ,
  ////////////////////////////////////////////////////////////////////
  // MBIST
  ////////////////////////////////////////////////////////////////////
  input  logic                                     mbist_en,
  input  logic                                     mbist_clk,
  input  logic                                     mbist_cs,
  input  logic                                     mbist_write,
  input  logic         [C_DMEM_ADDR_WIDTH - 1 : 0] mbist_addr,
  input  logic         [                   31 : 0] mbist_wdata,
  output logic         [                   31 : 0] mbist_rdata
`endif
);

  // Privilege check descriptor (STRUCT)
  T_PCHECK_DESCRIPTOR                           pcheck_descriptor;

  // CMD_VAL register
  logic               [                 15 : 0] cmd_val_q;
  logic               [                 15 : 0] cmd_val_d;
  // SHIFT_CNT register
  logic               [                  3 : 0] shift_cnt_q;
  logic               [                    3:0] shift_cnt_d;

  // DMEM_ADDR (Descriptor memory address)
  logic               [C_DMEM_ADDR_WIDTH-1 : 0] dmem_addr_q;
  logic               [C_DMEM_ADDR_WIDTH-1 : 0] dmem_addr_d;
  logic                                         dmem_ded;

  // Request vector (one-hot mask of access slot)
  logic               [                  7 : 0] req_mask;
  logic                                         cmd_id_match;  // CMD_ID match (command_id == descriptor_id)
  logic                                         req_mask_autorized;  // REQ_MASK and DMASK result AUTHORIZED
  logic                                         status_pcr_update;  // new value is loaded to STATUS[PCR]
  T_STATUS_PCR                                  status_pcr_check;  // result of current Privilige Check

  /////////////////////////////////////////////////////////////////////////////
  // CMD_VAL register
  /////////////////////////////////////////////////////////////////////////////

  assign cmd_val_d = cmd_val_load ? cmd_val : (cmd_val_q >> 1);

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : p_cmd_val_reg
    if (rst) begin
      cmd_val_q <= '0;
    end else if (cmd_val_load | cmd_val_shift) begin
      cmd_val_q <= cmd_val_d;
    end
  end

  /////////////////////////////////////////////////////////////////////////////
  // SHIFT_CNT register
  /////////////////////////////////////////////////////////////////////////////

  assign shift_cnt_d = shift_cnt_load ? pcheck_descriptor.dlsb : (shift_cnt_q - 1);

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : p_shift_cnt_reg
    if (rst) begin
      shift_cnt_q <= '0;
    end else if (shift_cnt_load | shift_cnt_decr) begin
      shift_cnt_q <= shift_cnt_d;
    end
  end

  assign shift_cnt_zero = ~|shift_cnt_q;

  /////////////////////////////////////////////////////////////////////////////
  // Request vector (one-hot decoded from CMD_VAL register)
  /////////////////////////////////////////////////////////////////////////////

  always_comb begin : b_one_hot
      req_mask                 = '0;
      req_mask[cmd_val_q[2:0]] = 1'b1;
  end

  /////////////////////////////////////////////////////////////////////////////
  // Current Privilige Descriptor check result
  /////////////////////////////////////////////////////////////////////////////

  // - reques is autorized when the one-hot bit of the request MASK is set also in the DMASK

  always_comb begin : b_pcheck_res_comb

    cmd_id_match       = (pcheck_descriptor.did == cmd_id);
    req_mask_autorized = |(req_mask & pcheck_descriptor.dmask) && (~| cmd_val_q[15:3]);

    if (dmem_ded) begin
      status_pcr_check = e_DECS_ERR;
    end else if (cmd_id_match) begin
      status_pcr_check = req_mask_autorized ? e_COM_AUTORIZED : e_COM_UNAUTORIZED;
    end else begin
      status_pcr_check = e_COM_INVALID;
    end
  end

  /////////////////////////////////////////////////////////////////////////////
  //Next state of STATUS[PCR] register fieldd
  /////////////////////////////////////////////////////////////////////////////

  always_comb begin : b_status_pcr_next
    status_pcr_update = 1'b0;
    status_pcr_d      = status_reg.pcr;

    if (status_pcr_clear) begin
      status_pcr_update = 1'b1;
      status_pcr_d      = e_COM_INVALID;
    end else begin
      case (status_reg.pcr)
        e_COM_INVALID: begin
          status_pcr_update = 1'b1;
          status_pcr_d      = status_pcr_check;
        end
        e_COM_AUTORIZED, e_COM_UNAUTORIZED: begin
          if (status_pcr_check == e_DECS_ERR) begin
            status_pcr_update = 1'b1;
            status_pcr_d      = status_pcr_check;
          end
        end
      endcase
    end
  end

  assign status_pcr_ce = status_pcr_clear | (status_pcr_eval & status_pcr_update);

  /////////////////////////////////////////////////////////////////////////////
  // DMEM_ADDR register
  /////////////////////////////////////////////////////////////////////////////

  assign dmem_addr_d   = dmem_addr_clear ? '0 : (dmem_addr_q + 1);

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : p_dmem_addr_reg
    if (rst) begin
      dmem_addr_q <= '0;
    end else if (dmem_addr_clear | dmem_addr_incr) begin
      dmem_addr_q <= dmem_addr_d;
    end
  end

  assign dmem_addr_last = dmem_addr_q == (G_NUM_DESCRIPTORS - 1);

  /////////////////////////////////////////////////////////////////////////////
  // Privilege descriptor memory
  /////////////////////////////////////////////////////////////////////////////

  cpb_priv_check_dmem #(
      .G_NUM_DESCRIPTORS(G_NUM_DESCRIPTORS),
      .G_BAHB_ADDR_WIDTH(G_BAHB_ADDR_WIDTH)
  ) i_cpb_priv_check_dmem (
      // Manufacturing testability
      .scan_mode        (scan_mode),
      // Clock and Reset
      .clk_sys_stealed  (clk_sys_stealed),
      .rst              (rst),
      //
`ifdef TS_MBIST
      // MBIST
      .mbist_en         (mbist_en),
      .mbist_clk        (mbist_clk),
      .mbist_cs         (mbist_cs),
      .mbist_write      (mbist_write),
      .mbist_addr       (mbist_addr),
      .mbist_wdata      (mbist_wdata),
      .mbist_rdata      (mbist_rdata),
`endif
      //
      // Briged interface from AHB (R/W operation with DMEM)
      .bahb_read        (bahb_read),
      .bahb_write       (bahb_write),
      .bahb_ready       (bahb_ready),
      .bahb_address     (bahb_address),
      .bahb_wdata       (bahb_wdata),
      .bahb_rdata       (bahb_rdata),
      // Priviledge Checker FMC interface (only R operation)
      .pcheck_ongoing   (pcheck_ongoing),
      .pcheck_read      (dmem_read),
      .pcheck_ready     (),                   // to be removed????
      .pcheck_address   (dmem_addr_q),
      .pcheck_descriptor(pcheck_descriptor),
      .dmem_sec         (dmem_sec),
      .dmem_ded         (dmem_ded)
  );

  // Next state of PCR_REG (load controll by CE signal from controller)
  assign pcr_res_d.cmd_id = pcheck_descriptor.did;
  assign pcr_res_d.coi_id = pcheck_descriptor.dcoix;

endmodule
