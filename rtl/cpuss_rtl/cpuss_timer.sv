/**************************************************************************************************
* CPU Subsystem - Timer
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cpuss_timer import cpuss_pkg::*; (

    // Clocking and reset
    input  logic                                clk_sys_peripherals,
    input  logic                                rst,

    // Revision code trimming
    input  logic [3:0]                          timer_rev_code,

    // AHB Slave port - Interrupt controller
    input  logic                                timer_ahb_hsel,
    input  logic                                timer_ahb_hwrite,
    input  logic [2:0]                          timer_ahb_hsize,
    input  logic [1:0]                          timer_ahb_htrans,
    input  logic [C_CPUSS_TIMER_ADDR_WIDTH-1:0] timer_ahb_haddr,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        timer_ahb_hwdata,
    input  logic                                timer_ahb_hready_in,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        timer_ahb_hrdata,
    output logic                                timer_ahb_hready,

    // Interrupt outputs to Interrupt controller
    output logic                                irq_timer_ovrfl,
    output logic                                irq_timer_th,

    // Scan mode
    input  logic                                scan_mode
);

    // Interrupt manipulation
    logic               ovrfl_int_set;
    logic               th_int_set;

    // M_TIME register
    logic [31:0]        timer_d;
    logic [31:0]        timer_q;

    logic               prescaler_rst_d;
    logic               prescaler_rst_q;

    logic [31:0]        m_time_wdata;
    logic               m_time_we;

    // CONFIG register
    logic               config_en;
    logic               config_thrst;

    // STATUS register
    logic               status_ovrfl;
    logic               status_th;

    // INT_EN
    logic               int_en_ovrfl;
    logic               int_en_th;

    // THRESHOLD register
    logic [31:0]        threshold;

    // PRESCALER register
    logic [15:0]        prescaler;

    logic [15:0]        prescaler_cnt_d;
    logic [15:0]        prescaler_cnt_q;
    logic               prescaler_tick;

    logic               reset_by_thrst;

    // Gated clock
    logic               clk_sys_reg_map;
    logic               reg_map_clk_en;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register map instance
    ///////////////////////////////////////////////////////////////////////////////////////////////
    timer_pio timer_pio_inst(
        .uclk                                   (clk_sys_peripherals),
        .gclk                                   (clk_sys_reg_map),
        .gclk_en                                (reg_map_clk_en),

        .reset                                  (rst),

        .h2l_r_block_id_f_id_code_w             (C_CPUSS_TIMER_ID_CODE),
        .h2l_r_block_id_f_rev_code_w            (timer_rev_code),
        .h2l_r_status_f_time_cmp_int_hwset      (th_int_set),
        .h2l_r_status_f_ovrfl_int_hwset         (ovrfl_int_set),

        .h2d_r_m_time_r                         (timer_q),
        .r_m_time_hready                        (1'b1), // M_TIME register is always ready

        .ahb_hwdata                             (timer_ahb_hwdata),
        .ahb_hsel                               (timer_ahb_hsel),
        .ahb_hwrite                             (timer_ahb_hwrite),
        .ahb_haddr                              (timer_ahb_haddr[C_CPUSS_TIMER_ADDR_WIDTH-1:2]),
        .ahb_hsize                              (timer_ahb_hsize),
        .ahb_htrans                             (timer_ahb_htrans),
        .ahb_hready_in                          (timer_ahb_hready_in),

        .l2h_r_config_f_en_r                    (config_en),
        .l2h_r_config_f_thrst_r                 (config_thrst),
        .l2h_r_status_f_time_cmp_int_r          (status_th),
        .l2h_r_status_f_ovrfl_int_r             (status_ovrfl),
        .l2h_r_int_en_f_time_cmp_int_en_r       (int_en_th),
        .l2h_r_int_en_f_ovrfl_int_en_r          (int_en_ovrfl),
        .l2h_r_m_time_cmp_f_m_time_cmp_val_r    (threshold),
        .l2h_r_prescaler_f_prescaler_r          (prescaler),
        .d2h_r_m_time_w                         (m_time_wdata),
        .d2h_r_m_time_we                        (m_time_we),
        .d2h_r_m_time_re                        (),

        .ahb_hready                             (timer_ahb_hready),
        .ahb_hrdata                             (timer_ahb_hrdata)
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
    // Timer implementation
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Prescaler reset - Keep in reset when disabled, reset when threshold is reached in CONFIG[THRST]

    assign reset_by_thrst = (th_int_set & config_thrst);

    always_comb
    begin
        if (reset_by_thrst || (!config_en)) begin
            prescaler_rst_d <= 1'b1;
        end else begin
            prescaler_rst_d <= 1'b0;
        end
    end

    rst_reg #(
        .G_RST_VALUE(1'b1)
    ) rst_reg_inst (
        .rst        (rst),
        .clk        (clk_sys_peripherals),

        .tst_en     (scan_mode),

        .d          (prescaler_rst_d),
        .q          (prescaler_rst_q)
    );

    // Decode prescaler tick - Increment Tiemr when prescaler counter reaches PRESCALER value
    always_comb
    begin
        if (prescaler_cnt_q >= prescaler) begin
            prescaler_cnt_d = '0;
            prescaler_tick = 1'b1;
        end else begin
            prescaler_cnt_d = prescaler_cnt_q + 1;
            prescaler_tick = 1'b0;
        end
    end

    // Increment current value of timer:
    //  1. Preset when writing to M_TIME
    //  2. Increment when prescaler counter reaches PRESCALER value
    always_comb
    begin
        if (reset_by_thrst) begin
            timer_d = 32'h00000000;
        end else if (m_time_we) begin
            timer_d = m_time_wdata;
        end else if (prescaler_tick) begin
            timer_d = timer_q + 1;
        end else begin
            timer_d = timer_q;
        end
    end

    // Prescaler register
    always_ff @(posedge clk_sys_peripherals or posedge prescaler_rst_q)
    begin
        if (prescaler_rst_q) begin
            prescaler_cnt_q <= '0;
        end else begin
            if (config_en) begin
                prescaler_cnt_q <= prescaler_cnt_d;
            end
        end
    end

    always_ff @(posedge clk_sys_peripherals or posedge rst)
    begin
        if (rst) begin
            timer_q <= '0;
        end else begin
            if (config_en | m_time_we | reset_by_thrst) begin
                timer_q <= timer_d;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt handling
    ///////////////////////////////////////////////////////////////////////////////////////////////

    assign th_int_set = (timer_q >= threshold) ? 1'b1 : 1'b0;
    assign ovrfl_int_set = (config_en & prescaler_tick & (timer_q == 32'hFFFFFFFF)) ? 1'b1 : 1'b0;

    assign irq_timer_ovrfl = status_ovrfl & int_en_ovrfl;
    assign irq_timer_th = status_th & int_en_th;

endmodule