/**************************************************************************************************
* ISAP-K-128 Output register
*
* Holds the data to be output plaintext/ciphertext after decryption/encryption.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_isap_k_128_output_reg (
        ///////////////////////////////////////////////////////////////////////////////////////
        // Clock and synchronized reset
        ///////////////////////////////////////////////////////////////////////////////////////
        input  logic                        clk,
        input  logic                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////
        // Datapath
        ///////////////////////////////////////////////////////////////////////////////////////

        // Output plaintext / ciphertext
        input  logic [15:0]                 data_out_d,
        output logic [15:0]                 data_out
    );

    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            data_out <= '0;
        end else begin
            data_out <= data_out_d;
        end
    end

endmodule