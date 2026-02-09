/**************************************************************************************************
* MAC and destroy - Multiplexor for KMAC F2 input data
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module macandd_f2_kmac_mux import macandd_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Flash Interface
        input  logic [31:0]                       macandd_flash_read_data,

        // Random Number Generator (RNG) value
        input  logic [31:0]                       macandd_rng_val,

        // Current slot index
        input  logic [7:0]                        slot_register,

        // F2 KMAC data input/output
        output logic [31:0]                       kmac_data_in,
        input  logic [31:0]                       kmac_data_out,

        // CPB output data
        output logic [31:0]                       macandd_data_out_d,

        // Result regsiter
        input  logic [7:0]                        result_byte,

        // Random data for precharge
        input  logic [31:0]                       rubbish,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control and status signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Input selector
        input t_kmac_data_in_src                  kmac_data_in_sel,

        // Output selector
        input t_cpb_data_src                      cpb_data_sel,

        // Bit flip
        output logic                              bit_flip_err
    );

    logic bit_flip_err_1, bit_flip_err_2;

    always_comb
    begin
        bit_flip_err_1 = '0;

        case (kmac_data_in_sel)
            C_KMAC_SRC_FLASH_DATA :
                kmac_data_in = macandd_flash_read_data;

            C_KMAC_SRC_SLOT_AND_LENGTH:
                kmac_data_in = {C_OUTPUT_LENGTH, slot_register};

            C_KMAC_SRC_PAD_BEG:
                kmac_data_in = C_KMAC_PADDING_BEG_VAL;

            C_KMAC_SRC_PAD_MID:
                kmac_data_in = C_KMAC_PADDING_MID_VAL;

            C_KMAC_SRC_PAD_END:
                kmac_data_in = C_KMAC_PADDING_END_VAL;

            C_KMAC_SRC_RND_VAL:
                kmac_data_in = macandd_rng_val;

            // F2 KMAC never takes data from CPB -> feed rubbish!
            C_KMAC_SRC_CPB_DATA:
                kmac_data_in = rubbish;

            default:
            begin
                kmac_data_in = rubbish;
                bit_flip_err_1 = 1'b1;
            end

        endcase
    end

    always_comb
    begin
        bit_flip_err_2 = '0;

        case (cpb_data_sel)
        C_CPB_SRC_F2_OUTPUT:
            macandd_data_out_d = kmac_data_out;

        C_CPB_SRC_RES_BYTE:
            macandd_data_out_d = result_byte;

        C_CPB_SRC_ZEROES:
            macandd_data_out_d = rubbish;

        default:
        begin
            macandd_data_out_d = rubbish;
            bit_flip_err_2 = 1'b1;
        end

        endcase;
    end

    assign bit_flip_err = bit_flip_err_1 | bit_flip_err_2;

endmodule