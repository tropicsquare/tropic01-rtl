/***************************************************************************************************
* Command Processing Block - Mailbox Result Buffer
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_res_buffer #(
    parameter int G_NUM_COIS,
    parameter int G_COI_ADDR_WIDTH,
    parameter int G_MBOX_RES_DEPTH,
    parameter int G_MBIST_ADDR_WIDTH = $clog2(G_MBOX_RES_DEPTH),       // MBIST is word addressable
    parameter int G_BAHB_ADDR_WIDTH  = ($clog2(G_MBOX_RES_DEPTH) + 2)  // BAHB is byte addressable
) (
  input  logic                            clk_sys_stealed,
  input  logic                            rst,
  input  logic                            scan_mode,
  ////////////////////////////////////////////////////////////////////
  // Controll and status registers
  ////////////////////////////////////////////////////////////////////
  input  logic [                   7 : 0] codes_unauthorized,
  input  logic [                  15 : 0] pointers_res_ptr,
  ////////////////////////////////////////////////////////////////////
  // CII&COI Handshake controller
  ////////////////////////////////////////////////////////////////////
  input  logic                            res_buffer_write      [G_NUM_COIS],
  input  logic                            res_buffer_read_data,
  input  logic                            res_buffer_read_rua,
  input  logic                            res_buffer_read_zero,
  input  logic                            res_buffer_read_rand,
  ////////////////////////////////////////////////////////////////////
  // Bridged interface from AHB
  ////////////////////////////////////////////////////////////////////
  input  logic                            bahb_read_res_buffer,
  input  logic                            bahb_write_res_buffer,
  output logic                            bahb_ready_res_buffer,
  input  logic [ G_BAHB_ADDR_WIDTH-1 : 0] bahb_address,
  input  logic [                  31 : 0] bahb_wdata,
  output logic [                  31 : 0] bahb_rdatra_res_buffer,
  ////////////////////////////////////////////////////////////////////
  // CII
  ////////////////////////////////////////////////////////////////////
  input  logic [                   3 : 0] cii_address,
  output logic [                  31 : 0] cii_rdata,
  ////////////////////////////////////////////////////////////////////
  // COI
  ////////////////////////////////////////////////////////////////////
  input  logic [  G_COI_ADDR_WIDTH-1 : 0] coi_address           [G_NUM_COIS],
  input  logic [                  31 : 0] coi_wdata             [G_NUM_COIS],
  //
`ifdef TS_MBIST
  ////////////////////////////////////////////////////////////////////
  // MBIST
  ////////////////////////////////////////////////////////////////////
  input  logic                            mbist_en,
  input  logic                            mbist_clk,
  input  logic                            mbist_cs,
  input  logic                            mbist_write,
  input  logic [G_MBIST_ADDR_WIDTH-1 : 0] mbist_addr,
  input  logic [                  31 : 0] mbist_wdata,
  output logic [                  31 : 0] mbist_rdata,
`endif
  //
  input  logic [                  31 : 0] random_seed
);

  localparam int C_ADDR_WIDTH = $clog2(G_MBOX_RES_DEPTH);

  // RAM interface
  logic                      ram_write;
  logic [C_ADDR_WIDTH-1 : 0] ram_addr;
  logic [            31 : 0] ram_rdata;
  logic [            31 : 0] ram_wdata;

  // RDATA register
  logic                      rdata_ce;
  logic [            31 : 0] rdata_d;
  logic [            31 : 0] rdata_q;

  ////////////////////////////////////////////////////////////////////
  // RAM address MUX (CII, COIs, AHB)
  ////////////////////////////////////////////////////////////////////

  // CII read takes precedence then write from COI with higher index
  // CPU guarentees CII / COI transactions are mutually exclusive

  always_comb begin : b_ram_addr_comb
    // Default the BAHB is assigned access (but is has the lowest prioriry after CII/COI)
    ram_write             = bahb_write_res_buffer;
    ram_addr              = bahb_address[$bits(ram_addr)+1:2];
    bahb_ready_res_buffer = 1'b1;

    if (res_buffer_read_data) begin
      // CII read transaction
      bahb_ready_res_buffer = 1'b0;
      ram_write             = 1'b0;
      ram_addr = {pointers_res_ptr[C_ADDR_WIDTH+1:$bits(cii_address)], cii_address[$bits(cii_address)-1:2]};
    end else begin
      // COI write transaction
      foreach (coi_address[i]) begin
        if (res_buffer_write[i]) begin
          bahb_ready_res_buffer = 1'b0;
          ram_write = 1'b1;
          ram_addr  = coi_address[i][$bits(ram_addr)+1:2];
        end
      end
    end
  end

  ////////////////////////////////////////////////////////////////////
  // RAM write DATA MUX (from COIs)
  ////////////////////////////////////////////////////////////////////

  always_comb begin : b_ram_wdata_comb

    // Default select AHB
    ram_wdata = bahb_wdata;

    foreach (coi_address[i]) begin
      if (res_buffer_write[i]) begin
        ram_wdata = coi_wdata[i];
      end
    end
  end

  ////////////////////////////////////////////////////////////////////
  // CII read data register
  ////////////////////////////////////////////////////////////////////

  always_comb begin : b_read_rdata_comb
    rdata_ce = 1'b0;
    rdata_d  = '0;

    if (res_buffer_read_data) begin
      rdata_ce = 1'b1;
      rdata_d  = ram_rdata;
    end else if (res_buffer_read_rua) begin
      rdata_ce      = 1'b1;
      rdata_d[7:0]  = codes_unauthorized;
      rdata_d[31:8] = '0;
    end else if (res_buffer_read_zero) begin
      rdata_ce = 1'b1;
      rdata_d  = '0;
    end else if (res_buffer_read_rand) begin
      rdata_ce = 1'b1;
      rdata_d  = random_seed;
    end
  end

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : b_read_rdata_req
    if (rst) begin
      rdata_q <= '0;
    end else if (rdata_ce) begin
      rdata_q <= rdata_d;
    end
  end

  ////////////////////////////////////////////////////////////////////
  // Mailbox Result Buffer RAM
  ////////////////////////////////////////////////////////////////////

  cpb_ram_sp_dft #(
      .G_DEPTH     (G_MBOX_RES_DEPTH),
      .G_ADDR_WIDTH(C_ADDR_WIDTH),
      .G_DATA_WIDTH(32)
  ) i_cpb_ram_sp_dft (
      // Manufacturing testability
      .scan_mode  (scan_mode),
      // Clock and Reset
      .clk        (clk_sys_stealed),
      // MBIST port
`ifdef TS_MBIST
      .mbist_en   (mbist_en),
      .mbist_clk  (mbist_clk),
      .mbist_cs   (mbist_cs),
      .mbist_write(mbist_write),
      .mbist_addr (mbist_addr[C_ADDR_WIDTH-1:0]),
      .mbist_wdata(mbist_wdata),
      .mbist_rdata(mbist_rdata),
`endif
      // RAM interface
      .ram_write  (ram_write),
      .ram_addr   (ram_addr),
      .ram_wdata  (ram_wdata),
      .ram_rdata  (ram_rdata)
  );

  ////////////////////////////////////////////////////////////////////
  // Output assignment
  ////////////////////////////////////////////////////////////////////

  assign cii_rdata              = rdata_q;
  assign bahb_rdatra_res_buffer = ram_rdata;

endmodule
