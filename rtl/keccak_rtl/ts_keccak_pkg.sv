/**************************************************************************************************
* Tropic Square Keccak - Package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package ts_keccak_pkg;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Keccak
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Encoding of "data_in_type"
    localparam logic [3:0] C_KCK_DIN_NONE       = 4'b0000;
    localparam logic [3:0] C_KCK_DIN_SHARE_A    = 4'b0001;
    localparam logic [3:0] C_KCK_DIN_SHARE_B    = 4'b0010;
    localparam logic [3:0] C_KCK_DIN_DATA       = 4'b0100;
    localparam logic [3:0] C_KCK_DIN_GUARDS     = 4'b1000;

    function automatic int modulo(
        int n,
        int modulus
    );
        int pos = n;

        // Handle negative cases
        while (pos < 0)
            pos = pos + modulus;

        // Handle positive cases
        while (pos >= modulus)
            pos = pos - modulus;

        return pos;
    endfunction


    function automatic int unsigned log2 (
        int unsigned value
    );
        int unsigned tmp = 0;
        for (int unsigned i = 0; unsigned'(2**i) <= value; i = i + 1) begin
	        tmp = i;
        end
        return tmp;
    endfunction

endpackage
