/**************************************************************************************************
* SPECT DTPH - Intermediate Register
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* 512-bit register to store intermediate values or results of ALU "spect_alu".
* Control signals:
*   * mode - select write mode - irwm_{32, 256, 512}. (irwm = intermediate register write mode)
*   * wws - write word select - 16-bit vector, where each bit works as word write enable.
*     The interpretation depends on the selected write mode. More info below.
*   * rws - read word select - 1 bit, select 256-bit output value:
*      '0' = low = (255:0)
*      '1' = high = (511:256)
*
* Register can operate in 3 write modes:
*   * 32 bit: "i_intr_reg_ctrl.mode" = irwm_32
*       + Only 32 LSBs of "i_intr_reg_val" are considered and are written to the selected 32-bit word of
*         "r_intr" by "i_intr_reg_ctrl.wws".
*       + (31:0)    = word0  ... write enable on i_intr_reg_ctrl.wws(0)
*         (63:32)   = word1  ... write enable on i_intr_reg_ctrl.wws(1)
*          . . .
*         (255:248) = word7 ... write enable on i_intr_reg_ctrl.wws(7)
*   * 256 bit:
*       + Only 256 LSBs of "i_intr_reg_val" are considered and are written to the selected 256-bit word of
*         "r_intr" by "i_intr_reg_ctrl.wws".
*       + (255:0)   = word0 ... write enable on i_intr_reg_ctrl.wws(0)
*         (511:256) = word1 ... write enable on i_intr_reg_ctrl.wws(8)
*   * 512 bit:
*       + All bits of "i_intr_reg_val" are considered; write enable is on i_intr_reg_ctrl.wws(0).
*
**************************************************************************************************/

module spect_intermediate_reg
    import spect_pkg::*;
    import spect_dtph_pkg::*;
(
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic                clk_sys             ,
    input  logic                rst                 ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Data Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [511:0]        i_intr_reg_val      ,
    output logic [255:0]        o_intr_reg_val      ,

    input  intr_reg_ctrl_ret_t  i_intr_reg_ctrl     ,

    input  logic                i_intr_reg_prchg_en ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Rubbish Input
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [31:0]         rubbish
);

    logic [511:0] r_intr;
    logic [511:0] d_intr;

    always_comb begin : d_proc
        if (i_intr_reg_prchg_en) begin
            for (int I = 0; I < 16; I++) begin
                d_intr[(I*32) +: 32] = rubbish;
            end
        end
        else begin
            d_intr = i_intr_reg_val;
        end
    end

    // Intermediate Register
    always_ff @( posedge clk_sys or posedge rst ) begin : intermediate_reg_proc
        if (rst) begin
            r_intr <= '0;
        end
        else begin
            case (i_intr_reg_ctrl.mode)
                // writing 32LSBs of d_intr to each selected 32 bit word
                // only for lower 8 32 bit words
                irwm_32: begin
                    for (int I = 0; I < 8; I++) begin
                        if (i_intr_reg_ctrl.wws[I] == 1'b1) begin
                            r_intr[(I*32) +: 32] <= d_intr[31:0];
                        end
                    end
                end

                // writing 256LSBs of d_intr to each selected 256 bit word
                irwm_256: begin
                    if (i_intr_reg_ctrl.wws[0] == 1'b1) begin
                        r_intr[255:0] <= d_intr[255:0];
                    end
                    if (i_intr_reg_ctrl.wws[8] == 1'b1) begin
                        r_intr[511:256] <= d_intr[255:0];
                    end
                end

                // writing all 512 bits of d_intr if 512bit word0 is selected
                irwm_512: begin
                    if (i_intr_reg_ctrl.wws[0] == 1'b1) begin
                        r_intr <= d_intr;
                    end
                end
            endcase
        end
    end

    // OUTPUT ASSIGN
    // Pass to output 256 MSBs or LSBs determined by rws (read word select).
    always_comb begin : ouput_proc
        if (i_intr_reg_ctrl.rws == 1'b0) begin
            o_intr_reg_val = r_intr[255:0];
        end
        else begin
            o_intr_reg_val = r_intr[511:256];
        end
    end

endmodule