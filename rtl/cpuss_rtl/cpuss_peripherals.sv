/**************************************************************************************************
* CPU Subsystem - Peripherals (Timers, Interrupt controller, Master port to system)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cpuss_peripherals import cpuss_pkg::*; (

    // Clocking and reset
    input  logic                                    clk_sys_peripherals,
    input  logic                                    rst,

    // Revision code trimming
    input  logic [3:0]                              irq_ctrl_rev_code,
    input  logic [3:0]                              timers_rev_code[2],

    // AHB Slave port - Interrupt controller
    input  logic                                    timers_ahb_hsel[2],
    input  logic                                    timers_ahb_hwrite[2],
    input  logic [2:0]                              timers_ahb_hsize[2],
    input  logic [1:0]                              timers_ahb_htrans[2],
    input  logic [C_CPUSS_TIMER_ADDR_WIDTH-1:0]     timers_ahb_haddr[2],
    input  logic [C_CPUSS_BUS_WIDTH-1:0]            timers_ahb_hwdata[2],
    input  logic                                    timers_ahb_hready_in[2],
    output logic [C_CPUSS_BUS_WIDTH-1:0]            timers_ahb_hrdata[2],
    output logic                                    timers_ahb_hready[2],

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

    // Interrupt input from rest of the system
    input  logic [C_CPUSS_INT_CNT-1:0]              cpuss_int,

    // Interrupt outputs to CPU
    output logic                                    irq_timer,
    output logic                                    irq_external,
    output logic [14:0]                             irq_fast,

    // Manufacturing testability
    input  logic                                    scan_mode
);

    logic irq_timers_ovrfl[2];
    logic irq_timers_th[2];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Timer 1/2
    ///////////////////////////////////////////////////////////////////////////////////////////////
    genvar i;
    generate
        for (i=0; i<2; i++) begin : timers
            cpuss_timer cpuss_timer_inst (

                // Clocking and reset
                .clk_sys_peripherals    (clk_sys_peripherals),
                .rst                    (rst),

                // Trimming
                .timer_rev_code         (timers_rev_code[i]),

                // AHB Slave port - Interrupt controller
                .timer_ahb_hsel         (timers_ahb_hsel[i]),
                .timer_ahb_hwrite       (timers_ahb_hwrite[i]),
                .timer_ahb_hsize        (timers_ahb_hsize[i]),
                .timer_ahb_htrans       (timers_ahb_htrans[i]),
                .timer_ahb_haddr        (timers_ahb_haddr[i]),
                .timer_ahb_hwdata       (timers_ahb_hwdata[i]),
                .timer_ahb_hready_in    (timers_ahb_hready_in[i]),
                .timer_ahb_hrdata       (timers_ahb_hrdata[i]),
                .timer_ahb_hready       (timers_ahb_hready[i]),

                // Interrupt output to CPU
                // Interrupt outputs to Interrupt controller
                .irq_timer_ovrfl        (irq_timers_ovrfl[i]),
                .irq_timer_th           (irq_timers_th[i]),

                .scan_mode              (scan_mode)
            );
        end
    endgenerate


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interrupt controller
    ///////////////////////////////////////////////////////////////////////////////////////////////
    cpuss_irq_ctrl cpuss_irq_ctrl_inst (
        // Clocking and reset
        .clk_sys_peripherals            (clk_sys_peripherals),
        .rst                            (rst),

        // Trimming
        .irq_ctrl_rev_code              (irq_ctrl_rev_code),

        // AHB Slave port - To Interrupt controller
        .irq_ctrl_ahb_hsel              (irq_ctrl_ahb_hsel),
        .irq_ctrl_ahb_hwrite            (irq_ctrl_ahb_hwrite),
        .irq_ctrl_ahb_hsize             (irq_ctrl_ahb_hsize),
        .irq_ctrl_ahb_htrans            (irq_ctrl_ahb_htrans),
        .irq_ctrl_ahb_haddr             (irq_ctrl_ahb_haddr),
        .irq_ctrl_ahb_hwdata            (irq_ctrl_ahb_hwdata),
        .irq_ctrl_ahb_hready_in         (irq_ctrl_ahb_hready_in),
        .irq_ctrl_ahb_hrdata            (irq_ctrl_ahb_hrdata),
        .irq_ctrl_ahb_hready            (irq_ctrl_ahb_hready),

        // Interrupt input from outside system
        .cpuss_int                      (cpuss_int),

        // Interrupt inputs from Timer
        .irq_timer_1_ovrfl              (irq_timers_ovrfl[0]),
        .irq_timer_2_ovrfl              (irq_timers_ovrfl[1]),
        .irq_timer_1_thr                (irq_timers_th[0]),
        .irq_timer_2_thr                (irq_timers_th[1]),

        // Interrupt outputs
        .irq_external                   (irq_external),
        .irq_fast                       (irq_fast),
        .irq_timer                      (irq_timer),

        // Manufacturing Testability
        .scan_mode                      (scan_mode)
    );


endmodule