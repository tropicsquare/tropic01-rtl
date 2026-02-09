/**************************************************************************************************
* SPECT - DTPH - data and control selects within datapath
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* Contains all data-selections that are needed within the SPECT datapath "spect_cpu_dtph".
* Included selects:
* * "spect_intermediate_reg" input:
*   + from ALU - "spect_alu"
*   + from Memory Subsystem - "spect_mem_subsystem"
*   + from Register File - "spect_reg_file"
*   + Private Key from handshake
*   + Random value from handshake
*   + Immediate value from SPECT controller - "spect_cpu_ctrl"
*
* * "spect_intermediate_reg" control signals:
*   + from ALU - "spect_alu"
*   + from SPECT controller - "spect_cpu_ctrl"
*
* * 32-bit word from fetched value from Register File:
*   + word 0...7
*
* * "spect_alu" input:
*   + from Register File - "spect_reg_file"
*   + Immediate value from SPECT controller - "spect_cpu_ctrl"
*
**************************************************************************************************/

module spect_core_dtph_selects
    import spect_pkg::*;
    import spect_dtph_pkg::*;
    import spect_alu_pkg::*;
(
    ///////////////////////////////////////////////////////////////////////////////////////////
    // SELECT SIGNALS
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [2:0]              i_output_index          ,
    input  dtph_to_inter_reg_sel_t  i_to_inter_reg_select   ,
    input  dtph_inter_reg_ctrl_sel_t i_inter_reg_ctrl_select ,
    input  dtph_to_alu_sel_t        i_to_alu_select         ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // VALUES TO SELECT FROM
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [511:0]            i_from_alu              ,
    input  logic [31:0]             i_from_mem_subs         ,
    input  logic [255:0]            i_from_reg_file         ,
    input  logic [31:0]             i_kbus_rdata            ,
    input  logic [31:0]             i_rbus_rdata            ,
    input  logic [31:0]             i_emem_rdata            ,
    input  logic [11:0]             i_imd_val               ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // INTERMEDIATE REGISTER CONTROL SIGNALS
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  intr_reg_ctrl_ret_t      i_from_controller_ctrl  ,
    input  intr_reg_write_mode_t    i_from_alu_ctrl_mode    ,
    input  logic [1:0]              i_from_alu_ctrl_write   ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SELECTED VALUES AND CONTROL SIGNALS
    ///////////////////////////////////////////////////////////////////////////////////////////
    output intr_reg_ctrl_ret_t      o_inter_reg_ctrl        ,
    output logic [511:0]            o_to_inter_reg          ,
    output logic [255:0]            o_to_alu_b              ,
    output logic [255:0]            o_to_alu_m              ,
    output logic [31:0]             o_output_data
);

    // selection of "spect_intermediate_reg" input
    always_comb begin : to_inter_reg_select_proc
        o_to_inter_reg = '0;
        case (i_to_inter_reg_select)
            sel_in_from_alu:
                o_to_inter_reg = i_from_alu;
            sel_in_from_mem_subs: begin
                o_to_inter_reg[31:0] = i_from_mem_subs;
                o_to_inter_reg[511:32] = '0;
            end
            sel_in_from_reg_file: begin
                o_to_inter_reg[255:0] = i_from_reg_file;
                o_to_inter_reg[511:256] = '0;
            end
            sel_in_from_kbus: begin
                o_to_inter_reg[31:0] = i_kbus_rdata;
                o_to_inter_reg[511:32] = '0;
            end
            sel_in_from_rbus: begin
                o_to_inter_reg[31:0] = i_rbus_rdata;
                o_to_inter_reg[511:32] = '0;
            end
            sel_in_from_emem: begin
                o_to_inter_reg[31:0] = i_emem_rdata;
                o_to_inter_reg[511:32] = '0;
            end
            sel_in_immediate: begin
                o_to_inter_reg[11:0] = i_imd_val;
                o_to_inter_reg[511:12] = '0;
            end
            default: begin
                o_to_inter_reg = '0;
            end
        endcase
    end

    // selection of "spect_intermediate_reg" control signals
    always_comb begin : inter_reg_ctrl_select_proc
        o_inter_reg_ctrl = C_CLEAR_INTER_REG_CTRL;

        case (i_inter_reg_ctrl_select)
            sel_ctrl_from_controller:
                o_inter_reg_ctrl = i_from_controller_ctrl;
            sel_ctrl_from_alu: begin
                o_inter_reg_ctrl.mode = i_from_alu_ctrl_mode;
                o_inter_reg_ctrl.wws = '0;
                o_inter_reg_ctrl.wws[0] = i_from_alu_ctrl_write[0];
                o_inter_reg_ctrl.wws[8] = i_from_alu_ctrl_write[1];
                o_inter_reg_ctrl.rws = 1'b0;
            end
            default: begin
                o_inter_reg_ctrl = C_CLEAR_INTER_REG_CTRL;
            end
        endcase
    end

    // selection of word to pass as output from "spect_reg_file" to mem. subsystem, kbus or rbus
    assign o_output_data = i_from_reg_file[32*i_output_index +: 32];

    // selection of "spect_alu" input
    always_comb begin : to_alu_select_proc
        o_to_alu_b = '0;
        o_to_alu_m = '0;

        case (i_to_alu_select)
            sel_to_alu_immediate: begin
                o_to_alu_b[255:12] = '0;
                o_to_alu_b[11:0] = i_imd_val;
                o_to_alu_m = i_from_reg_file;
            end
            sel_to_alu_scb_mask: begin
                o_to_alu_b = i_from_reg_file | C_SCBLD_RNG_MASK;
                o_to_alu_m = i_from_reg_file;
            end
            sel_to_alu_p25519: begin
                o_to_alu_b = i_from_reg_file;
                o_to_alu_m = C_P_25519;
            end
            sel_to_alu_p256: begin
                o_to_alu_b = i_from_reg_file;
                o_to_alu_m = C_P_256;
            end
            sel_to_alu_from_reg_file: begin
                o_to_alu_b = i_from_reg_file;
                o_to_alu_m = i_from_reg_file;
            end
            default: begin
                o_to_alu_b = '0;
                o_to_alu_m = '0;
            end
        endcase
    end

endmodule