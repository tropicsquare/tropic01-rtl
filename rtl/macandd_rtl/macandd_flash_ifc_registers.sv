/**************************************************************************************************
* MAC and destroy - Flash interface write data register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module macandd_flash_ifc_registers import macandd_pkg::*; (

        // Reset and clock
        input  logic                            clk_sys_stealed,
        input  logic                            rst,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Datapath connections
        //////////////////////////////////////////////////////////////////////////////////////////

        // KMAC F1 data output
        input  logic [31:0]                     f1_kmac_data_out,

        // Slot register
        input  logic [7:0]                      slot_register,

        // Random words
        input  logic [31:0]                     random_1_val,
        input  logic [31:0]                     prev_random_number,

        // Flash write data and sector
        output logic [31:0]                     macandd_flash_write_data,
        output logic [7:0]                      macandd_flash_sector,

        // Random data for precharge
        input  logic [31:0]                     rubbish,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Control and status signals
        //////////////////////////////////////////////////////////////////////////////////////////
        input  t_flash_ifc_write_data_src       flash_write_data_sel,
        input  logic                            flash_write_data_ce,
        input  logic                            flash_write_data_clr,
        input  logic                            flash_sector_clr,
        input  logic                            flash_sector_ce,

        output logic                            bit_flip_err
    );

    logic [31:0]  macandd_flash_write_data_d;
    logic [31:0]  macandd_flash_write_data_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Data selector
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        macandd_flash_write_data_d = rubbish;
        bit_flip_err = '0;

        case (flash_write_data_sel)
            C_FWR_SRC_F1_OUTPUT:
                macandd_flash_write_data_d = f1_kmac_data_out;

            C_FWR_SRC_SLOT:
                macandd_flash_write_data_d = {24'h000000, slot_register};

            C_FWR_SRC_RANDOM_1:
                macandd_flash_write_data_d = random_1_val;

            C_FWR_SRC_PREV_RANDOM_NUMBER:
                macandd_flash_write_data_d = prev_random_number;

            default:
                bit_flip_err = 1'b1;
        endcase
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Register ->
    //  macandd_flash_write_data goes out of MACANDD, must be registered
    //  macandd_flash_slot must be registered
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            macandd_flash_write_data_q <= 32'h00000000;
            macandd_flash_sector <= 8'h00;
        end else begin

            if (flash_write_data_ce) begin
                if (flash_write_data_clr) begin
                    macandd_flash_write_data_q <= rubbish;
                end else begin
                    macandd_flash_write_data_q <= macandd_flash_write_data_d;
                end
            end

            if (flash_sector_ce) begin
                if (flash_sector_clr) begin
                    macandd_flash_sector <= rubbish[7:0];
                end else begin
                    macandd_flash_sector <= slot_register;
                end
            end
        end
    end

    // Propagation to output
    assign macandd_flash_write_data = macandd_flash_write_data_q;

endmodule