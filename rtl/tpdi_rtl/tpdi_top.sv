/**************************************************************************************************
* TPDI - Top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module tpdi_top #(
        parameter G_TPDI_BUS_WIDTH    = 32,
        parameter G_TPDI_ADDR_WIDTH   = 32,
        parameter G_TPDI_WIDTH        = 4,
        parameter G_TPDI_BYTE_CNT     = 4
    )(

    // Clocks and resets
        input  logic                             clk_sys,
        input  logic                             rst,

    //TPDI IO
        input  logic                             tpdi_clk,
        input  logic                             tpdi_csn,
        input  logic [G_TPDI_WIDTH-1:0]          tpdi_din,

        output logic [G_TPDI_WIDTH-1:0]          tpdi_dout,
        output logic [G_TPDI_WIDTH-1:0]          tpdi_doen,

        output logic                             tpdi_rdy,

    //LSU IO
        output logic                             tpdi_lsu_req,
        output logic [G_TPDI_BUS_WIDTH-1:0]      tpdi_lsu_addr,
        output logic                             tpdi_lsu_we,
        output logic [G_TPDI_BUS_WIDTH-1:0]      tpdi_lsu_wdata,
        output logic [G_TPDI_BYTE_CNT-1:0]       tpdi_lsu_be,

        input  logic                             tpdi_lsu_gnt,
        input  logic                             tpdi_lsu_rvalid,
        input  logic [G_TPDI_BUS_WIDTH-1:0]      tpdi_lsu_rdata,

    // SCAN related signals
        input logic                              scan_mode
    );

    //Internal variables
    logic           tpdi_word_ready_cdc     ;
    logic [31:0]    tpdi_rx_word            ;
    logic [31:0]    lsu_rdata_odd_reg       ;
    logic [31:0]    lsu_rdata_even_reg      ;
    logic           tpdi_do_lsu_read        ;
    logic           tpdi_do_lsu_write       ;
    logic           tpdi_single_read        ;
    logic           tpdi_lsu_read_done      ;
    logic           tpdi_lsu_write_done     ;
    logic           tpdi_read_en_cdc        ;
    //used not as a reset but as a signal
    logic           tpdi_csn_clk_sys        ;

    //Muxed wires of tpdi_clk and tpdi_csn
    logic           tpdi_clk_muxed;
    logic           tpdi_csn_muxed;

    logic           tpdi_rdy_reg;

    logic           tpdi_lsu_req_reg;
    logic           tpdi_lsu_req_nxt;
    logic           tpdi_lsu_req_edge;

    tpdi_rxdata_cap i_tpdi_rxdata_cap(
        //TPDI IO
        .tpdi_clk                   (tpdi_clk_muxed),
        .tpdi_csn                   (tpdi_csn_muxed),
        .tpdi_din                   (tpdi_din),

        //Captured data
        .tpdi_word_ready_cdc        (tpdi_word_ready_cdc),
        .tpdi_rx_word               (tpdi_rx_word),
        .scan_mode                  (scan_mode)
    );

    tpdi_txdata i_tpdi_txdata(
        // Clocks and resets
        .tpdi_clk                   (tpdi_clk_muxed),
        .tpdi_csn                   (tpdi_csn_muxed),

        // tpdi data output and data output enable
        .tpdi_dout                  (tpdi_dout),
        .tpdi_doen                  (tpdi_doen),

        // signals from sys clk domain
        //Input data which are transmited to TPDI BUS
        .tpdi_txdata_odd_sys_clk    (lsu_rdata_odd_reg),
        .tpdi_txdata_even_sys_clk   (lsu_rdata_even_reg),
        .tpdi_read_en_cdc           (tpdi_read_en_cdc)
    );

    tpdi_rw_ctrl #(
        .G_TPDI_BUS_WIDTH           (G_TPDI_BUS_WIDTH),
        .G_TPDI_ADDR_WIDTH          (G_TPDI_BUS_WIDTH)
    ) i_tpdi_rw_ctrl(

        // Clocks and resets
        .clk_sys                    (clk_sys),
        .rst                        (rst),

        // Asynchronous inputs of RX data
        .tpdi_word_ready_cdc        (tpdi_word_ready_cdc),
        .tpdi_rx_word               (tpdi_rx_word),
        //Resynced
        .tpdi_csn_clk_sys           (tpdi_csn_clk_sys),

        //Output to TX part
        .tpdi_read_en_cdc           (tpdi_read_en_cdc),

        // output to LSU interface
        .tpdi_lsu_wdata             (tpdi_lsu_wdata),
        .tpdi_lsu_addr              (tpdi_lsu_addr),
        // LSU interface Command signals
        .tpdi_do_lsu_read           (tpdi_do_lsu_read   ),
        .tpdi_do_lsu_write          (tpdi_do_lsu_write  ),
        .tpdi_single_read           (tpdi_single_read   ),
        .tpdi_lsu_read_done         (tpdi_lsu_read_done ),
        .tpdi_lsu_write_done        (tpdi_lsu_write_done),
        .tpdi_lsu_gnt               (tpdi_lsu_gnt       ),
        .tpdi_lsu_rvalid            (tpdi_lsu_rvalid)
    );

    tpdi_lsu_master #(
        .G_TPDI_BUS_WIDTH           (G_TPDI_BUS_WIDTH),
        .G_TPDI_ADDR_WIDTH          (G_TPDI_ADDR_WIDTH),
        .G_TPDI_WIDTH               (G_TPDI_WIDTH),
        .G_TPDI_BYTE_CNT            (G_TPDI_BYTE_CNT)
    )i_tpdi_lsu_master(

        // Clocks and resets
        .clk_sys                    (clk_sys),
        .rst                        (rst),

        // LSU interface Command signals to ts_tpdi_rw_ctrl.sv
        .tpdi_do_lsu_read           (tpdi_do_lsu_read),
        .tpdi_do_lsu_write          (tpdi_do_lsu_write),
        .tpdi_single_read           (tpdi_single_read),
        .tpdi_csn_clk_sys           (tpdi_csn_clk_sys),
        .tpdi_lsu_read_done         (tpdi_lsu_read_done),
        .tpdi_lsu_write_done        (tpdi_lsu_write_done),
        .tpdi_lsu_rdata_odd         (lsu_rdata_odd_reg),
        .tpdi_lsu_rdata_even        (lsu_rdata_even_reg),


        //LSU master interface
        .tpdi_req                   (tpdi_lsu_req),
        .tpdi_we                    (tpdi_lsu_we),
        .tpdi_be                    (tpdi_lsu_be),
        .tpdi_gnt                   (tpdi_lsu_gnt),
        .tpdi_rvalid                (tpdi_lsu_rvalid),
        .tpdi_rdata                 (tpdi_lsu_rdata)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
        ) i_tpdi_clk_mux (
        .a      (tpdi_clk),
        .b      (clk_sys),
        .sel    (scan_mode),

        .y      (tpdi_clk_muxed)
    );

    always_ff @(posedge clk_sys or posedge rst ) begin
        if (rst) begin
            tpdi_rdy_reg <= 1'b1;
        end else begin
            if (tpdi_lsu_req_edge) begin
                tpdi_rdy_reg    <=1'b0;
            end else 
            if (tpdi_lsu_rvalid) begin
                tpdi_rdy_reg    <=1'b1;
            end
        end
    end

    assign tpdi_rdy = tpdi_rdy_reg;

    //Edge detector on requests of TPDI to LSU
    always_ff @(posedge clk_sys or posedge rst ) begin
        if (rst) begin
            tpdi_lsu_req_reg    <= 1'b0;
        end else begin
            tpdi_lsu_req_reg    <= tpdi_lsu_req_nxt;
        end  
    end

    assign tpdi_lsu_req_nxt      = tpdi_do_lsu_read | tpdi_do_lsu_write;

    always_comb begin
        if (!tpdi_lsu_req_reg && tpdi_lsu_req_nxt != tpdi_lsu_req_reg) begin
            tpdi_lsu_req_edge    = 1'b1;    
        end else begin
            tpdi_lsu_req_edge    = 1'b0;
        end 
    end 

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
        ) i_tpdi_csn_mux (
        .a              (tpdi_csn),
        .b              (rst),
        .sel            (scan_mode),

        .y              (tpdi_csn_muxed)
    );

    sig_sync #(
        .G_RESET_VALUE  (1'b1)
    ) i_tpdi_csn_resync (
        .clk            (clk_sys),
        .rst            (rst),
        .data_in        (tpdi_csn),
        .data_out       (tpdi_csn_clk_sys)
    );

/*
// pragma translate_off

    //Timming check assertion
    // tpdi_clk should be at least 4 times slower than sys_clk
    property tpdi_clk_vs_sys_clk_p;
        realtime assert_time;
        realtime tpdi_period;
        realtime sys_period;

        disable iff(rst == 1 | tpdi_csn == 1)
        @(posedge tpdi_clk) (1, assert_time=$realtime) ##1 (1, tpdi_period=$realtime-assert_time) |->
          @(posedge clk_sys) (1, assert_time=$realtime) ##1 (1, sys_period=$realtime-assert_time) ##0 (sys_period <= tpdi_period/1.0);
    endproperty

    tpdi_clk_vs_sys_clk_a : assert property(tpdi_clk_vs_sys_clk_p)
    else   $display("ERROR: tpdi_clk period was faster than sys_clk/4");

// pragma translate_on
*/

endmodule