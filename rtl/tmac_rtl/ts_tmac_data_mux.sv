/**************************************************************************************************
* TMAC - Tropic Square implementation
*
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module ts_tmac_data_mux (
        input  logic [815:0]    data_in,
        input  logic [5:0]      index,
        input  logic            initstr_part,
        input  logic            sel_initstr,
        input  logic            sel_block,
        output logic [15:0]     kck_data
    );

    logic[15:0]     data_in_arr [51];
    logic[15:0]     initstr_arr [2][9];
    
    logic [287:0]   initstr_bend;           // big endian encoding of initstr
    logic [287:0]   initstr_lend;           // initstr = N||0x20||Key||0x00||0x00 (little endian)

    logic [7:0]     data_block_byte [18];
    logic [15:0]    data_block_word [9];

    assign initstr_bend = {data_in[263:256], 8'h20, data_in[255:0], 8'h00, 8'h00};

    genvar i;
    generate
        for (i = 0; i < 36; i++) begin
            assign initstr_lend[(i*8)+7 -: 8] = initstr_bend[((35-i)*8)+7 -: 8];
        end
    endgenerate

    generate
        for (i = 0; i < 9; i++) begin
            assign initstr_arr[1][8-i][7:0]  = initstr_bend[((i*2+1)*8)+7 -: 8];
            assign initstr_arr[1][8-i][15:8] = initstr_bend[((i*2)*8)+7 -: 8];
        end
        for (i = 9; i < 18; i++) begin
            assign initstr_arr[0][8-(i-9)][7:0]  = initstr_bend[((i*2+1)*8)+7 -: 8];
            assign initstr_arr[0][8-(i-9)][15:8] = initstr_bend[((i*2)*8)+7 -: 8];
        end
    endgenerate

    generate
        for (i = 0; i < 18; i++) begin
            assign data_block_byte[i] = data_in[(i*8)+7 -: 8];
        end
    endgenerate
        for (i = 0; i < 9; i++) begin
            assign data_block_word[8-i] = {data_block_byte[i*2], data_block_byte[i*2 + 1]};
        end
    generate
        
    endgenerate

    generate
        for (i = 0; i < 51; i++) begin
            assign data_in_arr[i] = data_in[(i*16)+15 -: 16];
        end
    endgenerate

    always_comb begin
        if (sel_initstr) begin
            kck_data = initstr_arr[initstr_part][index[3:0]];
        end else if (sel_block) begin
            kck_data = data_block_word[index];
        end else begin
            kck_data = data_in_arr[index];
        end
    end

endmodule