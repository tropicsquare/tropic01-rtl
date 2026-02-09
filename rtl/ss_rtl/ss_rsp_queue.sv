/**************************************************************************************************
* Serial subsystem - Response queue
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ss_rsp_queue #(
        parameter int G_RSP_QUEUE_DEPTH         = 64,
        parameter int G_FLAT_RSPQ_ADDR_SIZE     = 6
    )(
        // Clocks and resets
        input  logic                             clk_sys,
        input  logic                             clk_spi,
        input  logic                             clk_rspq_rptr,
        input  logic                             rst,
        input  logic                             rst_spi_delayed,
        input  logic                             rst_rspq_sys,

        // FIFO Write port
        input  logic                             rspq_write,
        input  logic                             rspq_wptr_move,
        input  logic [31:0]                      rspq_write_data,

        // FIFO Read port
        input  logic                             rspq_read,
        input  logic                             rspq_rptr_move,
        output logic [31:0]                      rspq_read_data,

        // Pointers
        output logic [15:0]                      rspq_wptr_bin,
        output logic [15:0]                      rspq_rptr_bin,

        // Flat access port
        input  logic [G_FLAT_RSPQ_ADDR_SIZE-1:0] rspq_flat_addr,
        input  logic                             rspq_flat_write,
        input  logic [31:0]                      rspq_flat_write_data,

        // Configuration from register map
        input  logic [15:0]                      rspq_wmlvl,
        output logic                             rspq_undfl_set,

        // Status indication
        output logic                             stat_rspq_wmlvl,
        output logic                             stat_rspq_full,
        output logic                             rspq_ety,

        // Manufacturing testability
        input  logic                             scan_mode
`ifdef TS_MBIST
        ,
        // MBIST interface
        input  logic                                    mbist_en,
        input  logic                                    mbist_clk,
        input  logic                                    mbist_cs,
        input  logic                                    mbist_write,
        input  logic [$clog2(G_RSP_QUEUE_DEPTH)-1 : 0]  mbist_addr,
        input  logic [31:0]                             mbist_wdata,
        output logic [31:0]                             mbist_rdata
`endif
    );

    // Width of pointers must be +1 higher
    localparam C_PTR_WIDTH = $clog2(G_RSP_QUEUE_DEPTH) + 1;

    // Pointers
    logic [C_PTR_WIDTH-1:0] sys_wptr_bin;
    logic [C_PTR_WIDTH-1:0] sys_wptr_bin_next;
    logic [C_PTR_WIDTH-1:0] sys_wptr_gray_cdc;
    logic [C_PTR_WIDTH-1:0] sys_wptr_gray_next;

    logic [C_PTR_WIDTH-1:0] sys_rptr_bin;
    logic [C_PTR_WIDTH-1:0] sys_rptr_gray;

    logic [C_PTR_WIDTH-1:0] spi_wptr_bin;
    logic [C_PTR_WIDTH-1:0] spi_wptr_gray;

    logic [C_PTR_WIDTH-1:0] spi_rptr_bin;
    logic [C_PTR_WIDTH-1:0] spi_rptr_bin_next;
    logic [C_PTR_WIDTH-1:0] spi_rptr_gray_cdc;
    logic [C_PTR_WIDTH-1:0] spi_rptr_gray_next;

    logic [C_PTR_WIDTH-2:0] rspq_queue_ram_addr;
    logic                   rspq_queue_ram_write;
    logic [31:0]            rspq_queue_ram_write_data;

    // RAM control
    logic sys_write_ok;
    logic spi_read_ok;

    // Statuses
    logic spi_low_ptr_bits_eq;
    logic spi_full;
    logic spi_ety;

    logic sys_low_ptr_bits_eq;
    logic sys_msb_ptr_bit_eq;

    logic sys_full;
    logic sys_ety;

    logic sys_wm_cond_a;
    logic sys_wm_cond_b;

    // Underflow setting indication
    logic sys_undfl_set_req;
    logic spi_undfl_set_req;

    logic sys_capnsync_rst;

    logic rst_rspq_spi;
    logic rst_rspq_spi_scan;

    /**********************************************************************************************
     **********************************************************************************************
     * System clock domain
     **********************************************************************************************
     *********************************************************************************************/

    assign sys_write_ok = rspq_write & rspq_wptr_move & !sys_full;

    assign sys_low_ptr_bits_eq = sys_wptr_bin[C_PTR_WIDTH-2:0] == sys_rptr_bin[C_PTR_WIDTH-2:0];
    assign sys_msb_ptr_bit_eq = sys_wptr_bin[C_PTR_WIDTH-1] == sys_rptr_bin[C_PTR_WIDTH-1];

    assign sys_full = sys_low_ptr_bits_eq && (!sys_msb_ptr_bit_eq);
    assign sys_ety = sys_low_ptr_bits_eq && sys_msb_ptr_bit_eq;

    assign sys_wm_cond_a = (sys_wptr_bin[C_PTR_WIDTH-2:0] -
                            sys_rptr_bin[C_PTR_WIDTH-2:0]) < rspq_wmlvl;

    assign sys_wm_cond_b = (G_RSP_QUEUE_DEPTH - (sys_rptr_bin[C_PTR_WIDTH-2:0] -
                            sys_wptr_bin[C_PTR_WIDTH-2:0])) < rspq_wmlvl;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Write pointer
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Registered Gray version
    always_ff @(posedge clk_sys or posedge rst_rspq_sys)
    begin
        if (rst_rspq_sys) begin
            sys_wptr_gray_cdc <= 0;
        end else begin
            if (sys_write_ok) begin
                sys_wptr_gray_cdc <= sys_wptr_gray_next;
            end
        end
    end

    // Conversion to bin
    gray_to_bin #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) sys_gray_to_bin_wptr_inst (
        .data_in    (sys_wptr_gray_cdc),
        .data_out   (sys_wptr_bin)
    );

    // Next value of pointer is +1
    assign sys_wptr_bin_next = sys_wptr_bin + 1;

    // Convert back to gray
    bin_to_gray #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) sys_bin_to_gray_wptr_next_inst (
        .data_in    (sys_wptr_bin_next),
        .data_out   (sys_wptr_gray_next)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Read pointer
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Convert resynchronized pointer to bin
    gray_to_bin #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) sys_gray_to_bin_rptr_inst (
        .data_in    (sys_rptr_gray),
        .data_out   (sys_rptr_bin)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Watermark
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            stat_rspq_wmlvl <= 1'b0;
            stat_rspq_full <= 1'b0;
        end else begin
            stat_rspq_wmlvl <= 1'b0;

            // Case when both has the same highest bit
            if (sys_msb_ptr_bit_eq) begin
                if (sys_wm_cond_a) begin
                    stat_rspq_wmlvl <= 1'b1;
                end

            // Case with different highest bit
            end else begin
                if (sys_wm_cond_b) begin
                    stat_rspq_wmlvl <= 1'b1;
                end
            end

            if (sys_full) begin
                stat_rspq_full <= 1'b1;
            end else begin
                stat_rspq_full <= 1'b0;
            end

        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Muxing flat access mode with regular access
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign rspq_queue_ram_addr = (rspq_flat_write) ? rspq_flat_addr : sys_wptr_bin;
    assign rspq_queue_ram_write_data = (rspq_flat_write) ? rspq_flat_write_data : rspq_write_data;

    assign rspq_queue_ram_write = rspq_flat_write | (rspq_write & !sys_full);


    /**********************************************************************************************
     **********************************************************************************************
     * CDC
     **********************************************************************************************
     *********************************************************************************************/

    // Resynchronize Gray coded pointers
    genvar i;
        generate
            for (i = 0; i < C_PTR_WIDTH; i++) begin

                // Write pointer, SYS_CLK -> SPI_CLK
                sig_sync sig_sync_wptr_inst(
                    .clk        (clk_spi),
                    .rst        (rst),
                    .data_in    (sys_wptr_gray_cdc[i]),

                    .data_out   (spi_wptr_gray[i])
                );

                // Read pointer, SPI_CLK -> SYS_CLK
                sig_sync sig_sync_rptr_inst(
                    .clk        (clk_sys),
                    .rst        (rst_rspq_sys),
                    .data_in    (spi_rptr_gray_cdc[i]),

                    .data_out   (sys_rptr_gray[i])
                );

            end
        endgenerate;

    // RAM memory (accessed from both domains, so strictly speaking a it is CDC)
    // Write is in "sck domain"
    ss_rsp_queue_ram # (
        .G_RSP_QUEUE_DEPTH  (G_RSP_QUEUE_DEPTH)
    ) ss_rsp_queue_ram_inst (
        .clk_write          (clk_sys),
        .clk_read           (clk_spi),
        .data_in            (rspq_queue_ram_write_data),
        .wr_address         (rspq_queue_ram_addr),
        .rd_address         (spi_rptr_bin[C_PTR_WIDTH-2:0]),

        .write              (rspq_queue_ram_write),
        .read               (rspq_read),
        .data_out           (rspq_read_data),

        // Scan mode
        .scan_mode          (scan_mode)
`ifdef TS_MBIST
        ,
        // MBIST interface
        .mbist_en           (mbist_en),
        .mbist_clk          (mbist_clk),
        .mbist_cs           (mbist_cs),
        .mbist_write        (mbist_write),
        .mbist_addr         (mbist_addr),
        .mbist_wdata        (mbist_wdata),
        .mbist_rdata        (mbist_rdata)
`endif
    );

    // Resynchronize response queue reset

    // Note that if COMMAND[RSPQCLR] is issued during SPI transfer, reset is asserted only
    // after SPI transfer ends! Out of SPI transfer, reset synchronizer output is thus
    // asserted, and gets de-asserted only during next SPI transfer (since during the transfer
    // it has no clock). This holds only SPI side of response queue in reset. sys_clk side
    // of the queue reset is de-asserted immediately (after end of transfer), and thus
    // AHB master can fill in data (and increment write pointer), while SPI side is still
    // in reset. During first cycles of next SPI transfer it comes out of reset.
    rst_sync_var #(
        .G_NUM_STAGES       (2),
        .G_RESET_POLARITY   (1'b1)
    ) rst_sync_inst (
        .clk        (clk_spi),
        .rst_in     (rst_rspq_sys),

        .rst_out    (rst_rspq_spi)
    );

    // In scan mode, SCK clock domain is driven from sys clock domain
    gate_mux_2 gate_mux_2 (
        .a          (rst_rspq_spi),
        .b          (rst_rspq_sys),
        .sel        (scan_mode),

        .y          (rst_rspq_spi_scan)
    );


    /*********************************************************************************************
     *********************************************************************************************
     * SCK clock domain
     *********************************************************************************************
     *********************************************************************************************/

    // Read from FIFO memory does not mean we must move to next reaad pointer position!
    // These two things are separated!
    assign spi_read_ok = rspq_rptr_move & !spi_ety;

    assign spi_low_ptr_bits_eq = spi_wptr_bin[C_PTR_WIDTH-2:0] == spi_rptr_bin[C_PTR_WIDTH-2:0];

    assign spi_full = (spi_low_ptr_bits_eq) &&
                      (spi_wptr_bin[C_PTR_WIDTH-1] != spi_rptr_bin[C_PTR_WIDTH-1]);

    assign spi_ety = (spi_low_ptr_bits_eq) &&
                     (spi_wptr_bin[C_PTR_WIDTH-1] == spi_rptr_bin[C_PTR_WIDTH-1]);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Read pointer
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Registered Gray pointer
    always_ff @(posedge clk_rspq_rptr or posedge rst_rspq_spi_scan)
    begin
        if (rst_rspq_spi_scan) begin
            spi_rptr_gray_cdc <= 0;
        end else begin
            if (spi_read_ok) begin
                spi_rptr_gray_cdc <= spi_rptr_gray_next;
            end
        end
    end

    // Conversion to bin
    gray_to_bin #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) spi_gray_to_bin_rptr_inst (
        .data_in    (spi_rptr_gray_cdc),
        .data_out   (spi_rptr_bin)
    );

    assign spi_rptr_bin_next = spi_rptr_bin + 1;

    // Convert back to gray
    bin_to_gray #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) spi_bin_to_gray_inst (
        .data_in    (spi_rptr_bin_next),
        .data_out   (spi_rptr_gray_next)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Write pointer
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Convert resynchronized pointer to bin
    gray_to_bin #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) spi_gray_to_bin_inst (
        .data_in    (spi_wptr_gray),
        .data_out   (spi_wptr_bin)
    );

    assign rspq_ety = spi_ety;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Underflow indication
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Underflow flag is set when attempting to read empty FIFO! Flag itself is held in register
    // map! A flag in SCK domain is captured upon attempt to read from empty Queue. It is
    // resynchronized to sys_clk domain and registered by one FF more. This FF is then used
    // to set the flag in register map and asynchronously clear synchronizer and captured flag!
    // Note that the design uses "Capture register and resynchronizer" in SPI domain.

    // We need to use "clk_rspq_rptr" to clock it, because if we used clk_spi, then dummy undfl
    // would be set when reading last byte of last word of response! Thisway we guarantee that
    // we only set the flag when FIFO is empty and we really attempt to move to next word, not
    // just read RAM content!

    // Since we use "clk_rspq_rptr", we might get only one pos-edge at the end of transfer
    // (if we attempt to read out via short transfer, we attempt to move read pointer only once).
    // This might be at the same time as "csn" rising edge. Thus, we must clear this flop with
    // delayed reset (derived from delayed csn)
    always_ff @(posedge clk_rspq_rptr or posedge rst_spi_delayed)
    begin
        if (rst_spi_delayed) begin
            spi_undfl_set_req <= 1'b0;
        end else begin
            if (spi_ety) begin
                spi_undfl_set_req <= 1'b1;
            end else begin
                spi_undfl_set_req <= 1'b0;
            end
        end
    end

    cap_n_sync_dft cap_n_sync_undfl_inst (
        .event_in   (spi_undfl_set_req),
        .rst_event  (sys_capnsync_rst),
        .clk        (clk_sys),

        .tst_en     (scan_mode),

        .event_out  (sys_undfl_set_req)
    );

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            rspq_undfl_set <= 1'b0;
        end else begin
            rspq_undfl_set <= sys_undfl_set_req;
        end
    end

    rst_reg #(
        .G_RST_VALUE(1'b1)
    ) rst_reg_rspq_undfl_set_inst (
        .rst(rst),
        .clk(clk_sys),

        .tst_en(scan_mode),

        .d(sys_undfl_set_req),
        .q(sys_capnsync_rst)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Pointer propagation to output
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Do NOT publich highest bit, that is only to distiguish full/empty situation!
    assign rspq_wptr_bin[C_PTR_WIDTH-2:0] = sys_wptr_bin;
    assign rspq_wptr_bin[15:C_PTR_WIDTH-1] = 1'b0;

    assign rspq_rptr_bin[C_PTR_WIDTH-2:0] = sys_rptr_bin;
    assign rspq_rptr_bin[15:C_PTR_WIDTH-1] = 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

// synthesis translate_off
// synthesis translate_on

endmodule