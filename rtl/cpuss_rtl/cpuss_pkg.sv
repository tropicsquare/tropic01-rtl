/**************************************************************************************************
* CPU Subsystem - Configuration package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package cpuss_pkg;

    import ibex_pkg::*;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // CPU configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////

    localparam bit          C_CPUSS_PMP_ENABLE           = 1'b0;
    localparam int unsigned C_CPUSS_PMP_GRANULARITY      = 0;
    localparam int unsigned C_CPUSS_PMP_NUM_REGIONS      = 4;

    localparam int unsigned C_CPUSS_MHPM_COUNTER_NUM     = 0;
    localparam int unsigned C_CPUSS_MHPM_COUNTER_WIDTH   = 40;

    localparam bit          C_CPUSS_RV32E                = 1'b0;
    localparam rv32m_e      C_CPUSS_RV32M                = RV32MSlow;
    localparam rv32b_e      C_CPUSS_RV32B                = RV32BNone;

    localparam regfile_e    C_CPUSS_REG_FILE             = RegFileFF;
    localparam bit          C_CPUSS_BRANCH_TARGET_ALU    = 1'b0;
    localparam bit          C_CPUSS_WRITE_BACK_STAGE     = 1'b0;

    localparam bit          C_CPUSS_ICACHE               = 1'b0;
    localparam bit          C_CPUSS_ICACHE_ECC           = 1'b0;
    localparam bit          C_CPUSS_BRANCH_PREDICTOR     = 1'b0;
    localparam bit          C_CPUSS_DBG_TRIGGER_EN       = 1'b0;
    localparam int unsigned C_CPUSS_DBG_HW_BREAK_NUM     = 1;
    localparam bit          C_CPUSS_SECURE_IBEX          = 1'b1;
    localparam lfsr_seed_t  C_CPUSS_RND_CNST_LFSR_SEED   = RndCnstLfsrSeedDefault;
    localparam lfsr_perm_t  C_CPUSS_RND_CNST_LFSR_PERM   = RndCnstLfsrPermDefault;
    localparam int unsigned C_CPUSS_DM_HALT_ADDR         = 32'h00F00800;
    localparam int unsigned C_CPUSS_DM_EXCEPTION_ADDR    = 32'h00F00808;

    localparam logic[31:0]  C_CPUSS_HART_ID              = 32'h00000000;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Memory configuration
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Note: Address widths to each RAM take into acccount also 2 LSBs, which do NOT drive
    //       anything in the memory since memories are word addressed! However, to ease debug
    //       in the simulation, we keep these two bits to keep adress signals unshifted!

    localparam int unsigned C_CPUSS_BUS_WIDTH           = 32;
    localparam int unsigned C_CPUSS_DATA_INTG_WIDTH     = 7;
    localparam int unsigned C_CPUSS_BUS_WITH_INTG_WIDTH = C_CPUSS_BUS_WIDTH + C_CPUSS_DATA_INTG_WIDTH;
    localparam int unsigned C_CPUSS_BYTE_CNT            = 4;

    localparam int unsigned C_CPUSS_DRAM_DEPTH          = 4096;
    localparam int unsigned C_CPUSS_DRAM_ADDR_WIDTH     = 12 + 2;

    localparam int unsigned C_CPUSS_IRAM_DEPTH          = 6144;
    localparam int unsigned C_CPUSS_IRAM_ADDR_WIDTH     = 13 + 2;

    localparam int unsigned C_CPUSS_IROM_DEPTH          = 4096;
    localparam int unsigned C_CPUSS_IROM_ADDR_WIDTH     = 12 + 2;

    localparam int unsigned C_CPUSS_MBIST_ADDR_WIDTH    = 13;
    localparam int unsigned C_CPUSS_MBIST_WDATA_WIDTH   = 40;
    localparam int unsigned C_CPUSS_MBIST_RDATA_WIDTH   = 40 + 40 + 39;
    localparam int unsigned C_CPUSS_MBIST_DRAM_I        = 0;
    localparam int unsigned C_CPUSS_MBIST_IRAM_I        = 40;
    localparam int unsigned C_CPUSS_MBIST_IROM_I        = 80;

    const     logic        C_CPUSS_DVSE                 = 1'b0;
    const     logic[3:0]   C_CPUSS_DVS_ROM              = 4'b1000;
    const     logic[2:0]   C_CPUSS_DVS_RAM              = 3'b100;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Memory map + Crossbar stuff
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // This includes: 3 memories
    // AHB is excluded from this count, since it can stall on the bus, therefore
    // it is implemented separate (not a "simple" master)!
    localparam unsigned C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT = 3;

    // This includes: Instruction, Data, TPDI
    localparam unsigned C_CPUSSS_CROSSBAR_SLAVE_CNT = 3;

    // Address ranges - Start of area
    localparam logic[31:0] C_CPUSS_MEM_ADDR_LOW[C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT] =
        {
            32'h00000000,   // IROM
            32'h00100000,   // IRAM
            32'h00200000    // DRAM
        };

    // Address ranges - End of area
    localparam logic[31:0] C_CPUSS_MEM_ADDR_HIGH[C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT] =
        {
            32'h00003FFF,   // IROM
            32'h00105FFF,   // IRAM
            32'h00203FFF    // DRAM
        };

    // AHB region - Includes peripherals and whole system
    localparam logic[31:0] C_CPUSS_AHB_ADDR_LOW             = 32'h01000000;
    localparam logic[31:0] C_CPUSS_AHB_ADDR_HIGH            = 32'hFFFFFFFF;

    // Interrupt controller addresses
    localparam logic[31:0] C_CPUSS_IRQ_CTRL_ADDR_LOW        = 32'h01000000;
    localparam logic[31:0] C_CPUSS_IRQ_CTRL_ADDR_HIGH       = 32'h0100003C;
    localparam int         C_CPUSS_IRQ_CTRL_ADDR_WIDTH      = 6;      // For up to 16 registers

    localparam logic[31:0] C_CPUSS_TIMER_1_ADDR_LOW         = 32'h01100000;
    localparam logic[31:0] C_CPUSS_TIMER_1_ADDR_HIGH        = 32'h01100018;

    localparam logic[31:0] C_CPUSS_TIMER_2_ADDR_LOW         = 32'h01200000;
    localparam logic[31:0] C_CPUSS_TIMER_2_ADDR_HIGH        = 32'h01200018;

    localparam int         C_CPUSS_TIMER_ADDR_WIDTH         = 5;      // For up to 8 registers, common for both timers

    localparam logic[31:0] C_CPUSS_EXTERNAL_AHB_ADDR_LOW    = 32'h02000000;
    localparam logic[31:0] C_CPUSS_EXTERNAL_AHB_ADDR_HIGH   = 32'hFFFFFFFF;
    localparam int         C_CPUSS_EXTERNAL_AHB_ADDR_WIDTH  = C_CPUSS_BUS_WIDTH;      // Pass everything

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Peripherals details
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Number or input interrupts
    localparam int          C_CPUSS_INT_CNT                 = 32;

    // Identifiers of Timer and Interrupt controller
    const logic [15:0] C_CPUSS_IRQ_CTRL_ID_CODE             = 16'h0001;
    const logic [15:0] C_CPUSS_TIMER_ID_CODE                = 16'h0002;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Fetch enable signal values
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam logic[31:0] C_FETCH_ENABLED                  = 4'b0101;
    localparam logic[31:0] C_FETCH_DISABLED                 = 4'b1010;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // ECC
    ///////////////////////////////////////////////////////////////////////////////////////////////
    localparam logic [6:0] C_ECC_ZERO_DATA                  = 7'h2a;

endpackage
