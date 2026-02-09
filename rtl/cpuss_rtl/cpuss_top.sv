/**************************************************************************************************
* CPU Subsystem - Top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cpuss_top import cpuss_pkg::*; #(
    // Path to hex file with ROM content
    parameter                               G_ROM_CODE_PATH         = ""
)(
    // Clock and Reset
    input  logic                            rst,
    input  logic                            clk_sys_cpu,            // Clock for CPU
    input  logic                            clk_sys_bus,            // Clock for Memory bus
    input  logic                            clk_sys_memories,       // Clock for CPU Memories
    input  logic                            clk_sys_peripherals,    // Clock for peripherals
    input  logic                            clk_sys,                // System clock (free-running)

    // TPDI - Test parallel data interface
    input  logic                            cpuss_tpdi_req,
    output logic                            cpuss_tpdi_gnt,
    output logic                            cpuss_tpdi_rvalid,
    input  logic                            cpuss_tpdi_we,
    input  logic [C_CPUSS_BYTE_CNT-1:0]     cpuss_tpdi_be,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]    cpuss_tpdi_addr,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]    cpuss_tpdi_wdata,
    output logic [C_CPUSS_BUS_WIDTH-1:0]    cpuss_tpdi_rdata,

    // AHB Master port to the rest of the system
    output logic                            ahb_hsel,
    output logic                            ahb_hwrite,
    output logic [2:0]                      ahb_hsize,
    output logic [1:0]                      ahb_htrans,
    output logic [C_CPUSS_BUS_WIDTH-1:0]    ahb_haddr,
    output logic [C_CPUSS_BUS_WIDTH-1:0]    ahb_hwdata,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]    ahb_hrdata,
    input  logic                            ahb_hready,

    // Interrupts
    input  logic [C_CPUSS_INT_CNT-1:0]      cpuss_int,

    // CPU control
    input  logic [3:0]                      cpuss_fetch_enable,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]    cpuss_boot_addr,
    output logic                            cpuss_alert_minor,
    output logic                            cpuss_alert_major_internal,
    output logic                            cpuss_alert_major_bus,
    // Revision code trimming
    input  logic [3:0]                      cpuss_irq_ctrl_rev_code,
    input  logic [3:0]                      cpuss_timers_rev_code[2],
    output logic                            cpuss_double_fault_seen,

`ifdef TS_MBIST
    // MBIST Interface
    input  logic [2:0]                              cpuss_mbist_en,
    input  logic [2:0]                              cpuss_mbist_clk,
    input  logic [2:0]                              cpuss_mbist_cs,
    input  logic                                    cpuss_mbist_write,
    input  logic [C_CPUSS_MBIST_ADDR_WIDTH-1:0]     cpuss_mbist_addr,
    input  logic [C_CPUSS_MBIST_WDATA_WIDTH-1:0]    cpuss_mbist_wdata,
    output logic [C_CPUSS_MBIST_RDATA_WIDTH-1:0]    cpuss_mbist_rdata,
`endif

    // DFT / Testability control
    input  logic                            cpuss_scan_mode     // Applicable on core clock gate, lockstep
                                                                // and Latch based register field.
);

    logic                                   fetch_enable;
    logic                                   rst_n;
    logic                                   rst_cpu_d;
    logic                                   rst_cpu_q;
    logic                                   rst_cpu_q_n;

    // CPU Instruction bus
    logic                                   cpu_instr_req;
    logic                                   cpu_instr_gnt;
    logic                                   cpu_instr_rvalid;
    logic [C_CPUSS_BUS_WIDTH-1:0]           cpu_instr_addr;
    logic [C_CPUSS_BUS_WIDTH-1:0]           cpu_instr_rdata;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     cpu_instr_rdata_intg;

    // CPU Data bus (CPU Output)
    logic                                   cpu_data_req;
    logic                                   cpu_data_gnt;
    logic                                   cpu_data_rvalid;
    logic                                   cpu_data_we;
    logic [C_CPUSS_BYTE_CNT-1:0]            cpu_data_be;
    logic [C_CPUSS_BUS_WIDTH-1:0]           cpu_data_addr;
    logic [C_CPUSS_BUS_WIDTH-1:0]           cpu_data_wdata;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     cpu_data_wdata_intg;
    logic [C_CPUSS_BUS_WIDTH-1:0]           cpu_data_rdata;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     cpu_data_rdata_intg;

    // CPU Data bus (Pipelined)
    logic                                   p_cpu_data_req;
    logic                                   p_cpu_data_gnt;
    logic                                   p_cpu_data_rvalid;
    logic                                   p_cpu_data_we;
    logic [C_CPUSS_BYTE_CNT-1:0]            p_cpu_data_be;
    logic [C_CPUSS_BUS_WIDTH-1:0]           p_cpu_data_addr;
    logic [C_CPUSS_BUS_WIDTH-1:0]           p_cpu_data_wdata;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     p_cpu_data_wdata_intg;
    logic [C_CPUSS_BUS_WIDTH-1:0]           p_cpu_data_rdata;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     p_cpu_data_rdata_intg;

    // CPU Interrupts
    logic                                   irq_timer;
    logic                                   irq_external;
    logic [14:0]                            irq_fast;

    // Instruction ROM Interface
    logic [C_CPUSS_IROM_ADDR_WIDTH-1:0]     instr_rom_address;
    logic                                   instr_rom_read;
    logic [C_CPUSS_BUS_WIDTH-1:0]           instr_rom_data_out;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     instr_rom_data_out_intg;

    // Instruction RAM Interface
    logic [C_CPUSS_BUS_WIDTH-1:0]           instr_ram_data_in;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     instr_ram_data_in_intg;
    logic [C_CPUSS_IRAM_ADDR_WIDTH-1:0]     instr_ram_address;
    logic                                   instr_ram_write;
    logic                                   instr_ram_read;
    logic [C_CPUSS_BYTE_CNT-1:0]            instr_ram_byte_enable;
    logic [C_CPUSS_BUS_WIDTH-1:0]           instr_ram_data_out;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     instr_ram_data_out_intg;

    // Data RAM interface
    logic [C_CPUSS_BUS_WIDTH-1:0]           data_ram_data_in;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     data_ram_data_in_intg;
    logic [C_CPUSS_DRAM_ADDR_WIDTH-1:0]     data_ram_address;
    logic                                   data_ram_write;
    logic                                   data_ram_read;
    logic [C_CPUSS_BYTE_CNT-1:0]            data_ram_byte_enable;
    logic [C_CPUSS_BUS_WIDTH-1:0]           data_ram_data_out;
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0]     data_ram_data_out_intg;

    // Main crossbar <-> Peripheral crossbar AHB
    logic                                   periph_ahb_hsel;
    logic                                   periph_ahb_hwrite;
    logic [2:0]                             periph_ahb_hsize;
    logic [1:0]                             periph_ahb_htrans;
    logic [C_CPUSS_BUS_WIDTH-1:0]           periph_ahb_haddr;
    logic [C_CPUSS_BUS_WIDTH-1:0]           periph_ahb_hwdata;
    logic [C_CPUSS_BUS_WIDTH-1:0]           periph_ahb_hrdata;
    logic [C_CPUSS_DATA_INTG_WIDTH +
           C_CPUSS_BUS_WIDTH-1:0]           periph_ahb_hrdata_intg;
    logic                                   periph_ahb_hready;

    // Peripheral crossbar <-> Timers AHB
    logic                                   timers_ahb_hsel[2];
    logic                                   timers_ahb_hwrite[2];
    logic [2:0]                             timers_ahb_hsize[2];
    logic [1:0]                             timers_ahb_htrans[2];
    logic [C_CPUSS_TIMER_ADDR_WIDTH-1:0]    timers_ahb_haddr[2];
    logic [C_CPUSS_BUS_WIDTH-1:0]           timers_ahb_hwdata[2];
    logic                                   timers_ahb_hready_in[2];
    logic [C_CPUSS_BUS_WIDTH-1:0]           timers_ahb_hrdata[2];
    logic                                   timers_ahb_hready[2];

    // Peripheral crossbar <-> Interrupt controller AHB
    logic                                   irq_ctrl_ahb_hsel;
    logic                                   irq_ctrl_ahb_hwrite;
    logic [2:0]                             irq_ctrl_ahb_hsize;
    logic [1:0]                             irq_ctrl_ahb_htrans;
    logic [C_CPUSS_IRQ_CTRL_ADDR_WIDTH-1:0] irq_ctrl_ahb_haddr;
    logic [C_CPUSS_BUS_WIDTH-1:0]           irq_ctrl_ahb_hwdata;
    logic                                   irq_ctrl_ahb_hready_in;
    logic [C_CPUSS_BUS_WIDTH-1:0]           irq_ctrl_ahb_hrdata;
    logic                                   irq_ctrl_ahb_hready;

    // TPDI ECC signal
    logic [C_CPUSS_DATA_INTG_WIDTH +
           C_CPUSS_BUS_WIDTH-1:0]           cpuss_tpdi_wdata_intg;

    // CPU allerts
    logic                            cpuss_alert_minor_local;
    logic                            cpuss_alert_major_internal_local;
    logic                            cpuss_alert_major_bus_local;

    // Others
    logic                            cpuss_double_fault_seen_local;

    assign rst_n = !rst;

    // If CPU has clock, it samples "boot_addr_i" even if "fetch_enable=0". Thus if clock
    // are turned on for CPU, it is impossible to further change "boot_addr_i" to set
    // correct boot address. Hold CPU core in reset while "fetch_enable" is low to force
    // refetching "boot_addr_i" by a CPU upon rising edge on "fetch_enable"

    assign rst_cpu_d = !fetch_enable;
    assign fetch_enable = (cpuss_fetch_enable == C_FETCH_ENABLED) ? 1'b1 : 1'b0;

    rst_reg #(
        .G_RST_VALUE(1'b1)
    ) rst_reg_fetch_en_inst (
        .rst        (rst),
        .clk        (clk_sys),

        .tst_en     (cpuss_scan_mode),

        .d          (rst_cpu_d),
        .q          (rst_cpu_q)
    );

    assign rst_cpu_q_n = !rst_cpu_q;

    // Calculate ECC bits for TPDI wdata, AHB wdata, Debug Memory wdata
    prim_secded_inv_39_32_enc prim_secded_inv_39_32_enc_ahb_ecc_inst(
        .data_i (periph_ahb_hrdata),
        .data_o (periph_ahb_hrdata_intg)
    );

    prim_secded_inv_39_32_enc prim_secded_inv_39_32_enc_tpdi_ecc_inst(
        .data_i (cpuss_tpdi_wdata),
        .data_o (cpuss_tpdi_wdata_intg)
    );

    // Register alerts and double_fault_seen before output
    always_ff @(posedge clk_sys_cpu or posedge rst)
    begin
        if (rst == 1'b1) begin
            cpuss_alert_minor          <= 1'b0;
            cpuss_alert_major_internal <= 1'b0;
            cpuss_alert_major_bus      <= 1'b0;
            cpuss_double_fault_seen    <= 1'b0;
        end else begin
            cpuss_alert_minor          <= cpuss_alert_minor_local;
            cpuss_alert_major_internal <= cpuss_alert_major_internal_local;
            cpuss_alert_major_bus      <= cpuss_alert_major_bus_local;
            cpuss_double_fault_seen    <= cpuss_double_fault_seen_local;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // CPU
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ibex_top #(
        .PMPEnable              (C_CPUSS_PMP_ENABLE),
        .PMPGranularity         (C_CPUSS_PMP_GRANULARITY),
        .PMPNumRegions          (C_CPUSS_PMP_NUM_REGIONS),
        .MHPMCounterNum         (C_CPUSS_MHPM_COUNTER_NUM),
        .MHPMCounterWidth       (C_CPUSS_MHPM_COUNTER_WIDTH),
        .RV32E                  (C_CPUSS_RV32E),
        .RV32M                  (C_CPUSS_RV32M),
        .RV32B                  (C_CPUSS_RV32B),
        .RegFile                (C_CPUSS_REG_FILE),
        .BranchTargetALU        (C_CPUSS_BRANCH_TARGET_ALU),
        .WritebackStage         (C_CPUSS_WRITE_BACK_STAGE),
        .ICache                 (C_CPUSS_ICACHE),
        .ICacheECC              (C_CPUSS_ICACHE_ECC),
        .BranchPredictor        (C_CPUSS_BRANCH_PREDICTOR),
        .DbgTriggerEn           (C_CPUSS_DBG_TRIGGER_EN),
        .DbgHwBreakNum          (C_CPUSS_DBG_HW_BREAK_NUM),
        .SecureIbex             (C_CPUSS_SECURE_IBEX),
        .RndCnstLfsrSeed        (C_CPUSS_RND_CNST_LFSR_SEED),
        .RndCnstLfsrPerm        (C_CPUSS_RND_CNST_LFSR_PERM),
        .DmHaltAddr             (C_CPUSS_DM_HALT_ADDR),
        .DmExceptionAddr        (C_CPUSS_DM_EXCEPTION_ADDR)
    ) cpu_inst (
        // Clock and Reset
        .clk_i                  (clk_sys_cpu),
        .rst_ni                 (rst_cpu_q_n),

        .test_en_i              (cpuss_scan_mode),                          // enable all clock gates for testing
        .ram_cfg_i              (prim_ram_1p_pkg::RAM_1P_CFG_DEFAULT),      // Unused, no cache in IBEX configured!

        .hart_id_i              (C_CPUSS_HART_ID),
        .boot_addr_i            (cpuss_boot_addr),

        // Instruction memory interface
        .instr_req_o            (cpu_instr_req),
        .instr_gnt_i            (cpu_instr_gnt),
        .instr_rvalid_i         (cpu_instr_rvalid),
        .instr_addr_o           (cpu_instr_addr),
        .instr_rdata_i          (cpu_instr_rdata),
        .instr_rdata_intg_i     (cpu_instr_rdata_intg),         // Inegrity checking - Has effect only with Secure Ibex config
        .instr_err_i            (1'b0),                         // Memory error check - Has effect only with Secure Ibex config

        // Data memory interface
        .data_req_o             (cpu_data_req),
        .data_gnt_i             (cpu_data_gnt),
        .data_rvalid_i          (cpu_data_rvalid),
        .data_we_o              (cpu_data_we),
        .data_be_o              (cpu_data_be),
        .data_addr_o            (cpu_data_addr),
        .data_wdata_o           (cpu_data_wdata),
        .data_wdata_intg_o      (cpu_data_wdata_intg),
        .data_rdata_i           (cpu_data_rdata),
        .data_rdata_intg_i      (cpu_data_rdata_intg),          // Inegrity checking - Has effect only with Secure Ibex config
        .data_err_i             (1'b0),                         // Memory error check - Has effect only with Secure Ibex config

        // Interrupt inputs
        .irq_software_i         (1'b0),
        .irq_timer_i            (irq_timer),
        .irq_external_i         (irq_external),
        .irq_fast_i             (irq_fast),
        .irq_nm_i               (1'b0),

        // Scrambling Interface
        // Scrambling Interface is only used when ICache and DCache Scrambing are enabled
        .scramble_key_valid_i   ('0),
        .scramble_key_i         ('0),
        .scramble_nonce_i       ('0),
        .scramble_req_o         (),

        // Debug Interface
        .debug_req_i            (1'b0),
        .crash_dump_o           (),
        .double_fault_seen_o    (cpuss_double_fault_seen_local),

        // CPU Control Signals
        .fetch_enable_i         (cpuss_fetch_enable),
        .alert_minor_o          (cpuss_alert_minor_local),
        .alert_major_internal_o (cpuss_alert_major_internal_local),
        .alert_major_bus_o      (cpuss_alert_major_bus_local),
        .core_sleep_o           (),
        // RVFI Interface -> Leave unconnected not to hamper CPUSS TOP
        // If TB wants to connect to it, use hierarchical references !
        // Signals explicitly stated to avoid Warnings by Lint.
`ifdef RVFI
        .rvfi_valid             (),
        .rvfi_order             (),
        .rvfi_insn              (),
        .rvfi_trap              (),
        .rvfi_halt              (),
        .rvfi_intr              (),
        .rvfi_mode              (),
        .rvfi_ixl               (),
        .rvfi_rs1_addr          (),
        .rvfi_rs2_addr          (),
        .rvfi_rs3_addr          (),
        .rvfi_rs1_rdata         (),
        .rvfi_rs2_rdata         (),
        .rvfi_rs3_rdata         (),
        .rvfi_rd_addr           (),
        .rvfi_rd_wdata          (),
        .rvfi_pc_rdata          (),
        .rvfi_pc_wdata          (),
        .rvfi_mem_addr          (),
        .rvfi_mem_rmask         (),
        .rvfi_mem_wmask         (),
        .rvfi_mem_rdata         (),
        .rvfi_mem_wdata         (),
        .rvfi_ext_mip           (),
        .rvfi_ext_nmi           (),
        .rvfi_ext_debug_req     (),
        .rvfi_ext_mcycle        (),
`endif

        // DFT bypass controls
        .scan_rst_ni        (1'b1)      // Applicable only when IBEX is configured with lockstep
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Pipeline on CPU data port
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_data_port_pipeline cpuss_data_port_pipeline_inst (

        // Clock and reset
        .clk_sys_bus            (clk_sys_bus),
        .rst                    (rst),

        // Input Data port interface
        .cpu_data_req           (cpu_data_req),
        .cpu_data_gnt           (cpu_data_gnt),
        .cpu_data_rvalid        (cpu_data_rvalid),
        .cpu_data_we            (cpu_data_we),
        .cpu_data_be            (cpu_data_be),
        .cpu_data_addr          (cpu_data_addr),
        .cpu_data_wdata         (cpu_data_wdata),
        .cpu_data_wdata_intg    (cpu_data_wdata_intg),
        .cpu_data_rdata         (cpu_data_rdata),
        .cpu_data_rdata_intg    (cpu_data_rdata_intg),

        // Output Data port interface
        .p_cpu_data_req         (p_cpu_data_req),
        .p_cpu_data_gnt         (p_cpu_data_gnt),
        .p_cpu_data_rvalid      (p_cpu_data_rvalid),
        .p_cpu_data_we          (p_cpu_data_we),
        .p_cpu_data_be          (p_cpu_data_be),
        .p_cpu_data_addr        (p_cpu_data_addr),
        .p_cpu_data_wdata       (p_cpu_data_wdata),
        .p_cpu_data_wdata_intg  (p_cpu_data_wdata_intg),
        .p_cpu_data_rdata       (p_cpu_data_rdata),
        .p_cpu_data_rdata_intg  (p_cpu_data_rdata_intg)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Crossbar
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_crossbar cpuss_crossbar_inst (

        // Clock and reset
        .clk_sys_bus            (clk_sys_bus),
        .rst                    (rst),

        // LSU Interface - CPU Data port interface
        .cpu_data_req           (p_cpu_data_req),
        .cpu_data_gnt           (p_cpu_data_gnt),
        .cpu_data_rvalid        (p_cpu_data_rvalid),
        .cpu_data_we            (p_cpu_data_we),
        .cpu_data_be            (p_cpu_data_be),
        .cpu_data_addr          (p_cpu_data_addr),
        .cpu_data_wdata         (p_cpu_data_wdata),
        .cpu_data_wdata_intg    (p_cpu_data_wdata_intg),
        .cpu_data_rdata         (p_cpu_data_rdata),
        .cpu_data_rdata_intg    (p_cpu_data_rdata_intg),

        // LSU Interface - CPU Instruction port interface
        .cpu_instr_req          (cpu_instr_req),
        .cpu_instr_gnt          (cpu_instr_gnt),
        .cpu_instr_rvalid       (cpu_instr_rvalid),
        .cpu_instr_addr         (cpu_instr_addr),
        .cpu_instr_rdata        (cpu_instr_rdata),
        .cpu_instr_rdata_intg   (cpu_instr_rdata_intg),

        // LSU Interface - TPDI Interface
        .tpdi_req               (cpuss_tpdi_req),
        .tpdi_gnt               (cpuss_tpdi_gnt),
        .tpdi_rvalid            (cpuss_tpdi_rvalid),
        .tpdi_we                (cpuss_tpdi_we),
        .tpdi_be                (cpuss_tpdi_be),
        .tpdi_addr              (cpuss_tpdi_addr),
        .tpdi_wdata             (cpuss_tpdi_wdata_intg[31:0]),
        .tpdi_wdata_intg        (cpuss_tpdi_wdata_intg[38:32]),
        .tpdi_rdata             (cpuss_tpdi_rdata),

        ///////////////////////////////////////////////////////////////////////////////////////////////
        // Master interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////////

        // Memory interface - Instruction ROM
        .instr_rom_address      (instr_rom_address),
        .instr_rom_read         (instr_rom_read),

        .instr_rom_data_out     (instr_rom_data_out),
        .instr_rom_data_out_intg(instr_rom_data_out_intg),

        // Memory interface - Instruction RAM
        .instr_ram_data_in      (instr_ram_data_in),
        .instr_ram_data_in_intg (instr_ram_data_in_intg),
        .instr_ram_address      (instr_ram_address),
        .instr_ram_write        (instr_ram_write),
        .instr_ram_read         (instr_ram_read),
        .instr_ram_byte_enable  (instr_ram_byte_enable),
        .instr_ram_data_out     (instr_ram_data_out),
        .instr_ram_data_out_intg(instr_ram_data_out_intg),

        // Memory interface - Data RAM
        .data_ram_data_in       (data_ram_data_in),
        .data_ram_data_in_intg  (data_ram_data_in_intg),
        .data_ram_address       (data_ram_address),
        .data_ram_write         (data_ram_write),
        .data_ram_read          (data_ram_read),
        .data_ram_byte_enable   (data_ram_byte_enable),
        .data_ram_data_out      (data_ram_data_out),
        .data_ram_data_out_intg (data_ram_data_out_intg),

        // AHB - Peripherals
        .periph_ahb_hsel        (periph_ahb_hsel),
        .periph_ahb_hwrite      (periph_ahb_hwrite),
        .periph_ahb_hsize       (periph_ahb_hsize),
        .periph_ahb_htrans      (periph_ahb_htrans),
        .periph_ahb_haddr       (periph_ahb_haddr),
        .periph_ahb_hwdata      (periph_ahb_hwdata),
        .periph_ahb_hrdata      (periph_ahb_hrdata_intg[31:0]),
        .periph_ahb_hrdata_intg (periph_ahb_hrdata_intg[38:32]),
        .periph_ahb_hready      (periph_ahb_hready)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Memories
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_memories #(
        .G_ROM_CODE_PATH        (G_ROM_CODE_PATH)
    ) cpuss_memories_inst(
        .clk_sys_memories       (clk_sys_memories),
        .scan_mode              (cpuss_scan_mode),
        .rst                    (rst),

        // Instruction ROM
        .instr_rom_address      (instr_rom_address),
        .instr_rom_read         (instr_rom_read),
        .instr_rom_data_out     (instr_rom_data_out),
        .instr_rom_data_out_intg(instr_rom_data_out_intg),

        // Instruction RAM
        .instr_ram_data_in      (instr_ram_data_in),
        .instr_ram_data_in_intg (instr_ram_data_in_intg),
        .instr_ram_address      (instr_ram_address),
        .instr_ram_write        (instr_ram_write),
        .instr_ram_read         (instr_ram_read),
        .instr_ram_byte_enable  (instr_ram_byte_enable),
        .instr_ram_data_out     (instr_ram_data_out),
        .instr_ram_data_out_intg(instr_ram_data_out_intg),

        // Data RAM
        .data_ram_data_in       (data_ram_data_in),
        .data_ram_data_in_intg  (data_ram_data_in_intg),
        .data_ram_address       (data_ram_address),
        .data_ram_write         (data_ram_write),
        .data_ram_read          (data_ram_read),
        .data_ram_byte_enable   (data_ram_byte_enable),
        .data_ram_data_out      (data_ram_data_out),
        .data_ram_data_out_intg (data_ram_data_out_intg)
`ifdef TS_MBIST
        ,
        // MBIST
        .mbist_en               (cpuss_mbist_en),
        .mbist_clk              (cpuss_mbist_clk),
        .mbist_cs               (cpuss_mbist_cs),
        .mbist_write            (cpuss_mbist_write),
        .mbist_addr             (cpuss_mbist_addr),
        .mbist_wdata            (cpuss_mbist_wdata),
        .mbist_rdata            (cpuss_mbist_rdata)
`endif
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Peripheral crossbar
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_periph_crossbar cpuss_periph_crossbar_inst (

        // Clocking and reset
        .clk_sys_bus            (clk_sys_bus),
        .rst                    (rst),

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Slave interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////

        // AHB Slave port - From main crossbar
        .periph_ahb_hsel        (periph_ahb_hsel),
        .periph_ahb_hwrite      (periph_ahb_hwrite),
        .periph_ahb_hsize       (periph_ahb_hsize),
        .periph_ahb_htrans      (periph_ahb_htrans),
        .periph_ahb_haddr       (periph_ahb_haddr),
        .periph_ahb_hwdata      (periph_ahb_hwdata),
        .periph_ahb_hrdata      (periph_ahb_hrdata),
        .periph_ahb_hready      (periph_ahb_hready),

        ///////////////////////////////////////////////////////////////////////////////////////////////
        // Master interfaces
        ///////////////////////////////////////////////////////////////////////////////////////////////

        // AHB Master port - To Timer 1
        .timer_1_ahb_hsel       (timers_ahb_hsel[0]),
        .timer_1_ahb_haddr      (timers_ahb_haddr[0]),
        .timer_1_ahb_hwrite     (timers_ahb_hwrite[0]),
        .timer_1_ahb_hsize      (timers_ahb_hsize[0]),
        .timer_1_ahb_htrans     (timers_ahb_htrans[0]),
        .timer_1_ahb_hwdata     (timers_ahb_hwdata[0]),
        .timer_1_ahb_hrdata     (timers_ahb_hrdata[0]),
        .timer_1_ahb_hready_in  (timers_ahb_hready_in[0]),
        .timer_1_ahb_hready     (timers_ahb_hready[0]),

        // AHB Master port - To Timer 2
        .timer_2_ahb_hsel       (timers_ahb_hsel[1]),
        .timer_2_ahb_haddr      (timers_ahb_haddr[1]),
        .timer_2_ahb_hwrite     (timers_ahb_hwrite[1]),
        .timer_2_ahb_hsize      (timers_ahb_hsize[1]),
        .timer_2_ahb_htrans     (timers_ahb_htrans[1]),
        .timer_2_ahb_hwdata     (timers_ahb_hwdata[1]),
        .timer_2_ahb_hrdata     (timers_ahb_hrdata[1]),
        .timer_2_ahb_hready_in  (timers_ahb_hready_in[1]),
        .timer_2_ahb_hready     (timers_ahb_hready[1]),

        // AHB Master port - To Interrupt controller
        .irq_ctrl_ahb_hsel      (irq_ctrl_ahb_hsel),
        .irq_ctrl_ahb_hwrite    (irq_ctrl_ahb_hwrite),
        .irq_ctrl_ahb_hsize     (irq_ctrl_ahb_hsize),
        .irq_ctrl_ahb_htrans    (irq_ctrl_ahb_htrans),
        .irq_ctrl_ahb_haddr     (irq_ctrl_ahb_haddr),
        .irq_ctrl_ahb_hwdata    (irq_ctrl_ahb_hwdata),
        .irq_ctrl_ahb_hrdata    (irq_ctrl_ahb_hrdata),
        .irq_ctrl_ahb_hready    (irq_ctrl_ahb_hready),
        .irq_ctrl_ahb_hready_in (irq_ctrl_ahb_hready_in),

        // AHB Master port - To rest of the system
        .ahb_hsel               (ahb_hsel),
        .ahb_hwrite             (ahb_hwrite),
        .ahb_hsize              (ahb_hsize),
        .ahb_htrans             (ahb_htrans),
        .ahb_haddr              (ahb_haddr),
        .ahb_hwdata             (ahb_hwdata),
        .ahb_hrdata             (ahb_hrdata),
        .ahb_hready             (ahb_hready),

        .ahb_hready_in          ()
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Peripherals
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_peripherals cpuss_peripherals_inst (

        // Clocking and reset
        .clk_sys_peripherals    (clk_sys_peripherals),
        .rst                    (rst),

        // Trimming
        .irq_ctrl_rev_code      (cpuss_irq_ctrl_rev_code),
        .timers_rev_code        (cpuss_timers_rev_code),

        // AHB Slave port - Interrupt controller
        .timers_ahb_hsel        (timers_ahb_hsel),
        .timers_ahb_hwrite      (timers_ahb_hwrite),
        .timers_ahb_hsize       (timers_ahb_hsize),
        .timers_ahb_htrans      (timers_ahb_htrans),
        .timers_ahb_haddr       (timers_ahb_haddr),
        .timers_ahb_hwdata      (timers_ahb_hwdata),
        .timers_ahb_hready_in   (timers_ahb_hready_in),
        .timers_ahb_hrdata      (timers_ahb_hrdata),
        .timers_ahb_hready      (timers_ahb_hready),

        // AHB Slave port - To Interrupt controller
        .irq_ctrl_ahb_hsel      (irq_ctrl_ahb_hsel),
        .irq_ctrl_ahb_hwrite    (irq_ctrl_ahb_hwrite),
        .irq_ctrl_ahb_hsize     (irq_ctrl_ahb_hsize),
        .irq_ctrl_ahb_htrans    (irq_ctrl_ahb_htrans),
        .irq_ctrl_ahb_haddr     (irq_ctrl_ahb_haddr),
        .irq_ctrl_ahb_hwdata    (irq_ctrl_ahb_hwdata),
        .irq_ctrl_ahb_hready_in (irq_ctrl_ahb_hready_in),
        .irq_ctrl_ahb_hrdata    (irq_ctrl_ahb_hrdata),
        .irq_ctrl_ahb_hready    (irq_ctrl_ahb_hready),

        // Interrupt input from rest of the system
        .cpuss_int              (cpuss_int),

        // Interrupt outputs to CPU
        .irq_timer              (irq_timer),
        .irq_external           (irq_external),
        .irq_fast               (irq_fast),

        .scan_mode              (cpuss_scan_mode)
    );

endmodule
