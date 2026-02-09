
/**************************************************************************************************
* CPU Subsystem - Timer
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cpuss_irq_ctrl import cpuss_pkg::*; (
    // Clocking and reset
    input  logic                                    clk_sys_peripherals,
    input  logic                                    rst,

    // Revision code trimming
    input  logic [3:0]                              irq_ctrl_rev_code,

    // AHB Slave port - To Interrupt controller
    input  logic                                    irq_ctrl_ahb_hsel,
    input  logic                                    irq_ctrl_ahb_hwrite,
    input  logic [2:0]                              irq_ctrl_ahb_hsize,
    input  logic [1:0]                              irq_ctrl_ahb_htrans,
    input  logic [C_CPUSS_IRQ_CTRL_ADDR_WIDTH-1:0]  irq_ctrl_ahb_haddr,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]            irq_ctrl_ahb_hwdata,
    input  logic                                    irq_ctrl_ahb_hready_in,
    output logic [C_CPUSS_BUS_WIDTH-1:0]            irq_ctrl_ahb_hrdata,
    output logic                                    irq_ctrl_ahb_hready,

    // Interrupt inputs from outside system
    input  logic [C_CPUSS_INT_CNT-1:0]              cpuss_int,

    // Interrupt inputs from Timers
    input  logic                                    irq_timer_1_ovrfl,
    input  logic                                    irq_timer_2_ovrfl,
    input  logic                                    irq_timer_1_thr,
    input  logic                                    irq_timer_2_thr,

    // Interrupt outputs
    output logic                                    irq_external,
    output logic [14:0]                             irq_fast,
    output logic                                    irq_timer,

    // Manufacturing Testability
    input  logic                                    scan_mode
);

    logic [4:0]          int_map[32];

    // Fast Interrupt internals
    logic [15:1][31:0]   irq_fast_connection;
    logic [15:1]         irq_fast_d;

    // External Interrupt internals
    logic [31:0]         irq_external_connection;
    logic                irq_external_d;

    // Gated clock
    logic               clk_sys_reg_map;
    logic               reg_map_clk_en;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map instance
    ///////////////////////////////////////////////////////////////////////////////////////////////
    irq_ctrl_pio irq_ctrl_pio_inst (
        .uclk                                   (clk_sys_peripherals),
        .gclk                                   (clk_sys_reg_map),
        .gclk_en                                (reg_map_clk_en),

        .reset                                  (rst),

        // Revision information
        .h2l_r_block_id_f_id_code_w             (C_CPUSS_IRQ_CTRL_ID_CODE),
        .h2l_r_block_id_f_rev_code_w            (irq_ctrl_rev_code),

        // Interrupt vectors
        .h2l_r_int_vect_1_f_int_vect_1_w        (cpuss_int),
        .h2l_r_int_vect_2_f_int_tim1_ovrfl_w    (irq_timer_1_ovrfl),
        .h2l_r_int_vect_2_f_int_tim1_thr_w      (irq_timer_1_thr),
        .h2l_r_int_vect_2_f_int_tim2_ovrfl_w    (irq_timer_2_ovrfl),
        .h2l_r_int_vect_2_f_int_tim2_thr_w      (irq_timer_2_thr),

        .ahb_hwdata                             (irq_ctrl_ahb_hwdata),
        .ahb_hsel                               (irq_ctrl_ahb_hsel),
        .ahb_hwrite                             (irq_ctrl_ahb_hwrite),
        .ahb_haddr                              (irq_ctrl_ahb_haddr[C_CPUSS_IRQ_CTRL_ADDR_WIDTH-1:2]),
        .ahb_hsize                              (irq_ctrl_ahb_hsize),
        .ahb_htrans                             (irq_ctrl_ahb_htrans),
        .ahb_hready_in                          (irq_ctrl_ahb_hready_in),

        .l2h_r_int_map_1_f_map_0_r              (int_map[0]),
        .l2h_r_int_map_1_f_map_1_r              (int_map[1]),
        .l2h_r_int_map_1_f_map_2_r              (int_map[2]),
        .l2h_r_int_map_1_f_map_3_r              (int_map[3]),
        .l2h_r_int_map_2_f_map_4_r              (int_map[4]),
        .l2h_r_int_map_2_f_map_5_r              (int_map[5]),
        .l2h_r_int_map_2_f_map_6_r              (int_map[6]),
        .l2h_r_int_map_2_f_map_7_r              (int_map[7]),
        .l2h_r_int_map_3_f_map_8_r              (int_map[8]),
        .l2h_r_int_map_3_f_map_9_r              (int_map[9]),
        .l2h_r_int_map_3_f_map_10_r             (int_map[10]),
        .l2h_r_int_map_3_f_map_11_r             (int_map[11]),
        .l2h_r_int_map_4_f_map_12_r             (int_map[12]),
        .l2h_r_int_map_4_f_map_13_r             (int_map[13]),
        .l2h_r_int_map_4_f_map_14_r             (int_map[14]),
        .l2h_r_int_map_4_f_map_15_r             (int_map[15]),
        .l2h_r_int_map_5_f_map_16_r             (int_map[16]),
        .l2h_r_int_map_5_f_map_17_r             (int_map[17]),
        .l2h_r_int_map_5_f_map_18_r             (int_map[18]),
        .l2h_r_int_map_5_f_map_19_r             (int_map[19]),
        .l2h_r_int_map_6_f_map_20_r             (int_map[20]),
        .l2h_r_int_map_6_f_map_21_r             (int_map[21]),
        .l2h_r_int_map_6_f_map_22_r             (int_map[22]),
        .l2h_r_int_map_6_f_map_23_r             (int_map[23]),
        .l2h_r_int_map_7_f_map_24_r             (int_map[24]),
        .l2h_r_int_map_7_f_map_25_r             (int_map[25]),
        .l2h_r_int_map_7_f_map_26_r             (int_map[26]),
        .l2h_r_int_map_7_f_map_27_r             (int_map[27]),
        .l2h_r_int_map_8_f_map_28_r             (int_map[28]),
        .l2h_r_int_map_8_f_map_29_r             (int_map[29]),
        .l2h_r_int_map_8_f_map_30_r             (int_map[30]),
        .l2h_r_int_map_8_f_map_31_r             (int_map[31]),
        .ahb_hready                             (irq_ctrl_ahb_hready),
        .ahb_hrdata                             (irq_ctrl_ahb_hrdata)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map clock gating
    ///////////////////////////////////////////////////////////////////////////////////////////////
    clk_gate_latch_and_dft #(
      .G_FPGA_TYPE("BYPASS")
    ) clk_gate_latch_and_dft_inst(
        .clk_in     (clk_sys_peripherals),
        .clk_en     (reg_map_clk_en),
        .tst_en     (scan_mode),

        .clk_out    (clk_sys_reg_map)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt connections to matrix
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Generate accross all input interrupts (i), and Fast Interrupts (j)
    genvar i,j;
    generate
        for (i=0; i<32; i++) begin : input_interrupts

            for (j=1; j<16; j++) begin : fast_interrupts

                // Gate Interrupt input if not connected
                always_comb
                begin
                    if (int_map[i] == j) begin
                        irq_fast_connection[j][i] = cpuss_int[i];
                    end else begin
                        irq_fast_connection[j][i] = 1'b0;
                    end
                end

            end

            // Gate Interrupt input if not connected
            always_comb
            begin
                if (int_map[i] == 5'h10) begin
                    irq_external_connection[i] = cpuss_int[i];
                end else begin
                    irq_external_connection[i] = 1'b0;
                end
            end

        end
    endgenerate;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // OR reduce each interrupt channel
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Generate accross all fast interrupts (k)
    genvar k;
    generate
        for (k=1; k<16; k++) begin : or_reduce_fast
            assign irq_fast_d[k] = |irq_fast_connection[k];
        end
    endgenerate

    assign irq_external_d = |irq_external_connection;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register on outputs to avoid timing issues
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_peripherals or posedge rst)
    begin
        if (rst) begin
            irq_fast <= '0;
            irq_external <= '0;
        end else begin
            irq_fast <= irq_fast_d;
            irq_external <= irq_external_d;
        end
    end

    // Connect Timer interrupt combinatorially! It is registered in Timer as Flag and brought
    // out only after single level of gating. Not timing critical. Plus, reduces latency from
    // Timer interrupt, therefore providing more accurate time measuremnt.
    assign irq_timer = irq_timer_1_ovrfl |
                       irq_timer_2_ovrfl |
                       irq_timer_1_thr |
                       irq_timer_2_thr;

endmodule