/**************************************************************************************************
* Bedrock TOP - Behavioral model
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module bedrock_top #(
        parameter bit G_PCLK_CLK_SYNC   = 1'b1,
        parameter bit G_SCAN_ENA        = 1'b1
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // SoC controller interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // System reset (synchronized)
        input  logic                    rst_n,

        input  logic                    rst_n_shld,
        input  logic                    rst_n_puf,
        input  logic                    rst_n_trng_1,
        input  logic                    rst_n_trng_2,
        input  logic                    rst_n_scs,

        // Scan mode
        input  logic                    scan_mode,

        // System clock (for each APB peripheral and EM detector)
        input  logic                    clk_sys_shield,
        input  logic                    clk_sys_puf,
        input  logic                    clk_sys_trng_1,
        input  logic                    clk_sys_trng_2,
        input  logic                    clk_sys_scs,
        input  logic                    clk_sys_em,

        // Oscillator output and enabling
        output logic                    bd_osc_out,
        input  logic                    bd_osc_en,

        // RNG reference clock ouputs
        output logic                    bd_rng_clk_ref_out_1,
        output logic                    bd_rng_clk_ref_out_2,

        // Clock input (oscillator output muxed with external clock and scan clock)
        input  logic                    bd_clk_in,

        // Random number generators clock muxed with scan clock
        input  logic                    bd_rng_clk_ref_in_1,
        input  logic                    bd_rng_clk_ref_in_2,

        // Secure clock source - Stealed clock output
        output logic                    bd_clk_stealed,

        output logic                    rng_arbiter_out_1,
        output logic                    rng_arbiter_out_2,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // APB buses
        ///////////////////////////////////////////////////////////////////////////////////////////

        // PUF APB
        input  logic                    puf_penable,
        input  logic                    puf_psel,
        input  logic                    puf_pwrite,
        input  logic [4:0]              puf_paddr,
        input  logic [31:0]             puf_pwdata,
        output logic                    puf_pready,
        output logic [31:0]             puf_prdata,

        // PTRNG0 APB
        input  logic                    ptrng0_penable,
        input  logic                    ptrng0_psel,
        input  logic                    ptrng0_pwrite,
        input  logic [3:0]              ptrng0_paddr,
        input  logic [31:0]             ptrng0_pwdata,
        output logic                    ptrng0_pready,
        output logic [31:0]             ptrng0_prdata,

        // PTRNG1 APB
        input  logic                    ptrng1_penable,
        input  logic                    ptrng1_psel,
        input  logic                    ptrng1_pwrite,
        input  logic [3:0]              ptrng1_paddr,
        input  logic [31:0]             ptrng1_pwdata,
        output logic                    ptrng1_pready,
        output logic [31:0]             ptrng1_prdata,

        // Secure Clock Source
        input  logic                    sc_penable,
        input  logic                    sc_psel,
        input  logic                    sc_pwrite,
        input  logic [1:0]              sc_paddr,
        input  logic [31:0]             sc_pwdata,
        output logic                    sc_pready,
        output logic [31:0]             sc_prdata,

        // Shield
        input  logic                    shield_psel,
        input  logic                    shield_penable,
        input  logic                    shield_pwrite,
        input  logic [1:0]              shield_paddr,
        input  logic [31:0]             shield_pwdata,
        output logic                    shield_pready,
        output logic [31:0]             shield_prdata,

        // Shield 2
        input  logic                    shield_2_psel,
        input  logic                    shield_2_penable,
        input  logic                    shield_2_pwrite,
        input  logic [1:0]              shield_2_paddr,
        input  logic [31:0]             shield_2_pwdata,
        output logic                    shield_2_pready,
        output logic [31:0]             shield_2_prdata,

        // Secure clock entropy input
        input  logic                    sc_alea,

        // Secure clock alarm
        output logic                    sc_alarm_fm,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Remaining  digital config/status
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Direct entropy access to PTRNGs
        input  logic                    ptrng_req,
        output logic                    ptrng_gnt,
        output logic [31:0]             ptrng_data,

        // PTRNG0 - Rest control / status
        input  logic                    ptrng0_cfg_lock,
        input  logic                    ptrng0_red_enable,
        output logic                    ptrng0_arb_output,
        output logic                    ptrng0_dns_output,
        output logic                    ptrng0_int,
        output logic                    ptrng0_alarm_red,
        output logic                    ptrng0_alarm,

        // PTRNG1 - Rest control / status
        input  logic                    ptrng1_cfg_lock,
        input  logic                    ptrng1_red_enable,
        output logic                    ptrng1_arb_output,
        output logic                    ptrng1_dns_output,
        output logic                    ptrng1_int,
        output logic                    ptrng1_alarm_red,
        output logic                    ptrng1_alarm,

        // PUF rest
        input  logic                    puf_rnd,
        input  logic [3:0]              puf_secure_dft,
        output logic                    puf_int,

        input  logic                    puf_req,
        output logic                    puf_gnt,
        output logic [255:0]            puf_data,             // Raw PUF output
        input  logic [31:0]             puf_challenge,

        // Shield rest
        input  logic                    shield_cfg_lock,
        input  logic                    shield_red_enable,
        output logic                    shield_alarm_red,
        output logic                    shield_alarm,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Power manager interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        // ANALOG NET
        inout  wire                     pm_analog_out,

        // ANALOG NET
        inout  wire                     pm_vref_1v0_0,

        input  logic                    pm_bg_test,
        input  logic                    pm_vdd_2v5_0_ena,
        input  logic                    pm_vdd_1v7_0_ena,
        input  logic                    pm_vdd_1v7_1_ena,
        input  logic                    pm_vref_1v0_0_ena,
        input  logic [1:0]              pm_vdd_1v2_0_ctrl_imax,
        input  logic                    pm_vdd_2v5_0_stby,
        input  logic [3:0]              pm_tr_vdd_ana_1,
        input  logic [3:0]              pm_tr_vdd_ana_2,
        input  logic [3:0]              pm_tr_vdd_1v2_int,
        input  logic [3:0]              pm_tr_vdd_1v2_0,
        input  logic [3:0]              pm_tr_vdd_2v5_0,
        input  logic [3:0]              pm_tr_vdd_1v7_0,
        input  logic [3:0]              pm_tr_vdd_1v7_1,
        input  logic [3:0]              pm_tr_vref_1v0_0,
        input  logic                    pm_vdd_1v2_shift,
        input  logic                    pm_vdd_1v7_shift,
        input  logic                    pm_porlow_1v2,
        input  logic                    pm_porlow_1v7,
        input  logic [3:0]              pm_rfu,
        input  logic [3:0]              pm_sl_vdd_1v2_0_ena,
        input  logic [2:0]              pm_sl_vdd_2v5_0_ena,
        input  logic [2:0]              pm_sl_vdd_1v7_0_ena,
        input  logic [2:0]              pm_sl_vdd_1v7_1_ena,

        input  logic                    gd_vcc_clear,
        input  logic                    gd_vcc_test,

        input  logic                    ts_clear_high,
        input  logic                    ts_clear_low,
        input  logic                    ts_ena,
        input  logic                    ts_test,

        input  logic [3:0]              bd_debug_mode,

        input  logic [3:0]              bd_ctrl_pm_analog_out,
        input  logic [3:0]              bd_ctrl_pm_dig_out,

        output logic                    por_n_vdd_1v2_0,
        output logic                    por_n_vdd_2v5_0,
        output logic                    por_n_vdd_1v7_0,
        output logic                    por_n_vdd_1v7_1,

        input  logic                    mon_vcc_ena,
        output logic                    mon_vcc_low_flag,
        output logic                    mon_vcc_low_flag_not,
        output logic                    mon_vcc_high_flag,
        output logic                    mon_vcc_high_flag_not,

        output logic                    gd_vcc_flag_neg,
        output logic                    gd_vcc_flag_neg_not,
        output logic                    gd_vcc_flag_pos,
        output logic                    gd_vcc_flag_pos_not,

        output logic                    ts_flag_high,
        output logic                    ts_flag_high_not,
        output logic                    ts_flag_low,
        output logic                    ts_flag_low_not,

        output logic                    pm_dig_out,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Laser detector interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    ld_reset_n,
        input  logic                    ld_set_n,

        output logic                    ld_alm,
        output logic                    ld_dft,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // EM Pulse Detector interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                    empd_alarm,

        input  logic                    empd_bad_init_data,
        input  logic                    empd_init_ena,
        input  logic                    empd_set_n
    );

    logic stealed_clk_en = 1'b0;

    // A dummy random PUF value. Emulates fixed content of PUF array
    localparam logic [255:0] P_PUF_VAL = 256'he8c0033ba98f012022c6c1cf2b89cc08c6c0b137f7a225eabc6f4d325fc586af;


    ///////////////////////////////////////////////////////////////////////////////////////////
    // POR
    ///////////////////////////////////////////////////////////////////////////////////////////

    // 1V2
    initial
    begin
        // Need a dummy toggle on the POR since verilator does not generate initial X -> 1 edge
        // If tried with --x-initial, Verilator crashes with "missed a time slot"
        #1ns;
        por_n_vdd_1v2_0 <= 1'b1;
        #1ns;
        por_n_vdd_1v2_0 <= 1'b0;

        #1us;
        por_n_vdd_1v2_0 <= 1'b1;
    end

    initial
    begin
        forever begin
            #1ns;
            @(pm_vdd_2v5_0_ena);
            if (pm_vdd_2v5_0_ena) begin
                por_n_vdd_2v5_0 <= 1'b0;
                #1us;
                por_n_vdd_2v5_0 <= 1'b1;
            end
        end
    end

    initial
    begin
        forever begin
            #1ns;
            @(pm_vdd_1v7_0_ena);
            if (pm_vdd_1v7_0_ena) begin
                por_n_vdd_1v7_0 <= 1'b0;
                #1us;
                por_n_vdd_1v7_0 <= 1'b1;
            end
        end
    end

    initial
    begin
        forever begin
            #1ns;
            @(pm_vdd_1v7_1_ena);
            if (pm_vdd_1v7_1_ena) begin
                por_n_vdd_1v7_1 <= 1'b0;
                #1us;
                por_n_vdd_1v7_1 <= 1'b1;
            end
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Oscillator model -- 140 MHz
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic osc_out_i;

    always
    begin
        osc_out_i <= 1'b1;
        #3.6ns;
        osc_out_i <= 1'b0;
        #3.6ns;
    end

    assign bd_osc_out = osc_out_i & bd_osc_en;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock stealer
    ///////////////////////////////////////////////////////////////////////////////////////////
    initial
    begin
        forever
        begin
            // Dummy stealer
            //  - Does not reflect behavior of configurable stealer with masks.
            //  - Steals with 50 % probability
            @(negedge osc_out_i);
            #1ps;
            stealed_clk_en = $random() % 2;
        end
    end

    assign bd_clk_stealed = osc_out_i & stealed_clk_en;

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Random number generator clocks - No need to model without real TRNG
    ///////////////////////////////////////////////////////////////////////////////////////////
    assign rng_arbiter_out_1 = '0;
    assign rng_arbiter_out_2 = '0;


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Random Number generator
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Direct entropy access to PTRNGs
    ///////////////////////////////////////////////////////////////////////////////////////////
    initial
    begin
        forever
        begin
            @ (posedge ptrng_req);
            #1ns;
            ptrng_data <= $random();
            ptrng_gnt <= 1'b1;

            @ (negedge ptrng_req);
            #1ns;
            ptrng_data <= '0;
            ptrng_gnt <= 1'b0;
        end
    end

    assign ptrng0_arb_output   = '0;
    assign ptrng0_dns_output   = '0;
    // No need to model interrupt, SW in ts-sw-sdk polls on the PTRNG
    assign ptrng0_int          = '0;
    assign ptrng0_alarm_red    = '0;
    assign ptrng0_alarm        = '0;

    assign ptrng1_arb_output   = '0;
    assign ptrng1_dns_output   = '0;
    // No need to model interrupt, SW in ts-sw-sdk polls on the PTRNG
    assign ptrng1_int          = '0;
    assign ptrng1_alarm_red    = '0;
    assign ptrng1_alarm        = '0;

    always_ff @(posedge bd_clk_in)
    begin
        if (ptrng0_psel & ~ptrng0_pwrite) begin
            @ (posedge bd_clk_in);

            case (ptrng0_paddr)
            // PTRNG_STATUS -> Always give RN_READY
            4'b0110:
                ptrng0_prdata <= 32'h0000_0001;

            // PTRNG_RN_DATA -> Get some random
            4'b1001:
                ptrng0_prdata <= $random();

            default:
                ptrng0_prdata <= '0;

            endcase
        end
    end

    assign ptrng0_pready = 1'b1;

    always_ff @(posedge bd_clk_in)
    begin
        if (ptrng1_psel & ~ptrng1_pwrite) begin
            @ (posedge bd_clk_in);

            case (ptrng1_paddr)
            // PTRNG_STATUS -> Always give RN_READY
            4'b0110:
                ptrng1_prdata <= 32'h0000_0001;

            // PTRNG_RN_DATA -> Get some random
            4'b1001:
                ptrng1_prdata <= $random();

            default:
                ptrng1_prdata <= '0;

            endcase
        end
    end

    assign ptrng1_pready = 1'b1;


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // PUF
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    logic [31:0] puf_challenge_i;
    logic [287:0] puf_out_tmp;

    assign puf_out_tmp = P_PUF_VAL * puf_challenge_i;

    always_ff @(posedge bd_clk_in)
    begin

        if (puf_psel & puf_pwrite) begin
            //@ (posedge bd_clk_in);
            //#1ns;

            case (puf_paddr)

            // PUF_CTRL_CHALLENGE -> Store for later
            5'b01100:
                puf_challenge_i <= puf_pwdata;

            endcase
        end

        if (puf_psel & ~puf_pwrite) begin
            //@ (posedge bd_clk_in);

            case (puf_paddr)

            // PUF_CTRL_ADD_MASK0 - PUF_CTRL_ADD_MASK7
            5'b00000:
                puf_prdata <= puf_out_tmp[31:0];
            5'b00001:
                puf_prdata <= puf_out_tmp[63:32];
            5'b00010:
                puf_prdata <= puf_out_tmp[95:64];
            5'b00011:
                puf_prdata <= puf_out_tmp[127:96];
            5'b00100:
                puf_prdata <= puf_out_tmp[159:128];
            5'b00101:
                puf_prdata <= puf_out_tmp[191:160];
            5'b00110:
                puf_prdata <= puf_out_tmp[223:192];
            5'b00111:
                puf_prdata <= puf_out_tmp[255:224];

            default:
                puf_prdata <= '0;

            endcase
        end
    end

    // TODO: Emulate PUF interrupt if needed!
    assign puf_int = 1'b0;

    initial
    begin
        forever
        begin
            @ (posedge puf_req);
            #1ns;
            // Dummy diversification by multiply
            puf_data <= (P_PUF_VAL * puf_challenge) % (2 ** 256);
            puf_gnt <= 1'b1;

            @ (negedge puf_req);
            #1ns;
            puf_data <= '0;
            puf_gnt <= 1'b0;
        end
    end

    assign puf_pready = 1'b1;

    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Other peripherals
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Secure Clock Source
    assign sc_pready = 1'b1;
    assign sc_prdata = '0;

    // Shield
    assign shield_pready = 1'b1;
    assign shield_prdata = '0;

    // Shield 2
    assign shield_2_pready = 1'b1;
    assign shield_2_prdata = '0;


    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Other
    ///////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////

    // Low frequency monitor- No need to model
    assign sc_alarm_fm = '0;

    // Shield alarms - No need to model
    assign shield_alarm_red = '0;
    assign shield_alarm = '0;

    // Voltage monitors - No need to model
    assign mon_vcc_low_flag = '0;
    assign mon_vcc_low_flag_not = '0;
    assign mon_vcc_high_flag = '0;
    assign mon_vcc_high_flag_not = '0;

    // Glitch detector - No need to model
    assign gd_vcc_flag_neg = '0;
    assign gd_vcc_flag_neg_not = '0;
    assign gd_vcc_flag_pos = '0;
    assign gd_vcc_flag_pos_not = '0;

    // Temp sensor - No need to model
    assign ts_flag_high = '0;
    assign ts_flag_high_not = '0;
    assign ts_flag_low = '0;
    assign ts_flag_low_not = '0;

    // Analog power observability - No need to model
    assign pm_dig_out = '0;

    // Laser detectors - No need to model
    assign ld_alm = '0;
    assign ld_dft = '0;

    // EM Pulse detector - No need to model
    assign empd_alarm = '0;

endmodule
