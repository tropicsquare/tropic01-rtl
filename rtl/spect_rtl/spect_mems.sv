/**************************************************************************************************
* SPECT - Memory Subsystem - Memories
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
*  * Instantiate SPECT Memories.
*  * Implements logic for memories access rights.
*  * Implements handshake with AHB Interface (ahb_to_mem_subs).
*
**************************************************************************************************/

module spect_mems 
    import spect_pkg::*;
#(
    parameter        G_CONST_ROM_PATH           = "",
    parameter int    G_INST_RAM_ADDR_WIDTH      = C_INST_RAM_ADDR_WIDTH
) (
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               clk_sys,
    input   logic                               rst,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // SPECT Core Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               i_spect_read,
    input   logic                               i_spect_write,
    input   logic                               i_spect_inst_read,
    input   logic [C_ADDR_WIDTH-1 : 0]          i_spect_addr,
    input   logic [G_INST_RAM_ADDR_WIDTH-1 : 0] i_spect_inst_addr,
    output  logic [31:0]                        o_instruction,

    input   logic [31:0]                        i_dtph_data,
    output  logic [31:0]                        o_dtph_data,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // RAM Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic [C_ADDR_WIDTH-1 : 0]          i_mems_address,
    input   logic                               i_mems_write,
    input   logic                               i_mems_read,
    input   logic [31:0]                        i_mems_write_data,
    output  logic [31:0]                        o_mems_read_data,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Handshake Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               i_mems_req,
    output  logic                               o_mems_gnt,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // DFT
    ///////////////////////////////////////////////////////////////////////////////////////////
    input   logic                               scan_mode,
    input   logic [3:0]                         mbist_en,
    input   logic [3:0]                         mbist_clk,
    input   logic [3:0]                         mbist_cs,
    input   logic                               mbist_write,
    input   logic [C_MBIST_ADDR_WIDTH-1 : 0]    mbist_addr,
    input   logic [31:0]                        mbist_wdata,
    output  logic [127:0]                       mbist_rdata
);

    typedef enum logic [1:0] {
        ST_MEMS_IDLE,
        ST_MEMS_TRANSACTION,
        ST_MEMS_GNT
    } state_t;

    state_t curr_state;
    state_t next_state;

    typedef enum logic [1:0] {
        sel_const_data,
        sel_data_ram_in,
        sel_none
    } spect_dtph_data_sel_t;

    spect_dtph_data_sel_t                   d_spect_dtph_data_sel;
    spect_dtph_data_sel_t                   r_spect_dtph_data_sel;

    // R/W signal gate
    logic                                   s_rw;
    logic                                   mems_read;
    logic                                   mems_write;

    logic                                   spect_addr_valid;
    logic                                   ahb_addr_valid;

    logic                                   spect_read_valid;
    logic                                   mems_read_valid;

    logic                                   spect_write_valid;
    logic                                   mems_write_valid;

    // INSTRUCTION RAM/ROM
    logic [G_INST_RAM_ADDR_WIDTH-3 : 0]     instr_address;
    logic                                   instr_write;
    logic                                   instr_read;
    logic [31:0]                            instr_data_i;
    logic [31:0]                            instr_data_o;

    logic                                   instr_read_ahb;

    // DATA RAM IN
    logic [C_DATA_RAM_IN_ADDR_WIDTH-1 : 0]  data_in_address;
    logic                                   data_in_write;
    logic                                   data_in_read;
    logic [31:0]                            data_in_data_i;
    logic [31:0]                            data_in_data_o;

    logic                                   data_in_write_spect;
    logic                                   data_in_write_ahb;

    // DATA RAM OUT
    logic [C_DATA_RAM_OUT_ADDR_WIDTH-1 : 0] data_out_address;
    logic                                   data_out_write;
    logic                                   data_out_read;
    logic [31:0]                            data_out_data_i;
    logic [31:0]                            data_out_data_o;

    // CONST ROM
    logic [C_CONST_ROM_ADDR_WIDTH-1 : 0]    const_address;
    logic                                   const_read;
    logic [31:0]                            const_data_out;

    logic                                   const_read_spect;
    logic                                   const_read_ahb;

    // MBIST
    logic [31:0]                            mbist_rdata_instr_ram;
    logic [31:0]                            mbist_rdata_data_ram_in;
    logic [31:0]                            mbist_rdata_data_ram_out;
    logic [31:0]                            mbist_rdata_const_rom;

    // OTHERS
    logic [3:0]                             spect_cs;
    logic [3:0]                             ahb_cs;

    logic [C_ADDR_WIDTH-3 : 0]              spect_addr_shift;
    logic [C_ADDR_WIDTH-3 : 0]              ahb_addr_shift;

    logic                                   d_mems_gnt;
    logic                                   r_mems_gnt;

    logic [31:0]                            d_mems_rdata;
    logic [31:0]                            r_mems_rdata;

    logic                                   s_sample_trans;
    logic                                   d_mems_out_en;
    logic                                   r_mems_out_en;

    // INSTRUCTION RAM
    spect_instr_ram instr_ram_inst (
        .clk_sys        (clk_sys                                    ),
        .i_address      (instr_address                              ),
        .i_write        (instr_write                                ),
        .i_read         (instr_read                                 ),
        .i_data         (instr_data_i                               ),
        .o_data         (instr_data_o                               ),
        .scan_mode      (scan_mode                                  ),
        // MBIST port
        .mbist_en       (mbist_en[0]                                ),
        .mbist_clk      (mbist_clk[0]                               ),
        .mbist_cs       (mbist_cs[0]                                ),
        .mbist_write    (mbist_write                                ),
        .mbist_addr     (mbist_addr[C_INST_RAM_ADDR_WIDTH-1 : 0]    ),
        .mbist_wdata    (mbist_wdata                                ),
        .mbist_rdata    (mbist_rdata_instr_ram                      )
    );

    // DATA RAM IN
    spect_data_ram_in data_ram_in_inst (
        .clk_sys        (clk_sys                                    ),
        .i_address      (data_in_address                            ),
        .i_write        (data_in_write                              ),
        .i_read         (data_in_read                               ),
        .i_data         (data_in_data_i                             ),
        .o_data         (data_in_data_o                             ),
        .scan_mode      (scan_mode                                  ),
        // MBIST port
        .mbist_en       (mbist_en[1]                                ),
        .mbist_clk      (mbist_clk[1]                               ),
        .mbist_cs       (mbist_cs[1]                                ),
        .mbist_write    (mbist_write),
        .mbist_addr     (mbist_addr[C_DATA_RAM_IN_ADDR_WIDTH-1 : 0] ),
        .mbist_wdata    (mbist_wdata                                ),
        .mbist_rdata    (mbist_rdata_data_ram_in                    )
    );

    // DATA RAM OUT
    spect_data_ram_out data_ram_out_inst (
        .clk_sys        (clk_sys                                    ),
        .i_address      (data_out_address                           ),
        .i_write        (data_out_write                             ),
        .i_read         (data_out_read                              ),
        .i_data         (data_out_data_i                            ),
        .o_data         (data_out_data_o                            ),
        .scan_mode      (scan_mode                                  ),
        // MBIST port
        .mbist_en       (mbist_en[2]                                ),
        .mbist_clk      (mbist_clk[2]                               ),
        .mbist_cs       (mbist_cs[2]                                ),
        .mbist_write    (mbist_write                                ),
        .mbist_addr     (mbist_addr[C_DATA_RAM_OUT_ADDR_WIDTH-1 : 0]),
        .mbist_wdata    (mbist_wdata                                ),
        .mbist_rdata    (mbist_rdata_data_ram_out                   )
    );

    // CONSTANTS ROM
    spect_const_rom #(
        .G_CONST_ROM_PATH (G_CONST_ROM_PATH)
    ) const_rom_inst (
        .clk_sys        (clk_sys                                    ),
        .i_address      (const_address                              ),
        .i_read         (const_read                                 ),
        .o_data         (const_data_out                             ),
        .scan_mode      (scan_mode                                  ),
        // MBIST port
        .mbist_en       (mbist_en[3]                                ),
        .mbist_clk      (mbist_clk[3]                               ),
        .mbist_cs       (mbist_cs[3]                                ),
        .mbist_addr     (mbist_addr[C_CONST_ROM_ADDR_WIDTH-1 : 0]   ),
        .mbist_rdata    (mbist_rdata_const_rom                      )
    );

    // Combine MBIST RDATA
    assign mbist_rdata = {
        mbist_rdata_const_rom,      // 127:96
        mbist_rdata_data_ram_out,   // 95:64
        mbist_rdata_data_ram_in,    // 63:32
        mbist_rdata_instr_ram       // 31:0
    };

    // 4 MSBs of the address are always unique for one of the memories and are used as
    // "chip select"
    assign spect_cs = i_spect_addr   [C_ADDR_WIDTH-1 : C_ADDR_WIDTH-4];
    assign ahb_cs   = i_mems_address [C_ADDR_WIDTH-1 : C_ADDR_WIDTH-4];

    assign ahb_addr_valid =
        ((ahb_cs == C_DATA_RAM_OUT_ADDR) && (i_mems_address[11:9] == 3'b000))   || // Check Data RAM Out
        ((ahb_cs == C_DATA_RAM_IN_ADDR)  && (i_mems_address[11]   == 1'b0  ))   || // Check Data RAM In
        ((ahb_cs == C_CONST_ROM_ADDR)    && (i_mems_address[11]   == 1'b0  ))   || // Check Const ROM
        ((ahb_cs == 4'h8 || ahb_cs == 4'h9 || ahb_cs == 4'hA));                    // Check Instr RAM

    assign spect_addr_valid =
        ((spect_cs == C_DATA_RAM_OUT_ADDR) && (i_spect_addr[11:9] == 3'b000))   ||
        ((spect_cs == C_DATA_RAM_IN_ADDR)  && (i_spect_addr[11]   == 1'b0  ))   ||
        ((spect_cs == C_CONST_ROM_ADDR)    && (i_spect_addr[11]   == 1'b0  ));

    assign spect_addr_shift = i_spect_addr   [C_ADDR_WIDTH-1 : 2];
    assign ahb_addr_shift   = i_mems_address [C_ADDR_WIDTH-1 : 2];

    // Read/Write gate
    assign mems_read  = i_mems_read  & s_rw;
    assign mems_write = i_mems_write & s_rw;

    assign spect_read_valid = i_spect_read & spect_addr_valid;
    assign mems_read_valid  = mems_read    & ahb_addr_valid;

    assign spect_write_valid = i_spect_write & spect_addr_valid;
    assign mems_write_valid  = mems_write    & ahb_addr_valid;

    // Constants ROM Inputs ///////////////////////////////////////////////////////////////////
    assign const_address = i_spect_read
                           ? spect_addr_shift   [C_CONST_ROM_ADDR_WIDTH-1 : 0]
                           : ahb_addr_shift     [C_CONST_ROM_ADDR_WIDTH-1 : 0];

    assign const_read_spect = spect_read_valid && (spect_cs == C_CONST_ROM_ADDR);
    assign const_read_ahb   = mems_read_valid  && (ahb_cs   == C_CONST_ROM_ADDR);
    assign const_read = const_read_spect | const_read_ahb;

    // Instruction RAM Inputs /////////////////////////////////////////////////////////////////
    assign instr_address = i_spect_inst_read
                           ? i_spect_inst_addr [G_INST_RAM_ADDR_WIDTH-1 : 2]  // Shifted right by 2 bits
                           : i_mems_address    [G_INST_RAM_ADDR_WIDTH-1 : 2]; // Shifted right by 2 bits

    assign instr_read_ahb = ahb_cs[3] & mems_read_valid;

    assign instr_read = i_spect_inst_read | instr_read_ahb;

    assign instr_write = (ahb_cs[3] & ahb_addr_valid)
                            ? mems_write
                            : 1'b0;

    assign instr_data_i = i_mems_write_data;

    // Data RAM Out Inputs ////////////////////////////////////////////////////////////////////
    assign data_out_write = spect_write_valid && (spect_cs == C_DATA_RAM_OUT_ADDR);

    assign data_out_read = mems_read_valid && (ahb_cs == C_DATA_RAM_OUT_ADDR);

    assign data_out_data_i = i_dtph_data;

    assign data_out_address = ((spect_cs == C_DATA_RAM_OUT_ADDR) && i_spect_write)
                                ? spect_addr_shift [C_DATA_RAM_OUT_ADDR_WIDTH-1 : 0]
                                : ahb_addr_shift   [C_DATA_RAM_OUT_ADDR_WIDTH-1 : 0];

    // Data Ram In Inputs /////////////////////////////////////////////////////////////////////
    assign data_in_address = ((spect_cs == C_DATA_RAM_IN_ADDR) && (i_spect_write || i_spect_read) )
                                ? spect_addr_shift [C_DATA_RAM_IN_ADDR_WIDTH-1 : 0]
                                : ahb_addr_shift   [C_DATA_RAM_IN_ADDR_WIDTH-1 : 0];

    assign data_in_data_i = ((spect_cs == C_DATA_RAM_IN_ADDR) && i_spect_write)
                                ? i_dtph_data
                                : i_mems_write_data;

    assign data_in_write_spect = spect_write_valid && (spect_cs == C_DATA_RAM_IN_ADDR);
    assign data_in_write_ahb   = mems_write_valid  && (ahb_cs   == C_DATA_RAM_IN_ADDR);

    assign data_in_write = data_in_write_spect | data_in_write_ahb;

    assign data_in_read = spect_read_valid && (spect_cs == C_DATA_RAM_IN_ADDR);

    // Data to External Read Data Selection //////////////////////////////////////////////////
    assign d_mems_out_en = data_out_read | instr_read | const_read;

    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            r_mems_out_en <= 1'b0;
        end
        else if (s_sample_trans) begin
            r_mems_out_en <= d_mems_out_en;
        end
    end

    // SPECT Data Select Register ///////////////////////////////////////////////////////////
    always_comb begin
        if (const_read) begin
            d_spect_dtph_data_sel = sel_const_data;
        end
        else if (data_in_read) begin
            d_spect_dtph_data_sel = sel_data_ram_in;
        end
        else begin
            d_spect_dtph_data_sel = sel_none;
        end
    end

    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            r_spect_dtph_data_sel <= sel_none;
        end
        else if (i_spect_read) begin
            r_spect_dtph_data_sel <= d_spect_dtph_data_sel;
        end
    end

    // Data to SPECT Core Selection ///////////////////////////////////////////////////////////
    always_comb begin
        case (r_spect_dtph_data_sel)
            sel_const_data  : o_dtph_data = const_data_out;
            sel_data_ram_in : o_dtph_data = data_in_data_o;
            default         : o_dtph_data = '0;
        endcase
    end

    assign o_instruction = instr_data_o;

    // Handshake Registers ////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin : gnt_reg_proc
        if (rst) begin
            r_mems_gnt <= 1'b0;
        end
        else begin
            r_mems_gnt <= d_mems_gnt;
        end
    end

    assign o_mems_gnt = r_mems_gnt;

    always_comb begin : d_mems_rdata_assign
        if (r_mems_out_en) begin
            case (ahb_cs)
                C_DATA_RAM_OUT_ADDR : d_mems_rdata = data_out_data_o;
                C_CONST_ROM_ADDR    : d_mems_rdata = const_data_out;
                4'h8, 4'h9, 4'hA    : d_mems_rdata = instr_data_o;
                default             : d_mems_rdata = '0;
            endcase
        end
        else begin
            d_mems_rdata = '0;
        end
    end

    always_ff @(posedge clk_sys or posedge rst) begin : rdata_reg_proc
        if (rst) begin
            r_mems_rdata <= '0;
        end else begin
            r_mems_rdata <= d_mems_rdata;
        end
    end

    assign o_mems_read_data = r_mems_rdata;

    // Handshake FSM //////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys or posedge rst) begin : state_reg_proc
        if (rst) begin
            curr_state <= ST_MEMS_IDLE;
        end
        else begin
            curr_state <= next_state;
        end
    end

    always_comb begin : fsm_transition_proc
        next_state = curr_state;

        case (curr_state)
            ST_MEMS_IDLE : begin
                if (i_mems_req) begin
                    next_state = ST_MEMS_TRANSACTION;
                end
            end

            ST_MEMS_TRANSACTION : begin
                next_state = ST_MEMS_GNT;
            end

            ST_MEMS_GNT : begin
                if (! i_mems_req) begin
                    next_state = ST_MEMS_IDLE;
                end
            end

            default : begin
                next_state = ST_MEMS_IDLE;
            end
        endcase
    end

    always_comb begin : fsm_output_proc
        case (curr_state)
            ST_MEMS_IDLE : begin
                s_rw            = 1'b0;
                d_mems_gnt      = 1'b0;
                s_sample_trans  = 1'b0;
            end

            ST_MEMS_TRANSACTION : begin
                s_rw            = 1'b1;
                d_mems_gnt      = 1'b0;
                s_sample_trans  = 1'b1;
            end

            ST_MEMS_GNT : begin
                s_rw            = 1'b0;
                d_mems_gnt      = 1'b1;
                s_sample_trans  = 1'b0;
            end

            default : begin
                s_rw            = 1'b0;
                d_mems_gnt      = 1'b0;
                s_sample_trans  = 1'b0;
            end
        endcase
    end

endmodule