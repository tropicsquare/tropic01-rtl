/***************************************************************************************************
* Command Processing Block - Mailbox Command Buffer
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module cpb_cmd_buffer #(
    parameter  int G_NUM_COIS,
    parameter  int G_COI_ADDR_WIDTH,
    parameter  int G_MBOX_CMD_DEPTH,


    localparam int P_MBIST_ADDR_WIDTH = $clog2(G_MBOX_CMD_DEPTH),      // MBIST is word addressable
    localparam int P_BAHB_ADDR_WIDTH  = ($clog2(G_MBOX_CMD_DEPTH) + 2) // BAHB is byte addressable
) (
  input  logic                            clk_sys_stealed,
  input  logic                            rst,
  input  logic                            scan_mode,
  ////////////////////////////////////////////////////////////////////
  // Controll and status registers
  ////////////////////////////////////////////////////////////////////
  input  logic [                  15 : 0] pointers_cmd_ptr,
  ////////////////////////////////////////////////////////////////////
  // CII&COI Handshake controller
  ////////////////////////////////////////////////////////////////////
  input  logic                            cmd_buffer_write,
  input  logic                            cmd_buffer_read_data [G_NUM_COIS],
  input  logic                            cmd_buffer_read_zero [G_NUM_COIS],
  input  logic                            cmd_buffer_read_rand [G_NUM_COIS],
  ////////////////////////////////////////////////////////////////////
  // Bridged interface from AHB
  ////////////////////////////////////////////////////////////////////
  input  logic                            bahb_write_cmd_buffer,
  output logic                            bahb_ready_cmd_buffer,
  input  logic [ P_BAHB_ADDR_WIDTH-1 : 0] bahb_address,
  input  logic [                  31 : 0] bahb_wdata,
  output logic [                  31 : 0] bahb_rdata_cmd_buffer,
  ////////////////////////////////////////////////////////////////////
  // CII
  ////////////////////////////////////////////////////////////////////
  input  logic [                   3 : 0] cii_address,
  input  logic [                  31 : 0] cii_wdata,
  ////////////////////////////////////////////////////////////////////
  // COI
  ////////////////////////////////////////////////////////////////////
  input  logic [  G_COI_ADDR_WIDTH-1 : 0] coi_address          [G_NUM_COIS],
  output logic [                  31 : 0] coi_rdata            [G_NUM_COIS],
  //
`ifdef TS_MBIST
  ////////////////////////////////////////////////////////////////////
  // MBIST
  ////////////////////////////////////////////////////////////////////
  input  logic                            mbist_en,
  input  logic                            mbist_clk,
  input  logic                            mbist_cs,
  input  logic                            mbist_write,
  input  logic [P_MBIST_ADDR_WIDTH-1 : 0] mbist_addr,
  input  logic [                  31 : 0] mbist_wdata,
  output logic [                  31 : 0] mbist_rdata,
`endif
  //
  input  logic [                  31 : 0] random_seed

);

  localparam int C_ADDR_WIDTH = $clog2(G_MBOX_CMD_DEPTH);

  // Outpur register
  logic [            31:0] rdata_reg                [G_NUM_COIS];

  // RAM interface
  logic                    ram_write;
  logic [C_ADDR_WIDTH-1:0] ram_addr_read;
  logic [C_ADDR_WIDTH-1:0] ram_addr;
  logic [            31:0] ram_rdata;
  logic [            31:0] ram_wdata;

  ////////////////////////////////////////////////////////////////////
  // RAM address MUX (CII, COIs, AHB)
  ////////////////////////////////////////////////////////////////////

  // CII write always takes precedence
  // CPU guarentees CII / COI transactions are mutually exclusive

  always_comb begin : b_ram_addr_mux
    // Default the BAHB is assigned access (but is has the lowes prioriry after CII/COI)
    ram_write             = bahb_write_cmd_buffer;
    ram_addr              = bahb_address[C_ADDR_WIDTH+1 : 2];
    bahb_ready_cmd_buffer = 1'b1;


    // MUX selected COI interface address
    if (cmd_buffer_write) begin
      bahb_ready_cmd_buffer = 1'b0;
      ram_write = 1'b1;
      // cii_address is byte addressable
      ram_addr  = {pointers_cmd_ptr[C_ADDR_WIDTH+1:$bits(cii_address)],
                    cii_address[$bits(cii_address)-1:2]};

    end else begin
      foreach (coi_address[i]) begin
        if (cmd_buffer_read_data[i]) begin
          bahb_ready_cmd_buffer = 1'b0;
          ram_write = 1'b0;
          ram_addr = coi_address[i][C_ADDR_WIDTH+1 : 2];
        end
      end
    end
  end

  ////////////////////////////////////////////////////////////////////
  // RAM write data MUX (CII, AHB)
  ////////////////////////////////////////////////////////////////////

  always_comb begin : b_ram_wdata_mux
    if (cmd_buffer_write) begin
      ram_wdata = cii_wdata;
    end else begin
      ram_wdata = bahb_wdata;
    end
  end

  ////////////////////////////////////////////////////////////////////
  // Output buffer (separate buffer for every COI interface)
  ////////////////////////////////////////////////////////////////////

  // Capture RAM data to COI

  always_ff @(posedge clk_sys_stealed or posedge rst) begin : p_out_buffer
    if (rst) begin
      rdata_reg <= '{default: '0};
    end else begin
      foreach (rdata_reg[i]) begin
        if (cmd_buffer_read_data[i]) begin
          rdata_reg[i] <= ram_rdata;
        end else if (cmd_buffer_read_zero[i]) begin
          rdata_reg[i] <= '0;
        end else if (cmd_buffer_read_rand[i]) begin
          rdata_reg[i] <= random_seed;
        end
      end
    end
  end

  ////////////////////////////////////////////////////////////////////
  // Mailbox Command Buffer RAM
  ////////////////////////////////////////////////////////////////////

  cpb_ram_sp_dft #(
      .G_DEPTH     (G_MBOX_CMD_DEPTH),
      .G_ADDR_WIDTH(C_ADDR_WIDTH),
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
      .mbist_addr (mbist_addr[C_ADDR_WIDTH-1:0]),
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

  ////////////////////////////////////////////////////////////////////
  // Output assignment
  ////////////////////////////////////////////////////////////////////

  assign coi_rdata             = rdata_reg;
  // BAHB read data registered at ahb_bridge module
  assign bahb_rdata_cmd_buffer = ram_rdata;

endmodule
