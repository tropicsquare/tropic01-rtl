/**************************************************************************************************
* Serial subsystem - SPI Slave
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ss_spi_slave (
        // Clock and reset inputs
        input  logic        clk_spi,
        input  logic        clk_sdo_oe,
        input  logic        rst_spi,

        // SPI Interface
        input  logic        csn,
        input  logic        sdi,
        output logic        sdo,
        output logic        sdo_oe,

        // Interface to/from Qeue handler
        output logic [7:0]  spi_rx_data,
        output logic        spi_rx_write,
        input  logic [7:0]  spi_tx_data,
        output logic        spi_tx_read,
        output logic        first_byte,
        output logic        first_bit,

        // Control/Status signal (from/to register map)
        input  logic        spi_ena,
        input  logic        spi_fdpxen,
        input  logic        spi_fbstat,
        input  logic [7:0]  spi_get_resp
    );

    logic       get_resp_match;
    logic       last_bit;
    logic       reading_bytes;
    logic       writing_bytes;
    logic       tx_shift_preload;

    // Shift registers
    logic [7:0] rx_shift_reg;
    logic [7:0] tx_shift_reg;

    logic       rx_shift_en;
    logic       tx_shift_en;
    logic       tx_shift_en_delayed;

    // Bit counter
    logic [2:0] bit_cnt_q;
    logic [2:0] bit_cnt_d;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // RX shift register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            rx_shift_reg <= 8'h00;
        end else if (rx_shift_en) begin
            // Shifting in on position 0, after a byte, first bit is on bit 7
            rx_shift_reg <= {rx_shift_reg[6:0], sdi};
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // TX shift register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(negedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            tx_shift_en_delayed <= 1'b0;
            tx_shift_reg <= 8'h00;
        end else begin

            if ((first_bit & spi_fbstat) || (tx_shift_preload & tx_shift_en)) begin
                tx_shift_reg <= spi_tx_data;

            end else if (tx_shift_en_delayed) begin
                // Rotational shift, bit 7 is the output, first output bit.
                tx_shift_reg <= {tx_shift_reg[6:0], tx_shift_reg[7]};

            // Assign explicitly to avoid un-intended inferred clock gating here!
            end else begin
                tx_shift_reg <= tx_shift_reg;
            end

            // We must resample the tx_shift_en by falling edge to delay it by
            // additional half clock cycle. Otherwise, we will shift first bit out
            // already during last cycle of previous byte!!
            tx_shift_en_delayed <= tx_shift_en;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bit counter
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            bit_cnt_q <= 3'b000;
        end else begin
            // Rotating counter, overflows with each byte
            bit_cnt_q <= bit_cnt_d;
        end
    end

    assign bit_cnt_d = bit_cnt_q + 1;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Last bit(s) (within byte) indication
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            last_bit <= 1'b0;
        end else begin
            // Set when counter is 6, so that it is high on last bit
            if (bit_cnt_q == 6) begin
                last_bit <= 1'b1;
            end else begin
                last_bit <= 1'b0;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Indication of first byte of a transfer
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            first_byte <= 1'b1;
        end else begin
            if (last_bit) begin
                first_byte <= 1'b0;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Indication of first bit of a transfer
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(negedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            first_bit <= 1'b1;
        end else begin
            first_bit <= 1'b0;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Detection of type of transfer
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign get_resp_match = (spi_get_resp == spi_rx_data) ? 1'b1 : 1'b0;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPI TX/RX Shift register control
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            tx_shift_en <= 1'b0;
            rx_shift_en <= 1'b1;
        end else begin

            // Enable shifting out in following cases:
            //     1. End of first byte and we are: A - Full duplex, B - Transmitting response
            //     2. First bit of first byte when status byte shall be transmitted during first
            //        byte -> But then need to clear at the end of first byte if it is not case 1!
            if (first_byte) begin
                if (last_bit) begin
                    if (get_resp_match || spi_fdpxen) begin
                        tx_shift_en <= 1'b1;
                    end else if (spi_fbstat) begin
                        tx_shift_en <= 1'b0;
                    end
                end else begin
                    if (spi_fbstat) begin
                        tx_shift_en <= 1'b1;
                    end
                end
            end

            if (first_byte && last_bit && get_resp_match && !spi_fdpxen) begin
                rx_shift_en <= 1'b0;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPI Output enable control
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(negedge clk_sdo_oe or posedge rst_spi)
    begin
        if (rst_spi) begin
            sdo_oe <= 1'b0;
        end else begin
            if (first_byte) begin
                if (spi_fbstat) begin
                    sdo_oe <= 1'b1;
                end
            end else begin
                sdo_oe <= tx_shift_en;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Type of transfer control
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            reading_bytes <= 1'b0;
            writing_bytes <= 1'b0;
        end else begin
            if (first_byte && last_bit && (!get_resp_match || spi_fdpxen)) begin
                writing_bytes <= 1'b1;
            end

            if (first_byte && last_bit && (get_resp_match || spi_fdpxen)) begin
                reading_bytes <= 1'b1;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPI write - Data on RX propagated to Queue handler
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        if (last_bit) begin
            if (spi_fdpxen) begin
                // In full duplex always store the first byte!
                // Note: No need to check first byte! Always true in full duplex mode!
                spi_rx_write = 1'b1;

            end else begin

                // In half duplex store the first byte only if it is not response
                if ((first_byte && !get_resp_match) || writing_bytes) begin
                    spi_rx_write = 1'b1;
                end else begin
                    spi_rx_write = 1'b0;
                end
            end

        end else begin
            spi_rx_write = 1'b0;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPI read - Data to TX fetched from Queue handler
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        // We always attempt to read from response qeue one bit before the end of a byte!
        // If this is a first byte on SPI, it is a non-destructive read and response qeue read
        // pointer stays!
        if (last_bit) begin

            // On first byte we read when:
            //  1. We are in full-duplex mode. This means that we always read!
            //  2. First byte is matching GET_RESP byte.
            if (first_byte) begin
                if (spi_fdpxen | ((!spi_fdpxen) & get_resp_match)) begin
                    spi_tx_read = 1'b1;
                end else begin
                    spi_tx_read = 1'b0;
                end

            // On further bytes, we read if we figured out in first byte that we are reading
            end else if (reading_bytes) begin
                spi_tx_read = 1'b1;

            // Otherwise don't read
            end else begin
                spi_tx_read = 1'b0;
            end;
        end else begin
            spi_tx_read = 1'b0;
        end
    end

    // Preload shift register one clock cycle after read of data. Data are read with one clock
    // cycle latency!
    always_ff @(posedge clk_spi or posedge rst_spi)
    begin
        if (rst_spi) begin
            tx_shift_preload <= 1'b0;
        end else begin
            tx_shift_preload <= spi_tx_read;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Outputs assignments
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Write data can't be registered because we don't have more clock edges to write them to the
    // memory! So we must take the last bit directly from sdi!
    assign spi_rx_data = {rx_shift_reg[6:0], sdi};

    assign sdo = tx_shift_reg[7];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////

// synthesis translate_off
// synthesis translate_on

endmodule