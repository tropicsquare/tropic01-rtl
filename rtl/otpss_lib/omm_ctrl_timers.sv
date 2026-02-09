/**************************************************************************************************
* OTM Memory Macro Controller -- Timers
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module omm_ctrl_timers import otpss_pkg::*; #(
        parameter int unsigned                  G_PAIO_MAX
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys                 ,
        input  logic                            rst                     ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Configuration (from reg map)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  t_timing_course                  i_timing_course         ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // FSM Interface (slave)
        ///////////////////////////////////////////////////////////////////////////////////////////
        // 1 us timer
        input  logic                            i_timer_1us_ce          ,
        input  logic                            i_timer_1us_clr         ,
        input  logic [ 7:0]                     i_timer_1us_limit       ,
        output logic                            o_timer_1us_done        ,

        // 10 ns timer
        input  logic                            i_timer_10ns_ce         ,
        input  logic                            i_timer_10ns_clr        ,
        input  logic [ 7:0]                     i_timer_10ns_limit_1    ,
        input  logic [ 7:0]                     i_timer_10ns_limit_2    ,
        output logic                            o_timer_10ns_done_1     ,
        output logic                            o_timer_10ns_done_2     ,

        // paio counter
        input  logic                            i_paio_cnt_clr          ,
        input  logic                            i_paio_cnt_inc          ,
        output logic                            o_paio_cnt_done         ,
        output logic [$clog2(G_PAIO_MAX)-1:0]   o_paio_cnt_val
    );

    // 1us timer + prescaler
    logic [ 7:0]    timer_1us_q             ;
    logic [15:0]    timer_1us_presc_q       ;
    logic           timer_1us_presc_tick    ;
    logic           timer_1us_done_d        ;
    logic           timer_1us_done_q        ;

    // 10ns timer + prescaler
    logic [ 7:0]    timer_10ns_q            ;
    logic [ 7:0]    timer_10ns_presc_q      ;
    logic           timer_10ns_presc_tick   ;
    logic           timer_10ns_done_1_d     ;
    logic           timer_10ns_done_2_d     ;
    logic           timer_10ns_done_1_q     ;
    logic           timer_10ns_done_2_q     ;

    // paio Counter
    logic [ 5:0]    paio_cnt_q              ;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Timers
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // 1us prescaler
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            timer_1us_presc_q <= 32'd1;
        end
        else if (i_timer_1us_ce) begin
            if (timer_1us_presc_tick || i_timer_1us_clr) begin
                timer_1us_presc_q <= 16'd1;
            end
            else begin
                timer_1us_presc_q <= timer_1us_presc_q + 1;
            end
        end
    end

    assign timer_1us_presc_tick = (timer_1us_presc_q == i_timing_course.timing_1us)
                                    ? 1'b1
                                    : 1'b0;

    // 1us timer
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            timer_1us_q <= '0;
        end
        else if (i_timer_1us_ce) begin
            if (i_timer_1us_clr) begin
                timer_1us_q <= '0;
            end
            else if (timer_1us_presc_tick) begin
                timer_1us_q <= timer_1us_q + 1;
            end
        end
    end

    assign timer_1us_done_d = ((timer_1us_q == i_timer_1us_limit) && (!i_timer_1us_clr))
                                ? 1'b1
                                : 1'b0;

    // 1us timer done reg
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            timer_1us_done_q <= 1'b0;
        end
        else begin
            timer_1us_done_q <= timer_1us_done_d;
        end
    end

    assign o_timer_1us_done = timer_1us_done_q;

    // 10ns prescaler
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            timer_10ns_presc_q <= 32'd1;
        end
        else if (i_timer_10ns_ce) begin
            if (timer_10ns_presc_tick || i_timer_10ns_clr) begin
                timer_10ns_presc_q <= 32'd1;
            end
            else begin
                timer_10ns_presc_q <= timer_10ns_presc_q + 1;
            end
        end
    end

    assign timer_10ns_presc_tick = (timer_10ns_presc_q == i_timing_course.timing_10ns)
                                    ? 1'b1
                                    : 1'b0;

    // 10ns timer
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            timer_10ns_q <= '0;
        end
        else if (i_timer_10ns_ce) begin
            if (i_timer_10ns_clr) begin
                timer_10ns_q <= '0;
            end
            else if (timer_10ns_presc_tick) begin
                timer_10ns_q <= timer_10ns_q + 1;
            end
        end
    end

    assign timer_10ns_done_1_d = ((timer_10ns_q == i_timer_10ns_limit_1))
                                ? 1'b1
                                : 1'b0;
    assign timer_10ns_done_2_d = ((timer_10ns_q == i_timer_10ns_limit_2))
                                ? 1'b1
                                : 1'b0;

    // 10ns timer done reg
    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            timer_10ns_done_1_q <= 1'b0;
            timer_10ns_done_2_q <= 1'b0;
        end
        else begin
            timer_10ns_done_1_q <= timer_10ns_done_1_d;
            timer_10ns_done_2_q <= timer_10ns_done_2_d;
        end
    end

    assign o_timer_10ns_done_1 = timer_10ns_done_1_q;
    assign o_timer_10ns_done_2 = timer_10ns_done_2_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Paio Counter
    ///////////////////////////////////////////////////////////////////////////////////////////////

    always_ff @(posedge clk_sys or posedge rst)
    begin
        if (rst) begin
            paio_cnt_q <= '0;
        end
        else begin
            if (i_paio_cnt_clr) begin
                paio_cnt_q <= '0;
            end
            else if (i_paio_cnt_inc) begin
                paio_cnt_q <= paio_cnt_q + 1;
            end
        end
    end

    assign o_paio_cnt_done = (paio_cnt_q == G_PAIO_MAX) ? 1'b1 : 1'b0;
    assign o_paio_cnt_val = paio_cnt_q;

endmodule