/**************************************************************************************************
* TSMBIST - CRC
*
*   -   Performs full CRC as specified is section 8.6 in design specification.
*   -   Requested by MBIST Controller.
*
*   Note: There is a possibility of merge with the MBIST Controller and reusing some of the
*         resoucres in MBIST Core in future.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
**************************************************************************************************/

module mbist_crc import mbist_pkg::*; #(
        parameter   int                                     G_MEM_WIDTH_MAX,
        parameter   int                                     G_MEM_DEPTH_MAX
    )(
        input       logic                                   clk_sys,
        input       logic                                   rst,
        // Handshake
        input       logic                                   i_crc_req,
        output      logic                                   o_crc_gnt,
        // Memory Dimensions
        input       logic [$clog2(G_MEM_WIDTH_MAX) : 0]     i_crc_word_width,
        input       logic                                   i_addrcnt_atmax,
        // Address and Data
        input       logic [7 : 0]                           i_crc_byte,
        output      logic                                   o_addrcnt_en,
        output      logic                                   o_rdata_reg_en,
        output      logic                                   o_rdata_reg_shr8,
        output      logic                                   o_crc_cs,
        output      logic [31 : 0]                          o_crc_result

    );

    logic [$clog2(G_MEM_WIDTH_MAX)-1 : 0]   d_word_loop_cnt;
    logic [$clog2(G_MEM_WIDTH_MAX)-1 : 0]   r_word_loop_cnt;
    logic                                   s_word_loop_en;
    logic                                   s_word_loop_rst;
    logic                                   s_word_loop_done;

    logic [$clog2(G_MEM_WIDTH_MAX)-1 : 0]   d_word_max;
    logic [$clog2(G_MEM_WIDTH_MAX)-1 : 0]   r_word_max;
    logic                                   s_word_max_en;

    logic [7 : 0]                           curr_wbyte;
    logic [7 : 0]                           crc_table_index;
    logic [31 : 0]                          crc_table_val;

    logic [31 : 0]                          d_crc_result;
    logic [31 : 0]                          r_crc_result;
    logic                                   s_crc_result_en;
    logic                                   s_crc_result_init;

    typedef enum logic [2:0] {
        ST_CRC_IDLE,
        ST_CRC_SET_ADDR,
        ST_CRC_READ_SET,
        ST_CRC_READ,
        ST_CRC_STORE,
        ST_CRC_WORD_LOOP,
        ST_CRC_DONE
    } state_t;

    state_t                                 curr_state;
    state_t                                 next_state;

    // CRC Core
    always_comb begin
        if ( s_crc_result_init ) begin
            d_crc_result = 32'h80000000;
            curr_wbyte = '0;
            crc_table_index = '0;
            crc_table_val = C_CRC_TABLE[0];
        end else begin
            curr_wbyte = i_crc_byte;
            crc_table_index = r_crc_result[31:24] ^ curr_wbyte;
            crc_table_val = C_CRC_TABLE[int'(crc_table_index)];
            d_crc_result = (r_crc_result << 8) ^ crc_table_val;
        end
    end

    always_ff @(posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_crc_result <= '0;
        end else if ( s_crc_result_en ) begin
            r_crc_result <= d_crc_result;
        end
    end

    assign o_crc_result = r_crc_result;

    // Word Loop
    always_comb begin
        if ( i_crc_word_width[2:0] == 3'b000 ) begin
            d_word_max = (i_crc_word_width >> 3) - 1;
        end else begin
            d_word_max = (i_crc_word_width >> 3);
        end
    end

    always_ff @(posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_word_max <= '0;
        end else if ( s_word_max_en ) begin
            r_word_max <= d_word_max;
        end
    end

    assign d_word_loop_cnt = s_word_loop_rst
                                ? '0
                                : r_word_loop_cnt + 1;

    assign s_word_loop_done = r_word_loop_cnt == r_word_max
                                ? 1'b1
                                : 1'b0;

    always_ff @(posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            r_word_loop_cnt <= '0;
        end else if ( s_word_loop_en ) begin
            r_word_loop_cnt <= d_word_loop_cnt;
        end
    end

    // CRC FSM
    always_ff @(posedge clk_sys or posedge rst ) begin
        if ( rst ) begin
            curr_state <= ST_CRC_IDLE;
        end else begin
            curr_state <= next_state;
        end
    end

    always_comb begin
        next_state = curr_state;
        case ( curr_state )
            ST_CRC_IDLE :
            begin
                if ( i_crc_req ) begin
                    next_state = ST_CRC_SET_ADDR;
                end
            end

            ST_CRC_SET_ADDR :
            begin
                next_state = ST_CRC_READ_SET;
            end

            ST_CRC_READ_SET :
            begin
                next_state = ST_CRC_READ;
            end

            ST_CRC_READ :
            begin
                next_state = ST_CRC_STORE;
            end

            ST_CRC_STORE :
            begin
                next_state = ST_CRC_WORD_LOOP;
            end

            ST_CRC_WORD_LOOP :
            begin
                if ( s_word_loop_done ) begin
                    if ( i_addrcnt_atmax ) begin
                        next_state = ST_CRC_DONE;
                    end else begin
                        next_state = ST_CRC_READ_SET;
                    end
                end
            end

            ST_CRC_DONE :
            begin
                if ( ! i_crc_req ) begin
                    next_state = ST_CRC_IDLE;
                end
            end
        endcase
    end

    always_comb begin
        s_word_max_en       = 1'b0;
        o_addrcnt_en        = 1'b0;
        s_word_loop_en      = 1'b0;
        o_crc_cs            = 1'b0;
        o_rdata_reg_en      = 1'b0;
        o_rdata_reg_shr8    = 1'b0;
        s_crc_result_en     = 1'b0;
        s_crc_result_init   = 1'b0;
        o_crc_gnt           = 1'b0;
        s_word_loop_rst     = 1'b0;
        case ( curr_state )
            ST_CRC_IDLE :
            begin
                s_word_max_en       = 1'b1;
                s_word_loop_en      = 1'b1;
                s_word_loop_rst     = 1'b1;
            end

            ST_CRC_SET_ADDR :
            begin
                s_crc_result_en     = 1'b1;
                s_crc_result_init   = 1'b1;
            end

            ST_CRC_READ_SET :
            begin
                o_crc_cs            = 1'b1;
            end

            ST_CRC_READ :
            begin
            end

            ST_CRC_STORE :
            begin
                o_rdata_reg_en      = 1'b1;
                o_addrcnt_en        = 1'b1;
                s_word_loop_en      = 1'b1;
                s_word_loop_rst     = 1'b1;
            end

            ST_CRC_WORD_LOOP :
            begin
                s_word_loop_en      = 1'b1;
                o_rdata_reg_en      = 1'b1;
                o_rdata_reg_shr8    = 1'b1;
                s_crc_result_en     = 1'b1;
            end

            ST_CRC_DONE :
            begin
                o_crc_gnt           = 1'b1;
            end

        endcase
    end

endmodule