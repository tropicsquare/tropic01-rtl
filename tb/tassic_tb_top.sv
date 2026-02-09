/**************************************************************************************************
* TROPIC01 - Demonstrator Testbench
*
* For the license see LICENSE.txt file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_tb_top import tassic_tb_pkg::*; #(
        parameter string G_TEST_NAME               = ""
    );

    // IO Pads
    wire    pad1;
    wire    pad2;
    wire    pad3;
    wire    pad4;
    wire    pad5;
    wire    pad6;
    wire    pad7;
    wire    pad8;
    wire    pad9;
    wire    pad10;
    wire    pad11;
    wire    pad12;
    wire    pad13;

    wire    pad14_in;
    wire    pad15_in;
    wire    pad16_in;
    wire    pad17_in;

    wire    pad14_out;
    wire    pad15_out;
    wire    pad16_out;
    wire    pad17_out;

    wire    pad18;
    wire    pad19;
    wire    pad20;
    wire    pad21;
    wire    pad22;
    wire    pad23;
    wire    pad24;

    assign  pad9  = 1'b1;
    assign  pad10 = 1'b0;
    assign  pad11 = 1'bZ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // DUT
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    tassic_top #(
        // CPUSS Instruction ROM hex file path
        .G_CPUSS_ROM_CODE_PATH          (),

        // SPECT Constant ROM hex file path
        .G_SPECT_CONST_ROM_CODE_PATH    (`D_SPECT_CONST_ROM_CODE_PATH )
    ) dut (
        // digital ios
        .pad1       (pad1   ),
        .pad2       (pad2   ),
        .pad3       (pad3   ),
        .pad4       (pad4   ),
        .pad5       (pad5   ),
        .pad6       (pad6   ),
        .pad7       (pad7   ),
        .pad8       (pad8   ),
        //.pad9_vcc   (pad9   ),
        //.pad10_vss  (pad10  ),
        .pad11_tpm  (pad11      ),
        .pad12      (pad12      ),
        .pad13      (pad13      ),
        .pad14_in   (pad14_in   ),
        .pad15_in   (pad15_in   ),
        .pad16_in   (pad16_in   ),
        .pad17_in   (pad17_in   ),
        .pad14_out  (pad14_out  ),
        .pad15_out  (pad15_out  ),
        .pad16_out  (pad16_out  ),
        .pad17_out  (pad17_out  ),
        .pad18      (pad18  ),
        .pad19      (pad19  ),
        .pad20      (pad20  ),
        .pad21      (pad21  ),
        .pad22      (pad22  ),
        .pad23      (pad23  ),
        .pad24      (pad24  )
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Testbench logic
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // TPDI
    ///////////////////////////////////////////////////////////////////////////////////////////////

    tpdi_pins_t     tpdi;
    logic [31:0]    tpdi_rdata;

    assign pad12 = tpdi.rdy;
    assign pad13 = tpdi.clk;
    assign pad14_in = tpdi.d_i[3];
    assign pad15_in = tpdi.d_i[2];
    assign pad16_in = tpdi.d_i[1];
    assign pad17_in = tpdi.d_i[0];
    assign tpdi.d_o[3] = pad14_out;
    assign tpdi.d_o[2] = pad15_out;
    assign tpdi.d_o[1] = pad16_out;
    assign tpdi.d_o[0] = pad17_out;
    assign pad18 = tpdi.csn;

    initial begin
        tpdi.clk = 1'b0;
        tpdi.d_i = 4'b0000;
        tpdi.csn = 1'b1;
    end

    task automatic tpdi_drive_dio (
        input logic [3:0] dio
    );
        tpdi.clk = 1'b1;
        tpdi.d_i = dio;
        #(P_TPDI_CLK_PERIOD/2);
        tpdi.clk = 1'b0;
        #(P_TPDI_CLK_PERIOD/2);
    endtask;

    task automatic tpdi_read_dio (
        output logic [3:0] d_o
    );
        tpdi.clk = 1'b1;
        #(P_TPDI_CLK_PERIOD/2);
        d_o = tpdi.d_o;
        tpdi.clk = 1'b0;
        #(P_TPDI_CLK_PERIOD/2);

    endtask;

    // TPDI Write
    task automatic tpdi_write (
        input   logic [31:0]  address,
        input   logic [31:0]  wdata
    );
        tpdi.csn = 1'b0;
        #P_TPDI_CNS_OFFSET;

        // Command phase
        tpdi_drive_dio(P_TPDI_CMD_WRITE[7:4]);
        tpdi_drive_dio(P_TPDI_CMD_WRITE[3:0]);

        // Address phase
        for (int i = 7; i >= 0; i--) begin
            tpdi_drive_dio(address[4*i +: 4]);
        end

        // Dummy phase
        for (int i = 7; i >= 0; i--) begin
            tpdi_drive_dio(4'b0000);
        end

        // Data phase
        for (int i = 7; i >= 0; i--) begin
            tpdi_drive_dio(wdata[4*i +: 4]);
        end

        tpdi.d_i = 4'b0000;

        #P_TPDI_CNS_OFFSET;
        tpdi.csn = 1'b1;

        #100ns;
    endtask

    // TPDI Read
    task automatic tpdi_read (
        input   logic [31:0]  address,
        output  logic [31:0]  rdata
    );

        tpdi.csn = 1'b0;
        #P_TPDI_CNS_OFFSET;

        // Command phase
        tpdi_drive_dio(P_TPDI_CMD_READ[7:4]);
        tpdi_drive_dio(P_TPDI_CMD_READ[3:0]);

        // Address phase
        for (int i = 7; i >= 0; i--) begin
            tpdi_drive_dio(address[4*i +: 4]);
        end

        // Dummy phase
        for (int i = 7; i >= 0; i--) begin
            tpdi_drive_dio(4'b0000);
        end

        // Data phase
        for (int i = 7; i >= 0; i--) begin
            tpdi_read_dio(rdata[4*i +: 4]);
        end

        #P_TPDI_CNS_OFFSET;
        tpdi.csn = 1'b1;

        #100ns;
    endtask


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // SPI
    ///////////////////////////////////////////////////////////////////////////////////////////////

    spi_pins_t      spi;
    logic [7:0]     spi_miso_byte;
    logic [7:0]     spi_mosi_byte;

    assign pad3 = spi.sdi;
    assign spi.sdo = pad4;
    assign pad5 = spi.sck;
    assign pad6 = spi.csn;

    initial begin
        spi.sdi = 1'b0;
        spi.sck = 1'b0;
        spi.csn = 1'b1;
    end

    task automatic spi_byte_transaction (
        input   logic [7:0] wbyte,
        output  logic [7:0] rbyte
    );

        spi.csn = 1'b0;
        #(P_SPI_CSN_OFFSET-P_SPI_SDI_SETUP);

        for (int i = 7; i >= 0; i--) begin
            spi.sdi = wbyte[i];
            #P_SPI_SDI_SETUP;
            spi.sck = 1'b1;
            rbyte[i] = spi.sdo;
            #P_SPI_SDI_HOLD;
            spi.sdi = 1'b0;
            #(P_SPI_CLK_PERIOD/2 - P_SPI_SDI_HOLD);
            spi.sck = 1'b0;
            #(P_SPI_CLK_PERIOD/2 - P_SPI_SDI_SETUP);
        end

        #(P_SPI_CSN_OFFSET + P_SPI_SDI_SETUP);
        spi.csn = 1'b1;

        #100ns;
    endtask;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Main testbench control process
    ///////////////////////////////////////////////////////////////////////////////////////////////

    initial
    begin
        $display("                                       .@@@@@@          ");
        $display("                 @@@@@@             @@@@@@@@            ");
        $display("                  :@@@@@@@        @@@@@@@@              ");
        $display("                    #@@@@@@@    @@@@@@@@*               ");
        $display("                      @@@@@@@  @@@@@@@@                 ");
        $display("               #@@@@@@@@@@@@@@@@@@@@@                   ");
        $display("            @@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@          ");
        $display("          @@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@        ");
        $display("                           @@@@@@@@@                    ");
        $display("                          @@@@ =@@@@@@                  ");
        $display("                         .@@@@   @@@@@@@                ");
        $display("                         @@@@      @@@@@@               ");
        $display("                         @@@@        @@@@               ");
        $display("                        @@@@@          @@+              ");
        $display("                        @@@@#                           ");
        $display("                        @@@@@                           ");
        $display("                        @@@@@                           ");
        $display("               ======   @@@@@   ========.               ");
        $display("             ###*       @@@@@.         ###              ");
        $display("           ####         @@@@@@                          ");
        $display("                        @@@@@@@                         ");
        $display("                        *@@@@@@@           #####        ");
        $display("     -#####                                 #####*      ");
        $display("    ######                                   :#####=    ");
        $display("  #############             #########################   ");
        $display("##############              ########################### ");
        $display("");
        $display("########################################################");
        $display("Welcome to TROPIC01 demonstration test-bench.           ");
        $display("The purpose of this test-bench is to demonstrate        ");
        $display("functionality of TROPIC01 RTL.                          ");
        $display("########################################################");
        $display("Running test %s ...", G_TEST_NAME                        );
        $display("");

        $dumpfile("tassic_tb_top.fst");
        $dumpvars();

        /**
         * In this test, the TROPIC01 starts-up in "Virgin" life-cycle state
         * (as-if exiting wafer production) and remains in "Virgin" state.
         *
         * TPDI interface is accessible and HW does not boot RISCV CPU.
         *
         * You can try playing with it as you wish :)
         */
        if (G_TEST_NAME == "basic_test") begin
            // Wait 400 us to power up and unlock
            #400us;

            // Try to read life-cycle state from Security Center
            tpdi_read(P_SECCNTR_BASE_ADDR + 32'h0000_0008, tpdi_rdata);
            $display("Security Center STATUS[LCSTATE] = 0x%02h", tpdi_rdata[15:8]);

            if (tpdi_rdata[15:8] == 8'hAA) begin
                $display("TROPIC01 succeeded to power-up and is in virgin state.");
            end
            else begin
                $display("TROPIC01 failed to power-up or is in provisioned state.");
            end

        end else

        /**
         * In this test, TROPIC01 first start-up into "Virgin" life-cycle state.
         * Then FETCH_EN is set via TPDI.
         * After approx. 14 ms of simulation time, TROPIC01 bootloader performs
         * every necessary check and configuration. Due to missing Application FW
         * in the Flash in this stage, bootloader enters maintenance loop.
        */
        if (G_TEST_NAME == "fw_boot_test") begin
            // Wait 400 us to power up and unlock
            #400us;

            // Write fetch enable
            $display("Writing fetch enable via TPDI ...");
            tpdi_write(P_SOCCTRL_BASE_ADDR + 32'h0000_0030, 32'h0000_0005);

            // Periodically read chip status for 15 ms
            $display("Polling on CHIP_STATUS via SPI ...");
            $display("READY : ALARM : START");

            spi_byte_transaction(8'hAA, spi_miso_byte);
            $display("  %d   :   %d   :   %d", spi_miso_byte[0], spi_miso_byte[1], spi_miso_byte[2]);

            for (int i = 0; i < 15; i++) begin
                #1ms;
                spi_byte_transaction(8'hAA, spi_miso_byte);
                $display("  %d   :   %d   :   %d", spi_miso_byte[0], spi_miso_byte[1], spi_miso_byte[2]);
            end

            if (spi_miso_byte == 8'h05)
                $display("TROPIC01 successfully booted into maintenance loop.");
            else if (spi_miso_byte[1])
                $display("TROPIC01 failed to boot and is in alarm mode!");
            else
                $display("TROPIC01 is in unkown state");

        end else

        if (G_TEST_NAME == "block_id_test") begin
            // Wait 400 us to power up and unlock
            #400us;

            // Enable all clocks
            tpdi_write(P_SOCCTRL_BASE_ADDR + 32'h0000_000C, 32'hFFFF_FFFF);

            $display("Block     : BLOCK_ID : REV_CODE");
            $display("- - - - - - - - - - - - - - - -");
            // Read BLOCK_ID register from each HW block
            tpdi_read(P_CPUSS_BASE_ADDR + 32'h0100_0000, tpdi_rdata);
            $display("Irq Ctrl  : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_CPUSS_BASE_ADDR + 32'h0110_0000, tpdi_rdata);
            $display("Timer 1   : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_CPUSS_BASE_ADDR + 32'h0120_0000, tpdi_rdata);
            $display("Timer 2   : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_MACANDD_BASE_ADDR,  tpdi_rdata);
            $display("MACANDD   : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_SPECT_BASE_ADDR + 32'h0000_2000, tpdi_rdata);
            $display("SPECT     : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_CPB_BASE_ADDR,      tpdi_rdata);
            $display("CPB       : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_SCB_BASE_ADDR,      tpdi_rdata);
            $display("SCB       : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_FSS_BASE_ADDR + 32'h0008_0200, tpdi_rdata);
            $display("FSS       : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_OTP_BASE_ADDR + 32'h0000_2000,      tpdi_rdata);
            $display("OTP SS    : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_SS_BASE_ADDR,       tpdi_rdata);
            $display("SS        : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_SOCCTRL_BASE_ADDR,  tpdi_rdata);
            $display("SoC Ctrl  : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_MBIST_BASE_ADDR,    tpdi_rdata);
            $display("MBIST     : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_SECCNTR_BASE_ADDR,  tpdi_rdata);
            $display("Sec Cntr  : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_EDB_BASE_ADDR,      tpdi_rdata);
            $display("EDB       : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

            tpdi_read(P_KDB_BASE_ADDR,      tpdi_rdata);
            $display("KDB       : %04h     : %d", tpdi_rdata[15:0], tpdi_rdata[31:16]);

        end else

        /**
         * In this test, the TROPIC01 start-up in "Virgin" life-cycle state,
         * and following happends:
         *  1. TB Locks the device -> TROPIC01 moves to "Provisioned" state
         *  2. TB issues "Soft reset" -> TROPIC01 restarts to "Provisioned"
         *     state.
         *  3. HW boots the RISCV CPUs bootloader.
         *  4. Bootloader loads Application FW from TROPIC01 Flash Memory.
         *  5. TROPIC01 is ready to receive L2 / L3 communication on SPI.
         *
         * Note:
         *  Steps 1 and 2 are executed during TROPIC01 manufacturing, so
         *  your devices already come locked.

         if (G_TEST_NAME == "lock_and_boot_test") begin

        end else

        */

        begin
            $fatal($sformatf("Invalid test name: %s", G_TEST_NAME));
        end


        #100us;

        $display("");
        $display("########################################################");
        $finish(0);
    end

endmodule;