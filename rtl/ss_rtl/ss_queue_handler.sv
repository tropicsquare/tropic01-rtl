/**************************************************************************************************
* Serial subsystem - Queue handler
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ss_queue_handler (
        // Clock and reset
        input  logic        clk_spi,
        input  logic        rst_spi,
        input  logic        rst,
        output logic        clk_reqq_write_en,
        output logic        clk_reqq_write_csn_en,

        output logic        clk_rspq_rptr_en,
        output logic        clk_rspq_rptr_csn_en_set,
        output logic        clk_rspq_rptr_csn_en_clr,

        // Signals from/to SPI slave
        input  logic [7:0]  spi_rx_data,
        input  logic        spi_rx_write,
        output logic [7:0]  spi_tx_data,
        input  logic        spi_tx_read,

        input  logic        first_byte,
        input  logic        first_bit,

        // Configuration signals from register map
        input  logic [7:0]  spi_no_resp,
        input  logic        spi_bigend,
        input  logic        spi_fbstat,
        input  logic [3:0]  spi_fbval,

        // Status of Request Queue
        input  logic        status_nreqn,

        // Access to Request queue
        // Write is always enabled! Clocks are ungated only when the write shall be executed!
        output logic [31:0] reqq_write_data,

        // Access to Response queue
        output logic        rspq_read,
        input  logic [31:0] rspq_read_data,
        input  logic        rspq_ety,
        output logic        rspq_rptr_move
    );

    // Byte counters
    logic [1:0]  rx_byte_cnt_q;
    logic [1:0]  tx_byte_cnt_q;

    logic [1:0]  rx_byte_cnt_d;
    logic [1:0]  tx_byte_cnt_d;

    // Internal buffer for write to Request queue
    logic [31:0] reqq_write_buf;

    logic        gate_rspq_output;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Byte counters on RX/TX.
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            rx_byte_cnt_q <= 2'b00;
            tx_byte_cnt_q <= 2'b00;
        end else begin
            if (spi_rx_write) begin
                rx_byte_cnt_q <= rx_byte_cnt_d;
            end

            // First read occurs before transmitting first byte!
            if (spi_tx_read & !first_byte) begin
                tx_byte_cnt_q <= tx_byte_cnt_d;
            end
        end
    end

    assign rx_byte_cnt_d = rx_byte_cnt_q + 1;
    assign tx_byte_cnt_d = tx_byte_cnt_q + 1;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Request queue write data
    //
    // Note: RX word register MUST NOT be reset by rst_spi, since rst_spi is directly
    //       combinatorially derived from CSN. RX word register is written to Request Queue by
    //       clock which are also gated by CSN. Thus, we want to avoid having race condition when
    //       source flop would be reset by a signal which gates destination (Request queue RAM)!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_spi or posedge rst)
    begin
        if (rst) begin
            reqq_write_buf <= 0;
        end else begin
            if (spi_rx_write) begin
                case (rx_byte_cnt_q)

                    // Clear whole shift register upon write of first word. This will make sure
                    // that padding in case of non-multiple-of-4 lenght is 0, not rubbish!
                    0:
                    begin
                        reqq_write_buf[7:0]  <= spi_rx_data;
                        reqq_write_buf[31:8] <= 24'h000000;
                    end
                    1: reqq_write_buf[15:8]  <= spi_rx_data;
                    2: reqq_write_buf[23:16] <= spi_rx_data;
                    3: reqq_write_buf[31:24] <= spi_rx_data;
                endcase
            end
        end
    end

    assign reqq_write_data = (spi_bigend == 1'b0) ?
                              reqq_write_buf :
                              {reqq_write_buf[7:0], reqq_write_buf[15:8],
                               reqq_write_buf[23:16], reqq_write_buf[31:24]};

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Selection of read data from Response queue
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        spi_tx_data = spi_no_resp;

        // Here we mux in values directly from SYS clk domain. It is OK, TX Data goes only
        // to output shift regiter, that one will de-metastabilize and fan-out only outside of
        // chip. Further FW knows "fbval" shall not contain any multi-bit value but shall be
        // set only bit by bit.
        if (first_bit & spi_fbstat) begin
            spi_tx_data = {2'b00, spi_fbval, status_nreqn, 1'b0};

        end else if (gate_rspq_output) begin
            spi_tx_data = spi_no_resp;

        end else begin
            if (spi_bigend == 1'b0) begin
                case (tx_byte_cnt_q)
                    0: spi_tx_data = rspq_read_data[7:0];
                    1: spi_tx_data = rspq_read_data[15:8];
                    2: spi_tx_data = rspq_read_data[23:16];
                    3: spi_tx_data = rspq_read_data[31:24];
                endcase
            end else begin
                case (tx_byte_cnt_q)
                    0: spi_tx_data = rspq_read_data[31:24];
                    1: spi_tx_data = rspq_read_data[23:16];
                    2: spi_tx_data = rspq_read_data[15:8];
                    3: spi_tx_data = rspq_read_data[7:0];
                endcase
            end
        end
    end

    // We must gate the data read from response queue by no_resp. But this can't be combo logic
    // gating! Response queue becomes empty right after moving pointer! Thus we must gate
    // response queue output only when there really is attempt to read from empty queue by
    // SPI slave!
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            gate_rspq_output <= 1'b0;
        end else begin
            if (rspq_read) begin

                // If response queue is empty (either at start of transfer, or becomes empty),
                // we gate response queue output, and do not un-gate it until the end of transfer!
                // This means that CODES[NO_RESP] will be sent for whole rest of SPI transfer.
                if (rspq_ety) begin
                    gate_rspq_output <= 1'b1;
                end
            end
        end
    end

    // If we reached empty response queue and the point where we need to read from it, we must
    // forbid increment of response queue for the rest of SPI transfer.
    assign rspq_rptr_move = !gate_rspq_output;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Control of Queue clocks
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Used to un-gate clock from SCK to allow write into Request queue! The enable must be one
    // clock cycle later than spi_rx_write. spi_rx_write will write the byte to 32 bit buffer
    // register, thus actual write to memory must be one clock cycle later!
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            clk_reqq_write_en <= 1'b0;
        end else begin

            if (spi_rx_write && (rx_byte_cnt_q == 3)) begin
                clk_reqq_write_en <= 1'b1;
            end else begin
                clk_reqq_write_en <= 1'b0;
            end

        end
    end

    // Enable csn as Request queue write clock after we receive first byte!
    assign clk_reqq_write_csn_en = spi_rx_write;

    // Move pointer to next word after we transmit third byte (out of 4) of a memory word!
    // We need to do it in advance (before last byte), because we need to have new word
    // already available on Response queue output after 4th byte!
    assign clk_rspq_rptr_en = spi_tx_read & (tx_byte_cnt_q == 2);

    // Read pointer clock of Response Queue are composed of serial clock and rising edge of
    // csn. Rising edge of csn is used to move pointer further when last word of response
    // contains only one or two bytes!
    assign clk_rspq_rptr_csn_en_set = (tx_byte_cnt_q == 1) | (tx_byte_cnt_q == 2);

    assign clk_rspq_rptr_csn_en_clr = (tx_byte_cnt_q == 3);

    // Always when SPI slave wants to read data, then read it!
    // Read itself is non-destructive, and does not move read pointer!
    assign rspq_read = spi_tx_read;

endmodule