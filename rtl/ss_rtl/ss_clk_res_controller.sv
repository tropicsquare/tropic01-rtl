/**************************************************************************************************
* Serial subsystem - Clock and reset controller
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ss_clk_res_controller (
        // System level reset + clock
        input  logic rst,
        input  logic clk_sys,
        input  logic scan_mode,

        // SPI Interface
        input  logic csn,
        input  logic csn_delayed,
        input  logic sck,

        // Clock for SPI shift registers
        output logic clk_spi,
        output logic clk_sdo_oe,

        // Clock for setting new request flag
        output logic clk_nreq_flg,

        // Request queue write clock
        input  logic clk_reqq_write_en,
        input  logic clk_reqq_write_csn_en,
        output logic clk_reqq_write,

        // Response queue read clock
        input  logic clk_rspq_rptr_en,
        input  logic clk_rspq_rptr_csn_en_set,
        input  logic clk_rspq_rptr_csn_en_clr,
        output logic clk_rspq_rptr,

        // Serial sub-system reset
        output logic rst_spi,
        output logic rst_spi_delayed,

        // Control/Status signal (from/to register map)
        input  logic spi_ena
    );

    logic cs;
    logic sck_n;
    logic spi_clk_reg_sel;

    logic spi_ena_scan;
    logic csn_scan;

    // Clock for write to Request queue RAM and write pointer
    logic clk_reqq_write_gated;

    // Clock for Responde queue read pointer
    logic clk_rspq_rptr_gated;

    // Register for gating CSN contribution to clock
    logic csn_clk_reqq_en_q;
    logic csn_clk_rspq_en_q;

    logic csn_gated_reqq;
    logic csn_gated_rspq;

    logic csn_delayed_n;

    logic clk_reqq_write_unscanned;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPI clocks - Mux with System clocks in scan mode -> Single scan chain
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
        ) clk_mux_scan_clock_inst (
        .a      (sck),
        .b      (clk_sys),
        .sel    (scan_mode),

        .y      (clk_spi)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SDO output enable clocks
    //
    // We need to set sdo_oe ASAP as csn drops low. Because Master will sample first bit at
    // first rising edge already. Thus, SDO needs to be valid at that time. But, we can't clock
    // it directly by csn, because csn is used as reset of SDO_OE flop. Thus, we would have
    // reset recovery/removal issue. Thus, we clock it by delayed csn. If user keeeps TCSS, there
    // will be no timing violation.
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_inv clk_inv_inst (
        .a      (csn_delayed),
        .y      (csn_delayed_n)
    );

    clk_gate_or #(
        .G_FPGA_TYPE ("LOGIC")
    ) clk_sdo_oe_or_inst (
        .clk_in (clk_spi),
        .clk_en (csn_delayed_n),

        .clk_out(clk_sdo_oe)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Request queue write clocks. Consist of:
    //  1. Serial clock ungated after each 4th received byte.
    //  2. csn. Chip select rising edge creates additional edge to write the data into Request
    //          queue!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and #(
        .G_FPGA_TYPE ("LOGIC")
        ) clk_gate_latch_and_reqq_inst (
        .clk_in     (clk_spi),
        .clk_en     (clk_reqq_write_en),

        .clk_out    (clk_reqq_write_gated)
    );

    // Register for gating csn as clock. We use rising edge of csn to allow write to Request
    // queue memory and manipulate its pointers. Following must be guaranteed:
    //  1. Gate csn clocks when there is no transaction in progress. This avoids glitches on csn
    //     hampering the write pointer position!
    //  To solve it, we un-gate csn as requst queue clock after first received byte!
    always_ff @(posedge clk_spi or posedge csn_delayed)
    begin
        if (csn_delayed) begin
            csn_clk_reqq_en_q <= 1'b0;
        end else begin
            if (clk_reqq_write_csn_en) begin
                csn_clk_reqq_en_q <= 1'b1;
            end
        end
    end


    clk_gate_and #(
        .G_FPGA_TYPE ("LOGIC")
        ) clk_gate_and_reqq_clk_inst (
        .clk_in     (csn),
        .clk_en     (csn_clk_reqq_en_q),

        .clk_out    (csn_gated_reqq)
    );

    clk_gate_or #(
        .G_FPGA_TYPE ("LOGIC")
        ) clk_gate_or_reqq_write (
        .clk_in     (clk_reqq_write_gated),
        .clk_en     (!csn_gated_reqq),

        .clk_out    (clk_reqq_write_unscanned)
    );

    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
        ) clk_mux_reqq_write_scan_inst (
        .a      (clk_reqq_write_unscanned),
        .b      (clk_sys),
        .sel    (scan_mode),

        .y      (clk_reqq_write)
    );

    // Set New request flag by rising edge of chip-select when request queue was written!
    assign clk_nreq_flg = csn_gated_reqq;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Response queue read pointer clocks. Consist of:
    //  1. Serial clock ungated after each 3-rd transmitted byte. We must move pointer in advance!
    //  2. csn - Chip select creates additional edge to move read pointer if number of transmitted
    //           bytes of last word is 1 or 2!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and #(
        .G_FPGA_TYPE ("LOGIC")
        ) clk_gate_latch_and_rspq_inst (
        .clk_in     (clk_spi),
        .clk_en     (clk_rspq_rptr_en),

        .clk_out    (clk_rspq_rptr_gated)
    );

    // Register for gating csn as clock. We use rising edge of csn to manipulate read pointer
    // of Response queue. Following must be guaranteed:
    //  1. Gate csn clocks when there is no transaction in progress. This avoids glitches on csn
    //     hampering the write pointer position!
    //  2. Gate csn clocks after 3rd or 4th received byte within a word. In such case sck is
    //     ungated and creates clock edge which increments the read pointer! We shall not
    //     increment the pointer twice if e.g. there is transaction with exactly 4 bytes!
    always_ff @(negedge clk_spi or posedge csn_delayed)
    begin
        if (csn_delayed) begin
            csn_clk_rspq_en_q <= 1'b0;
        end else begin
            if (clk_rspq_rptr_csn_en_clr) begin
                csn_clk_rspq_en_q <= 1'b0;
            end else if (clk_rspq_rptr_csn_en_set) begin
                csn_clk_rspq_en_q <= 1'b1;
            end
        end
    end

    clk_gate_and #(
        .G_FPGA_TYPE ("LOGIC")
        ) clk_gate_and_rspq_clk_inst (
        .clk_in     (csn),
        .clk_en     (csn_clk_rspq_en_q),

        .clk_out    (csn_gated_rspq)
    );

    clk_gate_or #(
        .G_FPGA_TYPE ("LOGIC")
        ) clk_gate_or_rspq_rptr (
        .clk_in (clk_rspq_rptr_gated),
        .clk_en (!csn_gated_rspq),

        .clk_out(clk_rspq_rptr)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Reset - Merge chip select and enable bit
    //
    // Reset is combo logic, but assumed spi_ena should be stable when csn is low, therefore the
    // res_spi should be glitch free as csn is the only changing signal input to res_spi.
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Gate spi_ena in scan mode since it comes from flop which is toggling!
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
        ) clk_mux_spi_ena_scan_inst (
        .a      (spi_ena),
        .b      (1'b1),
        .sel    (scan_mode),

        .y      (spi_ena_scan)
    );

    // Gate chip select in scan mode!
    clk_mux #(
        .G_FPGA_TYPE ("BYPASS")
        ) clk_mux_csn_scan_inst (
        .a      (csn),
        .b      (1'b0),
        .sel    (scan_mode),

        .y      (csn_scan)
    );

    // Merge spi_ena, csn_scan and rst
    // spi_ena and csn_ena are gated in scan mode
    // rst is controlled by scan_rst on chip top level.
    //
    // Note: 'rst' is in sys_clk domain, invoked by POR, thus after power up
    //       it is expected there is no activity on sck when 'rst' is de-sserted.
    //       If 'rst' is asserted during operation of device (e.g. SoC controller
    //       has user-controllable reset of each peripheral), it is expected
    //       AHB master will release 'rst' when there is no transfer, and thus
    //       no recovery/removal issue will occur. This is similar as in case
    //       of spi_ena_scan, which is in sys_clk domain, but controlled by
    //       AHB master via reg.map. AHB master can check that no SPI transfer
    //       is in progress (STATUS[CSN]), and de-assert 'rst_spi' or assert
    //       'spi_ena_scan` only then!
    //       This RDC is intentionally left on integrating system to handle,
    //       because if we added reset synchronizer here, we would need two
    //       clock cycles (rather dummy byte) at start of each transfer to
    //       resync the reset value, which is un-necessary!
    always_comb
    begin
        if (spi_ena_scan == 1'b0 || csn_scan == 1'b1 || rst == 1'b1) begin
            rst_spi = 1'b1;
        end else begin
            rst_spi = 1'b0;
        end
    end

    assign rst_spi_delayed = csn_delayed;

endmodule