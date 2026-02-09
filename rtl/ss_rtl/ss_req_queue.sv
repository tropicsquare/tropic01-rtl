/**************************************************************************************************
* Serial subsystem - Request queue
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ss_req_queue #(
        parameter int G_REQ_QUEUE_DEPTH         = 64,
        parameter int G_FLAT_REQQ_ADDR_SIZE     = 6
    )(
        // Clocks and resets
        input logic                              clk_sys,
        input logic                              clk_spi,
        input logic                              clk_reqq_write,
        input logic                              clk_nreq_flg,
        input logic                              rst,
        input logic                              rst_spi_delayed,

        // FIFO Write port
        input  logic                             reqq_write,
        input  logic [31:0]                      reqq_write_data,

        // FIFO Read port
        input  logic                             reqq_read,
        input  logic                             reqq_rptr_move,
        output logic [31:0]                      reqq_read_data,

        // Pointers
        output logic [15:0]                      reqq_wptr_bin,
        output logic [15:0]                      reqq_rptr_bin,

        // Flat access port
        input  logic [G_FLAT_REQQ_ADDR_SIZE-1:0] reqq_flat_addr,
        input  logic                             reqq_flat_read,

        // Configuration from register map
        input  logic [15:0]                      reqq_wmlvl,
        output logic                             reqq_ovrfl_set,
        output logic                             reqq_nreq_clr,
        input  logic                             status_nreqn,
        input  logic                             sys_csn,

        // Status indication
        output logic                             stat_reqq_wmlvl,
        output logic                             stat_reqq_nety,
        output logic                             sck_reqq_nreq,

        // Manufacturing testability
        input  logic                             scan_mode

`ifdef TS_MBIST
        ,
        // MBIST interface
        input  logic                                    mbist_en,
        input  logic                                    mbist_clk,
        input  logic                                    mbist_cs,
        input  logic                                    mbist_write,
        input  logic [$clog2(G_REQ_QUEUE_DEPTH)-1 : 0]  mbist_addr,
        input  logic [31:0]                             mbist_wdata,
        output logic [31:0]                             mbist_rdata
`endif
    );

    // Width of pointers must be +1 higher
    localparam C_PTR_WIDTH = $clog2(G_REQ_QUEUE_DEPTH) + 1;

    // Pointers
    logic [C_PTR_WIDTH-1:0] spi_wptr_bin;
    logic [C_PTR_WIDTH-1:0] spi_wptr_bin_next;
    logic [C_PTR_WIDTH-1:0] spi_wptr_gray_cdc;
    logic [C_PTR_WIDTH-1:0] spi_wptr_gray_next;

    logic [C_PTR_WIDTH-1:0] spi_rptr_bin;
    logic [C_PTR_WIDTH-1:0] spi_rptr_gray;

    logic [C_PTR_WIDTH-1:0] sys_wptr_bin;
    logic [C_PTR_WIDTH-1:0] sys_wptr_gray;

    logic [C_PTR_WIDTH-1:0] sys_rptr_bin;
    logic [C_PTR_WIDTH-1:0] sys_rptr_bin_next;
    logic [C_PTR_WIDTH-1:0] sys_rptr_gray_cdc;
    logic [C_PTR_WIDTH-1:0] sys_rptr_gray_next;

    // RAM control
    logic spi_write_ok;
    logic sys_read_ok;
    logic [C_PTR_WIDTH-2:0] req_queue_ram_addr;
    logic sys_ram_read;

    // Statuses
    logic spi_low_ptr_bits_eq;
    logic spi_msb_ptr_bit_eq;
    logic spi_full;
    logic spi_ety;

    logic sys_low_ptr_bits_eq;
    logic sys_msb_ptr_bit_eq;
    logic sys_full;
    logic sys_ety;
    logic sys_wm_cond_a;
    logic sys_wm_cond_b;

    // Overflow handling
    logic spi_ovrfl_set_req;
    logic sys_ovrfl_set_req;

    logic sys_capnsync_ovrfl_rst;
    logic sys_capnsync_nreq_rst;

    logic [31:0] reqq_read_data_i;
    logic [31:0] reqq_read_data_i_delayed;

    logic sys_ety_n_q;

    logic sck_reqq_nreq_rst_d;
    logic sck_reqq_nreq_rst_q;

    logic status_nreqn_pos_edge;
    logic status_nreqn_q;
    logic status_nreqn_q_clr_flag;

    /*********************************************************************************************
     *********************************************************************************************
     * SCK clock domain
     *********************************************************************************************
     *********************************************************************************************/

    assign spi_write_ok = reqq_write & !spi_full;

    assign spi_low_ptr_bits_eq = spi_wptr_bin[C_PTR_WIDTH-2:0] == spi_rptr_bin[C_PTR_WIDTH-2:0];

    assign spi_msb_ptr_bit_eq = spi_wptr_bin[C_PTR_WIDTH-1] == spi_rptr_bin[C_PTR_WIDTH-1];
    assign sys_msb_ptr_bit_eq = sys_wptr_bin[C_PTR_WIDTH-1] == sys_rptr_bin[C_PTR_WIDTH-1];

    assign spi_full = spi_low_ptr_bits_eq && (!spi_msb_ptr_bit_eq);
    assign spi_ety = spi_low_ptr_bits_eq && spi_msb_ptr_bit_eq;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Write pointer
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Registered Gray pointer
    always_ff @(posedge clk_reqq_write or posedge rst)
    begin
        if (rst) begin
            spi_wptr_gray_cdc <= 0;
        end else begin
            if (spi_write_ok) begin
                spi_wptr_gray_cdc <= spi_wptr_gray_next;
            end
        end
    end

    // Conversion to bin
    gray_to_bin #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) spi_gray_to_bin_wptr_inst (
        .data_in    (spi_wptr_gray_cdc),
        .data_out   (spi_wptr_bin)
    );

    assign spi_wptr_bin_next = spi_wptr_bin + 1;

    // Convert back to gray
    bin_to_gray #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) bin_to_gray_wptr_inst (
        .data_in    (spi_wptr_bin_next),
        .data_out   (spi_wptr_gray_next)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Read pointer
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Convert resynchronized pointer to bin
    gray_to_bin #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) spi_gray_to_bin_rptr_inst (
        .data_in    (spi_rptr_gray),
        .data_out   (spi_rptr_bin)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Overflow indication
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Overflow flag is set when attempting to write full FIFO! Flag itself is held in register
    // map! A flag in SCK domain is captured upon attempt to write to full Queue. It is
    // resynchronized to sys_clk domain and registered by one FF more. This FF is then used
    // to set the flag in register map and asynchronously clear synchronizer and captured flag!
    // Note that the design uses "Capture register and resynchronizer" in SPI domain.

    // We might get only one edge on "clk_reqq_write" at the end of transfer! Thus we will
    // never clear this flip-flop and thus will not be able to again re-set the flag if next
    // write to full Request Queue occurs!
    always_ff @(posedge clk_reqq_write or posedge rst_spi_delayed)
    begin
        if (rst_spi_delayed) begin
            spi_ovrfl_set_req <= 1'b0;
        end else begin
            if (spi_full & reqq_write) begin
                spi_ovrfl_set_req <= 1'b1;
            end else begin
                spi_ovrfl_set_req <= 1'b0;
            end
        end
    end

    cap_n_sync_dft cap_n_sync_ovrfl_inst (
        .event_in   (spi_ovrfl_set_req),
        .rst_event  (sys_capnsync_ovrfl_rst),
        .clk        (clk_sys),

        .tst_en     (scan_mode),

        .event_out  (sys_ovrfl_set_req)
    );

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            reqq_ovrfl_set <= 1'b0;
        end else begin
            reqq_ovrfl_set <= sys_ovrfl_set_req;
        end
    end

    rst_reg #(
        .G_RST_VALUE(1'b1)
    ) rst_reg_ovrfl_rst_inst (
        .rst        (rst),
        .clk        (clk_sys),

        .tst_en     (scan_mode),

        .d          (sys_ovrfl_set_req),
        .q          (sys_capnsync_ovrfl_rst)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // STATUS[NREQ] flag indication
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // New Request flag is set by csn rising edge when there was a write to request queue!
    cap_n_sync_dft cap_n_sync_nreq_inst (
        .event_in   (clk_nreq_flg),
        .rst_event  (sys_capnsync_nreq_rst),
        .clk        (clk_sys),

        .tst_en     (scan_mode),

        .event_out  (reqq_nreq_clr)
    );

    rst_reg #(
        .G_RST_VALUE(1'b1)
    ) rst_reg_nreq_rst_inst (
        .rst        (rst),
        .clk        (clk_sys),

        .tst_en     (scan_mode),

        .d          (reqq_nreq_clr),
        .q          (sys_capnsync_nreq_rst)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // sck_reqq_nreq indication
    ///////////////////////////////////////////////////////////////////////////////////////////////

    always_ff @(posedge clk_nreq_flg or posedge sck_reqq_nreq_rst_q)
    begin
        if (sck_reqq_nreq_rst_q) begin
            sck_reqq_nreq <= 1'b0;
        end else begin
            sck_reqq_nreq <= 1'b1;
        end
    end

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            status_nreqn_q_clr_flag <= 1'b0;
            status_nreqn_q <= 1'b0;
        end else begin
            status_nreqn_q <= status_nreqn;

            ///////////////////////////////////////////////////////////////////////////////////////
            // Capture the clear in case CSN is low. This way we:
            //  - Clear the flag also for currently on-going transfer.
            //  - Avoid metastability on "sck_reqq_nreq" because if CSN posedge edge occurs,
            //    (clock of sck_reqq_nreq) and flag would be cleared at the same time (reset
            //     pin of sck_reqq_nreq), the clear is held two clock cycles (until csn
            //     resynchronizes to clk_sys)
            //  - The sck_reqq_nreq is cleared only at the end of current transfer.
            ///////////////////////////////////////////////////////////////////////////////////////
            if (status_nreqn_pos_edge) begin
                status_nreqn_q_clr_flag <= 1'b1;
            end else if (sys_csn) begin
                status_nreqn_q_clr_flag <= 1'b0;
            end else begin
                status_nreqn_q_clr_flag <= status_nreqn_q_clr_flag;
            end

        end
    end

    assign status_nreqn_pos_edge = (status_nreqn_q == 1'b0 && status_nreqn == 1'b1) ? 1'b1 : 1'b0;
    assign sck_reqq_nreq_rst_d = (status_nreqn_q_clr_flag & sys_csn) ? 1'b1 : 1'b0;

    rst_reg #(
        .G_RST_VALUE(1'b1)
    ) rst_reg_sck_reqq_nreq_inst (
        .rst        (rst),
        .clk        (clk_sys),

        .tst_en     (scan_mode),

        .d          (sck_reqq_nreq_rst_d),
        .q          (sck_reqq_nreq_rst_q)
    );


    /**********************************************************************************************
     **********************************************************************************************
     * CDC
     **********************************************************************************************
     *********************************************************************************************/

    // Resynchronize Gray coded pointers
    genvar i;
        generate
            for (i = 0; i < C_PTR_WIDTH; i++) begin

                // Read pointer, SYS_CLK -> SPI_CLK
                sig_sync sig_sync_rptr_inst(
                    .clk        (clk_spi),
                    .rst        (rst),
                    .data_in    (sys_rptr_gray_cdc[i]),

                    .data_out   (spi_rptr_gray[i])
                );

                // Write pointer, SPI_CLK -> SYS_CLK
                sig_sync sig_sync_wptr_inst(
                    .clk        (clk_sys),
                    .rst        (rst),
                    .data_in    (spi_wptr_gray_cdc[i]),

                    .data_out   (sys_wptr_gray[i])
                );

            end
        endgenerate;

    // RAM memory (accessed from both domains, so strictly speaking a it is CDC)
    // Write is in "sck domain"
    ss_req_queue_ram # (
        .G_REQ_QUEUE_DEPTH  (G_REQ_QUEUE_DEPTH)
    ) ss_req_queue_ram_inst (
        .clk_write          (clk_reqq_write),
        .clk_read           (clk_sys),
        .data_in            (reqq_write_data),
        .wr_address         (spi_wptr_bin[C_PTR_WIDTH-2:0]),
        .rd_address         (req_queue_ram_addr),

        .write              (spi_write_ok),
        .read               (sys_ram_read),
        .data_out           (reqq_read_data_i),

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

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Gate read data by explicit AND gates to avoid X propagation from un-initialized RAM!
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // This delay is only to prevent violations on explicit AND gate in simulation

    assign
// pragma translate_off
    #20ps
// pragma translate_on
    reqq_read_data_i_delayed = reqq_read_data_i;

    genvar j;
    generate
        for (j = 0; j < 32; j++) begin
            // Use clock AND - the same as regular AND, but should guarantee optimization will not
            // put any other logic here, and therefore it will kill X propagation on gates!
            gate_and_2 gate_and_2_gate_inst (
                .a     (reqq_read_data_i_delayed[j]),
                .b     (sys_ety_n_q),

                .y     (reqq_read_data[j])
            );
        end
    endgenerate;

    /**********************************************************************************************
     **********************************************************************************************
     * System clock domain
     **********************************************************************************************
     *********************************************************************************************/

    assign sys_read_ok = reqq_read & reqq_rptr_move & !sys_ety;

    assign sys_low_ptr_bits_eq = sys_wptr_bin[C_PTR_WIDTH-2:0] == sys_rptr_bin[C_PTR_WIDTH-2:0];

    assign sys_full = (sys_low_ptr_bits_eq) &&
                      (sys_wptr_bin[C_PTR_WIDTH-1] != sys_rptr_bin[C_PTR_WIDTH-1]);

    assign sys_ety = (sys_low_ptr_bits_eq) &&
                     (sys_wptr_bin[C_PTR_WIDTH-1] == sys_rptr_bin[C_PTR_WIDTH-1]);


    assign sys_wm_cond_a = ((sys_wptr_bin[C_PTR_WIDTH-2:0] -
                             sys_rptr_bin[C_PTR_WIDTH-2:0]) > reqq_wmlvl);

    assign sys_wm_cond_b = (G_REQ_QUEUE_DEPTH - (sys_rptr_bin[C_PTR_WIDTH-2:0] -
                            sys_wptr_bin[C_PTR_WIDTH-2:0])) > reqq_wmlvl;

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            sys_ety_n_q <= 1'b0;
        end else begin
            sys_ety_n_q <= !sys_ety;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Read pointer
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Registered Gray version
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            sys_rptr_gray_cdc <= 0;
        end else begin
            if (sys_read_ok) begin
                sys_rptr_gray_cdc <= sys_rptr_gray_next;
            end
        end
    end

    // Conversion to bin
    gray_to_bin #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) sys_gray_to_bin_rptr_inst (
        .data_in    (sys_rptr_gray_cdc),
        .data_out   (sys_rptr_bin)
    );

    assign sys_rptr_bin_next = sys_rptr_bin + 1;

    // Convert back to gray
    bin_to_gray #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) bin_to_gray_rptr_next_inst (
        .data_in    (sys_rptr_bin_next),
        .data_out   (sys_rptr_gray_next)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Write pointer
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Convert resynchronized pointer to bin
    gray_to_bin #(
        .G_WIDTH    (C_PTR_WIDTH)
    ) sys_gray_to_bin_wptr_inst (
        .data_in    (sys_wptr_gray),
        .data_out   (sys_wptr_bin)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Status bits
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            stat_reqq_wmlvl <= 1'b0;
            stat_reqq_nety <= 1'b0;

        end else begin
            stat_reqq_wmlvl <= 1'b0;

            // Case when both has the same highest bit
            if (sys_msb_ptr_bit_eq) begin
                if (sys_wm_cond_a) begin
                    stat_reqq_wmlvl <= 1'b1;
                end

            // Case with different highest bit
            end else begin
                if (sys_wm_cond_b) begin
                    stat_reqq_wmlvl <= 1'b1;
                end
            end

            if (!sys_ety) begin
                stat_reqq_nety <= 1'b1;
            end else begin
                stat_reqq_nety <= 1'b0;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Muxing flat access mode with regular access
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Each next address +0x4 reads next word!
    assign req_queue_ram_addr = (reqq_flat_read) ? reqq_flat_addr : sys_rptr_bin;

    // Read can be either from flat acess, or regular one
    assign sys_ram_read = reqq_flat_read | reqq_read;

    // Do NOT publich highest bit, that is only to distiguish full/empty situation!
    assign reqq_wptr_bin[C_PTR_WIDTH-2:0] = sys_wptr_bin;
    assign reqq_wptr_bin[15:C_PTR_WIDTH-1] = 1'b0;

    assign reqq_rptr_bin[C_PTR_WIDTH-2:0] = sys_rptr_bin;
    assign reqq_rptr_bin[15:C_PTR_WIDTH-1] = 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

// synthesis translate_off
// synthesis translate_on

endmodule