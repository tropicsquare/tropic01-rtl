/**************************************************************************************************
* MAC and destroy - Multiplexor for KMAC F1 input data
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module macandd_f1_kmac_mux import macandd_pkg::*; (

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Command processing block (CPB) data interface
        input  logic [31:0]                       macandd_data_in,

        // Random Number Generator (RNG) value
        input  logic [31:0]                       macandd_rng_val,

        // Current slot index
        input  logic [7:0]                        slot_register,

        // KMAC data input
        output logic [31:0]                       kmac_data_in,

        // Random data for precharge
        input  logic [31:0]                       rubbish,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control and status signals
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Input selector
        input t_kmac_data_in_src                  kmac_data_in_sel,

        // Bit flip err
        output logic                              bit_flip_err
    );

    always_comb
    begin
        bit_flip_err = '0;

        case (kmac_data_in_sel)
            C_KMAC_SRC_CPB_DATA :
                kmac_data_in = macandd_data_in;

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

            // F1 KMAC does not need Flahs data -> Feed rubbish
            C_KMAC_SRC_FLASH_DATA:
                kmac_data_in = rubbish;

            default:
            begin
                kmac_data_in = rubbish;
                bit_flip_err = 1'b1;
            end
        endcase

    end

endmodule