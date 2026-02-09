/**************************************************************************************************
* CPU Subsystem Memory read logic. Implements
*   - Integration bits processing
*   - Registering of RAM memory outputs to avoid long timing paths.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module cpuss_memories_read_logic import cpuss_pkg::*; (
    input  logic                                    clk_sys_memories,
    input  logic                                    rst,

    // Instruction ROM
    input  logic                                    i_instr_rom_read,
    input  logic [C_CPUSS_BUS_WITH_INTG_WIDTH-1:0]  i_instr_rom_data_out,
    output logic [C_CPUSS_BUS_WIDTH-1:0]            o_instr_rom_data_out,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]      o_instr_rom_data_out_intg,

    // Instruction RAM
    input  logic                                    i_instr_ram_write,
    input  logic                                    i_instr_ram_read,
    output logic                                    o_instr_ram_dirty_bit,
    input  logic [C_CPUSS_BYTE_CNT-1:0]             i_instr_ram_byte_enable,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]            i_instr_ram_data_out,
    output logic [C_CPUSS_BUS_WIDTH-1:0]            o_instr_ram_data_out,
    input  logic [C_CPUSS_DATA_INTG_WIDTH:0]        i_instr_ram_data_out_intg,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]      o_instr_ram_data_out_intg,

    // Data RAM
    input  logic                                    i_data_ram_write,
    input  logic                                    i_data_ram_read,
    output logic                                    o_data_ram_dirty_bit,
    input  logic [C_CPUSS_BYTE_CNT-1:0]             i_data_ram_byte_enable,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]            i_data_ram_data_out,
    output logic [C_CPUSS_BUS_WIDTH-1:0]            o_data_ram_data_out,
    input  logic [C_CPUSS_DATA_INTG_WIDTH:0]        i_data_ram_data_out_intg,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]      o_data_ram_data_out_intg
);

    // Instruction ROM signals
    logic                                           instr_rom_read_q;
    logic                                           instr_rom_read_q_q;
    logic [C_CPUSS_BUS_WITH_INTG_WIDTH-1:0]         instr_rom_data_out_q;

    // Instruction RAM signals
    logic                                           instr_ram_read_q;
    logic                                           instr_ram_read_q_q;
    logic [C_CPUSS_BUS_WIDTH-1:0]                   instr_ram_data_out_q;
    logic [C_CPUSS_DATA_INTG_WIDTH:0]               instr_ram_data_out_intg_q;
    logic [C_CPUSS_BUS_WITH_INTG_WIDTH-1:0]         instr_ram_data_out_intg_local;

    // Data RAM signals
    logic                                           data_ram_read_q;
    logic                                           data_ram_read_q_q;
    logic [C_CPUSS_BUS_WIDTH-1:0]                   data_ram_data_out_q;
    logic [C_CPUSS_DATA_INTG_WIDTH:0]               data_ram_data_out_intg_q;
    logic [C_CPUSS_BUS_WITH_INTG_WIDTH-1:0]         data_ram_data_out_intg_local;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Queued Read request
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_memories or posedge rst)
    begin
        if (rst) begin
            instr_rom_read_q    <= 1'b0;
            instr_rom_read_q_q  <= 1'b0;
            instr_ram_read_q    <= 1'b0;
            instr_ram_read_q_q  <= 1'b0;
            data_ram_read_q     <= 1'b0;
            data_ram_read_q_q   <= 1'b0;
        end else begin
            instr_rom_read_q    <= i_instr_rom_read;
            instr_rom_read_q_q  <= instr_rom_read_q;
            instr_ram_read_q    <= i_instr_ram_read && ~i_instr_ram_write;
            instr_ram_read_q_q  <= instr_ram_read_q;
            data_ram_read_q     <= i_data_ram_read && ~i_data_ram_write;
            data_ram_read_q_q   <= data_ram_read_q;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registered RAM memories outputs
    //
    // Need to sample one clock cycle after read was active to sample output data when valid on
    // RAM output.
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_memories or posedge rst)
    begin
        if (rst) begin
            instr_ram_data_out_q      <= '0;
            data_ram_data_out_q       <= '0;
            instr_rom_data_out_q      <= {C_ECC_ZERO_DATA, 32'h00000000};
            instr_ram_data_out_intg_q <= C_ECC_ZERO_DATA;
            data_ram_data_out_intg_q  <= C_ECC_ZERO_DATA;
        end else begin

            if (instr_ram_read_q) begin
                instr_ram_data_out_q <= i_instr_ram_data_out;
                instr_ram_data_out_intg_q <= i_instr_ram_data_out_intg;
            end

            if (data_ram_read_q) begin
                data_ram_data_out_q <= i_data_ram_data_out;
                data_ram_data_out_intg_q <= i_data_ram_data_out_intg;
            end

            if (instr_rom_read_q) begin
                instr_rom_data_out_q <= i_instr_rom_data_out;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Recalculate integration bits on RAM read data
    ///////////////////////////////////////////////////////////////////////////////////////////////

    prim_secded_inv_39_32_enc prim_secded_inv_39_32_enc_instruction_ram_inst(
        .data_i (instr_ram_data_out_q),
        .data_o (instr_ram_data_out_intg_local)
    );

    prim_secded_inv_39_32_enc prim_secded_inv_39_32_enc_data_ram_inst(
        .data_i (data_ram_data_out_q),
        .data_o (data_ram_data_out_intg_local)
    );

    assign o_instr_rom_data_out_intg = instr_rom_data_out_q[38:32];
    assign o_instr_rom_data_out      = instr_rom_data_out_q[31:0];

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Bit 7 of "integ" byte is held as "valid" bit. If RAM is written by a 32-bit access, the
    // whole word is updated, ECC is recalculated and stored to 5-th byte. "valid" bit is set to
    // indicate that ECC in the memory is correct. If RAM is written by non-32-bit access, the
    // "valid" bit is cleared, since getting correct ECC would require read-modify-write.
    // When a RAM is read, "valid" bit is checked. If set, then ECC from memory is used. Otherwise
    // locally recomputed ECC is used.
    //
    // Thus RAMs are ECC protected only for purely 32-bit accesses. This is the case for whole
    // Instruction RAM (FW is loaded to IRAM in 32-bit words). And for any manipulations in data
    // RAM that use uint32_t.
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign o_instr_ram_data_out_intg = (instr_ram_read_q_q && instr_ram_data_out_intg_q[7]) ?
                                        instr_ram_data_out_intg_q[6:0] : instr_ram_data_out_intg_local[38:32];
    assign o_instr_ram_data_out      = instr_ram_data_out_q;

    assign o_data_ram_data_out_intg  = (data_ram_read_q_q && data_ram_data_out_intg_q[7])  ?
                                        data_ram_data_out_intg_q[6:0] : data_ram_data_out_intg_local[38:32];
    assign o_data_ram_data_out       = data_ram_data_out_q;

    // Set dirty bit when non-32-bit access occurs. Thus the updated ECC is not valid, and upon
    // next such read, local recomputed integ will be used!
    assign o_data_ram_dirty_bit  = (i_data_ram_write  && i_data_ram_byte_enable  == 4'b1111) ? 1'b1 : 1'b0;
    assign o_instr_ram_dirty_bit = (i_instr_ram_write && i_instr_ram_byte_enable == 4'b1111) ? 1'b1 : 1'b0;

endmodule