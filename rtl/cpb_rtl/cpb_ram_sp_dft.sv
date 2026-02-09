/***************************************************************************************************
* Command Processing Block - Single port RAM with DFT wrapper
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_ram_sp_dft #(
    parameter int G_DEPTH      = 32,
    parameter int G_ADDR_WIDTH = 5,
    parameter int G_DATA_WIDTH = 32
) (
  // Manufacturing testability
  input  logic                        scan_mode,
  // Clock and Reset
  input  logic                        clk,
  //
`ifdef TS_MBIST
  // MBIST port
  input  logic                        mbist_en,
  input  logic                        mbist_clk,
  input  logic                        mbist_cs,
  input  logic                        mbist_write,
  input  logic [G_ADDR_WIDTH - 1 : 0] mbist_addr,
  input  logic [G_DATA_WIDTH - 1 : 0] mbist_wdata,
  output logic [G_DATA_WIDTH - 1 : 0] mbist_rdata,
`endif
  //
  // RAM interface
  input  logic                        ram_write,
  input  logic [G_ADDR_WIDTH - 1 : 0] ram_addr,
  input  logic [              31 : 0] ram_wdata,
  output logic [              31 : 0] ram_rdata
);

  logic                        clk_gated;

  // Test MUX to RAM
  logic                        tst_clk;
  logic                        tst_cs;
  logic                        tst_write;
  logic [G_ADDR_WIDTH - 1 : 0] tst_addr;
  logic [G_DATA_WIDTH - 1 : 0] tst_wdata;
  logic [G_DATA_WIDTH - 1 : 0] tst_rdata;

  logic                        ram_write_cs;

  ////////////////////////////////////////////////////////////////////////
  // Clock gating
  ////////////////////////////////////////////////////////////////////////

  clk_gate_latch_and #(
      .G_FPGA_TYPE("BYPASS")
  ) i_clk_gate_latch_and (
      .clk_in (clk),
      .clk_en (ram_write),
      .clk_out(clk_gated)
  );

  ////////////////////////////////////////////////////////////////////////
  // RAM MBIST wrapper
  ////////////////////////////////////////////////////////////////////////

  ram_sp_dft_wrapper #(
      .G_DATA_WIDTH   (G_DATA_WIDTH),
      .G_ADDR_WIDTH   (G_ADDR_WIDTH),
      .G_BYTE_EN_WIDTH(1)
  ) i_ram_sp_dft_wrapper (
      // Control signals
      .scan_mode  (scan_mode),
      // Application port
      .ram_clk    (clk_gated),
      .ram_cs     (1'b1),
      .ram_write  (ram_write),
      .ram_addr   (ram_addr),
      .ram_wdata  (ram_wdata),
      .ram_rdata  (ram_rdata),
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
      // Final port to the memory
      .tst_clk    (tst_clk),
      .tst_cs     (tst_cs),
      .tst_write  (tst_write),
      .tst_addr   (tst_addr),
      .tst_wdata  (tst_wdata),
      .tst_rdata  (tst_rdata)
  );

  ////////////////////////////////////////////////////////////////////////
  // RAM SP
  ////////////////////////////////////////////////////////////////////////

  assign ram_write_cs = tst_cs & tst_write;

  ram_sp #(
      .G_DATA_WIDTH(G_DATA_WIDTH),
      .G_DEPTH     (G_DEPTH),
      .G_ADDR_WIDTH(G_ADDR_WIDTH)
  ) i_ram_sp_no_scan (
      .clk     (tst_clk),
      .data_in (tst_wdata),
      .address (tst_addr),
      .write   (ram_write_cs),
      .data_out(tst_rdata)
  );

  ////////////////////////////////////////////////////////////////////////
  // ASSERTIONS
  ////////////////////////////////////////////////////////////////////////

  // synthesis translate_off
  // synthesis translate_on

endmodule
