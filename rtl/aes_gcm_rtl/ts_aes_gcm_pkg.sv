/**************************************************************************************************
* AES-GCM package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

package ts_aes_gcm_pkg;

    localparam logic [0:128] P_GCM_POLYNOMIAL               = '{0:        1'b1,
                                                                1:        1'b1,
                                                                2:        1'b1,
                                                                7:        1'b1,
                                                                128:      1'b1,
                                                                default:  1'b0};

    localparam logic [6:0]   P_NUM_TO_LOAD_AES_DATA_MASK    = 7'd3;
    localparam logic [6:0]   P_NUM_TO_LOAD_GCM_DATA_MASK    = 7'd3;
    localparam logic [6:0]   P_NUM_TO_LOAD_GCM_OFFSET       = 7'd3;

    // X register XOR selection
    localparam logic [5:0]   P_SEL_X_TEXT_IN                = 6'b000001;
    localparam logic [5:0]   P_SEL_X_TEXT_OUT               = 6'b000010;
    localparam logic [5:0]   P_SEL_X_M                      = 6'b000100;
    localparam logic [5:0]   P_SEL_X_U                      = 6'b001000;
    localparam logic [5:0]   P_SEL_X_LEN_ENCODE             = 6'b010000;
    localparam logic [5:0]   P_SEL_X_AES_OUT                = 6'b100000;

    localparam logic [2:0]   P_SEL_U_D_M                    = 3'b001;
    localparam logic [2:0]   P_SEL_U_D_S                    = 3'b010;
    localparam logic [2:0]   P_SEL_U_D_MULT_A_RESULT        = 3'b100;

    function automatic logic [127:0] aes_ot_cube_to_linear(
        input logic [3:0][3:0][7:0] data_in
    );
        logic [127:0] rv;
        for (int i=0; i<4; i++) begin
            for (int j=0; j<4; j++) begin
                rv[j * 32 + i * 8 +: 8] = data_in[3-i][3-j];
            end
        end
        return rv;
    endfunction : aes_ot_cube_to_linear


    function automatic logic [3:0][3:0][7:0] aes_linear_to_ot_cube(
        input logic [127:0] data_in
    );
        logic [3:0][3:0][7:0] rv;
        for (int i=0; i<4; i++) begin
            for (int j=0; j<4; j++) begin
                rv[3-i][3-j] = data_in[j * 32 + i * 8 +: 8];
            end
        end
        return rv;
    endfunction : aes_linear_to_ot_cube

    function automatic logic [3:0][3:0][7:0] gate_block(
        input logic [3:0][3:0][7:0]     data_in,
        input logic [4:0]               len
    );
        logic [3:0][3:0][7:0] rv;
        for (int i=0; i<4; i++) begin
            for (int j=0; j<4; j++) begin
                if (unsigned'(i) * 4 + unsigned'(j) < len)
                    rv[i][j] = data_in[i][j];
                else
                    rv[i][j] = 8'h00;
            end
        end
        return rv;
    endfunction : gate_block


endpackage
