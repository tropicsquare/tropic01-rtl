/***************************************************************************************************
* Command Processing Block - Descriptor Memory
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/


module cpb_priv_check_dmem
  import cpb_pkg::*;
#(
    parameter int G_NUM_DESCRIPTORS = 32,
    parameter int G_BAHB_ADDR_WIDTH = ($clog2(G_NUM_DESCRIPTORS) + 2), //byte addressable

    // data width of DMEM (DMEM width is 32-bit rest of the width is used for ECC)
    localparam int C_DMEM_ADDR_WIDTH = $clog2(G_NUM_DESCRIPTORS)

) (
  // Manufacturing testability
  input  logic                                           scan_mode,
  ////////////////////////////////////////////////////////////////////
  // Clock and Reset
  ////////////////////////////////////////////////////////////////////
  input  logic                                           clk_sys_stealed,
  input  logic                                           rst,
  //
`ifdef TS_MBIST
  ////////////////////////////////////////////////////////////////////
  // MBIST
  ////////////////////////////////////////////////////////////////////
  input  logic                                           mbist_en,
  input  logic                                           mbist_clk,
  input  logic                                           mbist_cs,
  input  logic                                           mbist_write,
  input  logic               [  C_DMEM_ADDR_WIDTH-1 : 0] mbist_addr,
  input  logic               [                   31 : 0] mbist_wdata,
  output logic               [                   31 : 0] mbist_rdata,
`endif
  ////////////////////////////////////////////////////////////////////
  // Briged interface from AHB (R/W operation with DMEM)
  ////////////////////////////////////////////////////////////////////
  input  logic                                           bahb_read,
  input  logic                                           bahb_write,
  output logic                                           bahb_ready,
  input  logic               [G_BAHB_ADDR_WIDTH - 1 : 0] bahb_address,
  input  logic               [                   31 : 0] bahb_wdata,
  output logic               [                   31 : 0] bahb_rdata,
  ////////////////////////////////////////////////////////////////////
  // Priviledge Checker FMC (only R operation)
  ////////////////////////////////////////////////////////////////////
  input  logic                                           pcheck_ongoing,
  input  logic                                           pcheck_read,
  output logic                                           pcheck_ready,
  input  logic               [  C_DMEM_ADDR_WIDTH-1 : 0] pcheck_address,
  output T_PCHECK_DESCRIPTOR                             pcheck_descriptor,
  output                                                 dmem_sec,
  output                                                 dmem_ded
);

  localparam int C_DESCRIPTOR_WIDTH = $bits(pcheck_descriptor);

  // Maximum numbers of bits of user data in Descriptor Memory
  // memory data width is 32 bits and 6 bits are used for ECC
  localparam int C_DMEM_USER_DATA_WIDTH = 26;

  // Arbitrate interface which has access to the DMEM
  typedef enum logic {
    S_BAHB   = 1'b0,
    S_PCHECK = 1'b1
  } IF_ARBIT_T;

  IF_ARBIT_T                                sel_if_q;
  IF_ARBIT_T                                sel_if_d;

  // ECC interface
  logic      [C_DMEM_USER_DATA_WIDTH-1 : 0] decoder_data_o;
  logic      [C_DMEM_USER_DATA_WIDTH-1 : 0] decoder_bypass_data_o;

  // RAM interface
  logic                                     ram_write;
  logic      [   C_DMEM_ADDR_WIDTH - 1 : 0] ram_addr;
  logic      [                      31 : 0] ram_wdata;
  logic      [                      31 : 0] ram_rdata;
  logic                                     ram_rdata_reg_ce;
  logic      [                      31 : 0] ram_rdata_reg;  // register RAM read

  /////////////////////////////////////////////////////////////////////////////
  // Arbiter input interface
  /////////////////////////////////////////////////////////////////////////////
  //  - Privilege checker will be in the control of the memory during the whole duration of the check)

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_sel_if_seq
    if (rst) begin
      sel_if_q <= S_PCHECK;
    end else if (pcheck_ongoing) begin
      sel_if_q <= S_PCHECK;
    end else if (bahb_read | bahb_write) begin
      sel_if_q <= S_BAHB;
    end
  end

  assign pcheck_ready     = (sel_if_q == S_PCHECK);
  assign bahb_ready       = (sel_if_q == S_BAHB);

  // MUX RAM controll signals
  assign ram_addr         = (sel_if_q == S_PCHECK) ? pcheck_address : bahb_address[G_BAHB_ADDR_WIDTH-1:2];
  assign ram_rdata_reg_ce = (sel_if_q == S_PCHECK) ? pcheck_read : bahb_read;
  assign ram_write        = (sel_if_q == S_BAHB) ? bahb_write : 1'b0;

  /////////////////////////////////////////////////////////////////////////////
  // ECC Encoder/Decoder
  /////////////////////////////////////////////////////////////////////////////

  prim_secded_32_26_enc i_prim_secded_32_26_enc_dmem(
        .data_i                 (bahb_wdata[C_DMEM_USER_DATA_WIDTH-1:0]   ),
        .data_o                 (ram_wdata                                )
    );

  prim_secded_32_26_dec i_prim_secded_32_26_dec_dmem(
        .data_i                 (ram_rdata_reg          ),
        .data_o                 (decoder_data_o         ),
        .syndrome_o             (                       ),
        .err_o                  ({dmem_ded,
                                  dmem_sec}             )
    );

    assign decoder_bypass_data_o = ram_rdata_reg[31:0];

  assign pcheck_descriptor = decoder_data_o[C_DESCRIPTOR_WIDTH-1:0];
  assign bahb_rdata        = {8'h0, decoder_data_o[23:0]};

  /////////////////////////////////////////////////////////////////////////////
  // Single port RAM
  /////////////////////////////////////////////////////////////////////////////

  cpb_ram_sp_dft #(
      .G_DEPTH     (G_NUM_DESCRIPTORS),
      .G_ADDR_WIDTH(C_DMEM_ADDR_WIDTH),
      .G_DATA_WIDTH(32)
  ) i_cpb_ram_sp_dft (
      // Manufacturing testability
      .scan_mode  (scan_mode),
      // Clock and Reset
      .clk        (clk_sys_stealed),
      //
`ifdef TS_MBIST
      // MBIST port
      .mbist_en   (mbist_en),
      .mbist_clk  (mbist_clk),
      .mbist_cs   (mbist_cs),
      .mbist_write(mbist_write),
      .mbist_addr (mbist_addr),
      .mbist_wdata(mbist_wdata),
      .mbist_rdata(mbist_rdata),
`endif
      //
      // RAM interface
      .ram_write  (ram_write),
      .ram_addr   (ram_addr),
      .ram_wdata  (ram_wdata),
      .ram_rdata  (ram_rdata)
  );

  // RAM output register
  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_ram_reg
    if (rst) begin
      ram_rdata_reg <= '0;
    end else if (ram_rdata_reg_ce) begin
      ram_rdata_reg <= ram_rdata;
    end
  end

  /////////////////////////////////////////////////////////////////////////////
  // ASSERTIONS
  /////////////////////////////////////////////////////////////////////////////

  // synthesis translate_off
  // synthesis translate_on

endmodule
