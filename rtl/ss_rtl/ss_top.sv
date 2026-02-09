/**************************************************************************************************
* Serial subsystem - Top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ss_top #(
        parameter G_REQ_QUEUE_DEPTH = 64,
        parameter G_RSP_QUEUE_DEPTH = 64
`ifdef TS_MBIST
        ,
        localparam P_MBIST_ADDR_WIDTH = G_REQ_QUEUE_DEPTH > G_RSP_QUEUE_DEPTH ? G_REQ_QUEUE_DEPTH : G_RSP_QUEUE_DEPTH
`endif
    )(
        // SPI Interface
        input  logic        csn,
        input  logic        csn_delayed,
        input  logic        sck,
        input  logic        sdi,
        output logic        sdo,
        output logic        sdo_oe,

        // Reset and clocking
        input  logic        clk_sys,
        input  logic        rst,

        // AHB interface
        input  logic        ahb_hsel,
        input  logic        ahb_hwrite,
        input  logic [15:0] ahb_haddr,
        input  logic [2:0]  ahb_hsize,
        input  logic [31:0] ahb_hwdata,
        input  logic [1:0]  ahb_htrans,
        input  logic        ahb_hready,

        output logic        ahb_hready_out,
        output logic [31:0] ahb_hrdata,

        // Interrupt outputs
        output logic        int_reqq_nety,
        output logic        int_reqq_wmlvl,
        output logic        int_rspq_full,
        output logic        int_rspq_wmlvl,

        // Parallel status output
        output logic        sck_reqq_nreq,

        // Revision input
        input  logic [3:0]  rev_code,

        // Manufacturing testability
        input  logic        scan_mode
`ifdef TS_MBIST
        ,
        // MBIST interface
        input  logic [1:0]                              ss_mbist_en,
        input  logic [1:0]                              ss_mbist_clk,
        input  logic [1:0]                              ss_mbist_cs,
        input  logic                                    ss_mbist_write,
        input  logic [$clog2(P_MBIST_ADDR_WIDTH)-1 : 0] ss_mbist_addr,
        input  logic [31:0]                             ss_mbist_wdata,
        output logic [63:0]                             ss_mbist_rdata
`endif
    );

    // Calculation of address width for flat access
    localparam G_FLAT_REQQ_ADDR_SIZE = $clog2(G_REQ_QUEUE_DEPTH);
    localparam G_FLAT_RSPQ_ADDR_SIZE = $clog2(G_RSP_QUEUE_DEPTH);

    // Clocks and resets
    logic       clk_spi;
    logic       clk_sdo_oe;
    logic       rst_spi;
    logic       rst_spi_delayed;

    logic       clk_reqq_write_en;
    logic       clk_reqq_write_csn_en;

    logic       clk_rspq_rptr_en;
    logic       clk_rspq_rptr_csn_en_set;
    logic       clk_rspq_rptr_csn_en_clr;

    logic       clk_reqq_write;
    logic       clk_rspq_rptr;

    logic       clk_nreq_flg;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map AHB signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic        ahb_hsel_reg_map;
    logic        ahb_hready_reg_map;
    logic [31:0] ahb_hrdata_reg_map;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPI Slave <-> Queue handler signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [7:0]  spi_rx_data;
    logic        spi_rx_write;

    logic [7:0]  spi_tx_data;
    logic        spi_tx_read;

    logic        first_byte;
    logic        first_bit;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Queue handler <-> Request queue
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [31:0] reqq_write_data;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Qeue handler <-> Response queue
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [31:0] rspq_read_data;
    logic        rspq_ety;
    logic        rspq_read;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Configuration from register map
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic        spi_ena;
    logic        spi_fdpxen;
    logic        spi_bigend;
    logic [7:0]  spi_get_resp;
    logic [7:0]  spi_no_resp;
    logic        spi_fbstat;
    logic [3:0]  spi_fbval;

    logic [15:0] rspq_wmlvl;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Request queue signals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic        reqq_read;
    logic        reqq_rptr_move;
    logic [31:0] reqq_read_data;

    // Configuration from register map
    logic [15:0] reqq_wmlvl;

    // Status (to interrupt)
    logic        stat_reqq_nety;
    logic        stat_reqq_wmlvl;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Response queue signals
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // FIFO Write port
    logic        rspq_write;
    logic [31:0] rspq_write_data;
    logic        rspq_wptr_move;

    // Status indication
    logic        rspq_full;

    logic        rst_rspq_sys;

    logic        reqq_ovrfl_set;
    logic        rspq_undfl_set;
    logic        reqq_nreq_clr;

    logic        status_nreqn;

    logic        rspq_rptr_move;

    logic        stat_rspq_full;
    logic        stat_rspq_wmlvl;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Flat memory access bus
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [G_FLAT_REQQ_ADDR_SIZE-1:0] reqq_flat_addr;
    logic                             reqq_flat_read;

    logic [G_FLAT_RSPQ_ADDR_SIZE-1:0] rspq_flat_addr;
    logic                             rspq_flat_write;
    logic [31:0]                      rspq_flat_write_data;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Pointers
    ///////////////////////////////////////////////////////////////////////////////////////////////
    logic [15:0] reqq_wptr_bin;
    logic [15:0] reqq_rptr_bin;
    logic [15:0] rspq_wptr_bin;
    logic [15:0] rspq_rptr_bin;

    logic        sys_csn;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Serial clock domain
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPI Slave
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_spi_slave ss_spi_slave_inst(

        // Clock and reset inputs
        .clk_spi        (clk_spi),
        .clk_sdo_oe     (clk_sdo_oe),
        .rst_spi        (rst_spi),

        // SPI Interface
        .csn            (csn),
        .sdi            (sdi),
        .sdo            (sdo),
        .sdo_oe         (sdo_oe),

        // RX Data from sdi
        .spi_rx_data    (spi_rx_data),
        .spi_rx_write   (spi_rx_write),

        // TX Data to sdo
        .spi_tx_data    (spi_tx_data),
        .spi_tx_read    (spi_tx_read),

        .first_byte     (first_byte),
        .first_bit      (first_bit),

        // Control/Status signal (from/to register map)
        .spi_ena        (spi_ena),
        .spi_fdpxen     (spi_fdpxen),
        .spi_fbstat     (spi_fbstat),
        .spi_get_resp   (spi_get_resp)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Clock and reset controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_clk_res_controller ss_clk_res_controller_inst(
        // System level reset
        .rst                        (rst),
        .clk_sys                    (clk_sys),
        .scan_mode                  (scan_mode),

        // SPI Interface
        .csn                        (csn),
        .csn_delayed                (csn_delayed),
        .sck                        (sck),

        // Clock for SPI slave
        .clk_spi                    (clk_spi),
        .clk_sdo_oe                 (clk_sdo_oe),

        // Clock for New request flag
        .clk_nreq_flg               (clk_nreq_flg),

        // Clock for writing into Request queue
        .clk_reqq_write_en          (clk_reqq_write_en),
        .clk_reqq_write             (clk_reqq_write),
        .clk_reqq_write_csn_en      (clk_reqq_write_csn_en),

        // Clock for reading from Response queue
        .clk_rspq_rptr_en           (clk_rspq_rptr_en),
        .clk_rspq_rptr_csn_en_set   (clk_rspq_rptr_csn_en_set),
        .clk_rspq_rptr_csn_en_clr   (clk_rspq_rptr_csn_en_clr),
        .clk_rspq_rptr              (clk_rspq_rptr),

        // Serial sub-system reset
        .rst_spi                    (rst_spi),
        .rst_spi_delayed            (rst_spi_delayed),

        // Control/Status signal (from/to register map)
        .spi_ena                    (spi_ena)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Queue handler
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_queue_handler ss_queue_handler_inst (
        // Clock and reset
        .clk_spi                    (clk_spi),
        .rst_spi                    (rst_spi),
        .rst                        (rst),
        .clk_reqq_write_en          (clk_reqq_write_en),
        .clk_reqq_write_csn_en      (clk_reqq_write_csn_en),

        .clk_rspq_rptr_en           (clk_rspq_rptr_en),
        .clk_rspq_rptr_csn_en_set   (clk_rspq_rptr_csn_en_set),
        .clk_rspq_rptr_csn_en_clr   (clk_rspq_rptr_csn_en_clr),

        // Signals from/to SPI slave
        .spi_rx_data                (spi_rx_data),
        .spi_rx_write               (spi_rx_write),
        .spi_tx_data                (spi_tx_data),
        .spi_tx_read                (spi_tx_read),

        .first_byte                 (first_byte),
        .first_bit                  (first_bit),

        // Configuration signals from register map
        .spi_no_resp                (spi_no_resp),
        .spi_bigend                 (spi_bigend),
        .spi_fbstat                 (spi_fbstat),
        .spi_fbval                  (spi_fbval),

        .status_nreqn               (status_nreqn),

        // Access to Request queue
        .reqq_write_data            (reqq_write_data),

        // Access to Response queue
        .rspq_read                  (rspq_read),
        .rspq_read_data             (rspq_read_data),
        .rspq_ety                   (rspq_ety),
        .rspq_rptr_move             (rspq_rptr_move)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Request Queue
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_req_queue #(
        .G_REQ_QUEUE_DEPTH      (G_REQ_QUEUE_DEPTH),
        .G_FLAT_REQQ_ADDR_SIZE  (G_FLAT_REQQ_ADDR_SIZE)
    ) ss_req_queue_inst (
        // Clocks and resets
        .clk_sys                (clk_sys),
        .clk_spi                (clk_spi),
        .clk_reqq_write         (clk_reqq_write),
        .clk_nreq_flg           (clk_nreq_flg),
        .rst                    (rst),
        .rst_spi_delayed        (rst_spi_delayed),

        // FIFO Write port
        // Write is enabled always, clock are ungated only when write should be really done!
        .reqq_write             (1'b1),
        .reqq_write_data        (reqq_write_data),

        // FIFO Read port
        .reqq_read              (reqq_read),
        .reqq_rptr_move         (reqq_rptr_move),
        .reqq_read_data         (reqq_read_data),

        // Flat access port
        .reqq_flat_addr         (reqq_flat_addr),
        .reqq_flat_read         (reqq_flat_read),

        // Pointers
        .reqq_wptr_bin          (reqq_wptr_bin),
        .reqq_rptr_bin          (reqq_rptr_bin),

        // Configuration from/to register map
        .reqq_wmlvl             (reqq_wmlvl),
        .reqq_ovrfl_set         (reqq_ovrfl_set),
        .reqq_nreq_clr          (reqq_nreq_clr),
        .status_nreqn           (status_nreqn),
        .sys_csn                (sys_csn),

        // Status indication
        .stat_reqq_wmlvl        (stat_reqq_wmlvl),
        .stat_reqq_nety         (stat_reqq_nety),
        .sck_reqq_nreq          (sck_reqq_nreq),

        // Manufacturing testability
        .scan_mode              (scan_mode)
`ifdef TS_MBIST
        ,
        // MBIST interface
        .mbist_en               (ss_mbist_en[0]),
        .mbist_clk              (ss_mbist_clk[0]),
        .mbist_cs               (ss_mbist_cs[0]),
        .mbist_write            (ss_mbist_write),
        .mbist_addr             (ss_mbist_addr),
        .mbist_wdata            (ss_mbist_wdata),
        .mbist_rdata            (ss_mbist_rdata[31:0])
`endif
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Response Queue
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_rsp_queue #(
        .G_RSP_QUEUE_DEPTH      (G_RSP_QUEUE_DEPTH),
        .G_FLAT_RSPQ_ADDR_SIZE  (G_FLAT_RSPQ_ADDR_SIZE)
    ) ss_rsp_queue_inst (
        // Clocks and resets
        .clk_sys                (clk_sys),
        .clk_spi                (clk_spi),
        .clk_rspq_rptr          (clk_rspq_rptr),
        .rst                    (rst),
        .rst_spi_delayed        (rst_spi_delayed),

        // FIFO Write port
        .rspq_write             (rspq_write),
        .rspq_wptr_move         (rspq_wptr_move),

        .rspq_rptr_move         (rspq_rptr_move),
        .rspq_write_data        (rspq_write_data),

        // FIFO Read port
        .rspq_read              (rspq_read),
        .rspq_read_data         (rspq_read_data),

        // Pointers
        .rspq_wptr_bin          (rspq_wptr_bin),
        .rspq_rptr_bin          (rspq_rptr_bin),

        // Flat access port
        .rspq_flat_addr         (rspq_flat_addr),
        .rspq_flat_write        (rspq_flat_write),
        .rspq_flat_write_data   (rspq_flat_write_data),

        // Configuration from/to register map
        .rspq_wmlvl             (rspq_wmlvl),
        .rspq_undfl_set         (rspq_undfl_set),
        .rst_rspq_sys           (rst_rspq_sys),

        // Status indication
        .stat_rspq_wmlvl        (stat_rspq_wmlvl),
        .stat_rspq_full         (stat_rspq_full),
        .rspq_ety               (rspq_ety),

        // Manufacturing testability
        .scan_mode              (scan_mode)
`ifdef TS_MBIST
        ,
        // MBIST interface
        .mbist_en               (ss_mbist_en[1]),
        .mbist_clk              (ss_mbist_clk[1]),
        .mbist_cs               (ss_mbist_cs[1]),
        .mbist_write            (ss_mbist_write),
        .mbist_addr             (ss_mbist_addr),
        .mbist_wdata            (ss_mbist_wdata),
        .mbist_rdata            (ss_mbist_rdata[63:32])
`endif
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // System clock domain
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map instance
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_reg_map ss_reg_map_inst (
        // Clocking and reset
        .clk_sys            (clk_sys),
        .rst                (rst),

        // Scan mode enable
        .scan_mode          (scan_mode),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB to registers
        ///////////////////////////////////////////////////////////////////////////////////////////
        .ahb_hwdata         (ahb_hwdata),
        .ahb_hsel_reg_map   (ahb_hsel_reg_map),
        .ahb_hwrite         (ahb_hwrite),
        .ahb_haddr          (ahb_haddr[5:2]),
        .ahb_hsize          (ahb_hsize),
        .ahb_htrans         (ahb_htrans),
        .ahb_hready         (ahb_hready),

        .ahb_hready_reg_map (ahb_hready_reg_map),
        .ahb_hrdata_reg_map (ahb_hrdata_reg_map),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Access to queues
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Read port to Request queue
        .reqq_read          (reqq_read),
        .reqq_rptr_move     (reqq_rptr_move),
        .reqq_read_data     (reqq_read_data),

        // Write port to Response queue
        .rspq_write         (rspq_write),
        .rspq_wptr_move     (rspq_wptr_move),
        .rspq_write_data    (rspq_write_data),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Connections to/from registers
        ///////////////////////////////////////////////////////////////////////////////////////////
        .spi_csn            (csn),
        .sys_csn            (sys_csn),

        // Queue overflow set signals
        .reqq_ovrfl_set     (reqq_ovrfl_set),
        .rspq_undfl_set     (rspq_undfl_set),

        // New request indication
        .reqq_nreq_clr      (reqq_nreq_clr),
        .status_nreqn       (status_nreqn),

        // Response queue reset
        .rst_rspq_sys       (rst_rspq_sys),

        // Queue pointers
        .reqq_wptr_bin      (reqq_wptr_bin),
        .reqq_rptr_bin      (reqq_rptr_bin),
        .rspq_wptr_bin      (rspq_wptr_bin),
        .rspq_rptr_bin      (rspq_rptr_bin),

        // Queue statuses
        .stat_reqq_nety     (stat_reqq_nety),
        .stat_reqq_wmlvl    (stat_reqq_wmlvl),
        .stat_rspq_full     (stat_rspq_full),
        .stat_rspq_wmlvl    (stat_rspq_wmlvl),

        // Interrupt outputs
        .int_reqq_nety      (int_reqq_nety),
        .int_reqq_wmlvl     (int_reqq_wmlvl),
        .int_rspq_full      (int_rspq_full),
        .int_rspq_wmlvl     (int_rspq_wmlvl),

        // Revision code
        .rev_code           (rev_code),

        // Configuration of the SPI slave
        // ("spi_" prefix indicates synchronous to SPI domain)
        .spi_fdpxen         (spi_fdpxen),
        .spi_ena            (spi_ena),
        .spi_get_resp       (spi_get_resp),
        .spi_no_resp        (spi_no_resp),
        .spi_bigend         (spi_bigend),
        .spi_fbstat         (spi_fbstat),
        .spi_fbval          (spi_fbval),

        // Watermark levels
        .rspq_wmlvl         (rspq_wmlvl),
        .reqq_wmlvl         (reqq_wmlvl)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB Slave
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ss_ahb_slave #(
        .G_FLAT_REQQ_ADDR_SIZE  (G_FLAT_REQQ_ADDR_SIZE),
        .G_FLAT_RSPQ_ADDR_SIZE  (G_FLAT_RSPQ_ADDR_SIZE)
    ) ss_ahb_slave_inst(
        // Clocks and resets
        .clk_sys                (clk_sys),
        .rst                    (rst),

        // AHB interface
        .ahb_hsel               (ahb_hsel),
        .ahb_hwrite             (ahb_hwrite),
        .ahb_haddr              (ahb_haddr),
        .ahb_hsize              (ahb_hsize),
        .ahb_hwdata             (ahb_hwdata),
        .ahb_htrans             (ahb_htrans),
        .ahb_hready             (ahb_hready),

        .ahb_hrdata             (ahb_hrdata),
        .ahb_hready_out         (ahb_hready_out),

        // AHB Interface for register map
        .ahb_hsel_reg_map       (ahb_hsel_reg_map),
        .ahb_hready_reg_map     (ahb_hready_reg_map),
        .ahb_hrdata_reg_map     (ahb_hrdata_reg_map),

        // Flat Request queue access interface
        .reqq_flat_addr         (reqq_flat_addr),
        .reqq_flat_read         (reqq_flat_read),
        .reqq_read_data         (reqq_read_data),

        // Flat Response queue access interface
        .rspq_flat_addr         (rspq_flat_addr),
        .rspq_flat_write        (rspq_flat_write),
        .rspq_flat_write_data   (rspq_flat_write_data)
    );

endmodule
