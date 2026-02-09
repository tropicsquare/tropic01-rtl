/**************************************************************************************************
* MAC and destroy - Key register
*
* Description:
*       Implements single 256 bit register which shall hold key for KMAC core.
*       Uses rnd_pwr_reg to implement to randomize dynamic power consumption of this register.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module macandd_key_register import macandd_pkg::*; (

        // Reset and clock
        input  logic                              clk_sys_stealed,
        input  logic                              rst,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        //////////////////////////////////////////////////////////////////////////////////////////

        // Key (from KHU)
        input  logic [31:0]                       macandd_key_val,

        // Key register content
        output logic [255:0]                      key_reg_val,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Control signals
        //////////////////////////////////////////////////////////////////////////////////////////
        input  t_key_reg_cmd                      key_reg_cmd,
        input  logic                              command_clear_keys,

        input  logic                              scan_mode
    );

    logic           rst_key_reg_d;
    logic           rst_key_reg;

    logic [7:0]     key_reg_ce;
    logic [255:0]   key_reg_d;

    assign rst_key_reg_d = key_reg_cmd.erase | command_clear_keys;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Un-roll key input to D of key register
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign key_reg_d = {
        macandd_key_val, macandd_key_val,
        macandd_key_val, macandd_key_val,
        macandd_key_val, macandd_key_val,
        macandd_key_val, macandd_key_val
    };

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Decode clock enable
    ///////////////////////////////////////////////////////////////////////////////////////////////
    genvar j;
    generate
        for (j=0; j<8; j++) begin
            assign key_reg_ce[j] = ((key_reg_cmd.word_index == j) && key_reg_cmd.ce) ? 1'b1 : 1'b0;
        end
    endgenerate;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Reset - Merge async reset and reset from logic
    ///////////////////////////////////////////////////////////////////////////////////////////////
    rst_reg #(
        .G_RST_VALUE    (1'b1)
    ) rst_reg_inst (
        .rst            (rst),
        .clk            (clk_sys_stealed),

        .tst_en         (scan_mode),

        .d              (rst_key_reg_d),
        .q              (rst_key_reg)
    );

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register instances
    ///////////////////////////////////////////////////////////////////////////////////////////////
    genvar i;
    generate
        for (i=0; i<256; i++) begin

            always_ff @(posedge clk_sys_stealed or posedge rst_key_reg)
            begin
                if (rst_key_reg) begin
                    key_reg_val[i] <= 1'b0;
                end else begin
                    if (key_reg_ce[i/32]) begin
                        key_reg_val[i] <= key_reg_d[i];
                    end
                end
            end

        end
    endgenerate


endmodule