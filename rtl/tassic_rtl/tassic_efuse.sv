/**************************************************************************************************
* TASSIC - eFuse behavioral model
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module tassic_efuse (
        output logic            efuse_dout,
        input  logic            efuse_enb,
        input  logic            efuse_read,
        input  logic            efuse_program,
        input  logic [2:0]      efuse_addr,

        input  logic            scan_mode
    );


    /* signal declarations */
    /**********************************************************************************************/

    /* Auxilarly signals */
    logic [2:0]     A;
    logic           ENB;
    logic           READ;
    logic           PROGRAM;
    logic           DOUT;
    logic           VQPS;

    logic           clk_fpga;
    logic           reset_fpga;

    /* XPM signals */
    logic           xpm_din;
    logic           xpm_dout;
    logic           xpm_we;

    /* eFuse signals */
    logic           prepare_efuse_read;
    logic           efuse_read_internal;
    logic           efuse_program_internal;

    /**********************************************************************************************/
    /* Translate to original signal names */
    assign A = efuse_addr;
    assign ENB = efuse_enb;
    assign READ = efuse_read;
    assign PROGRAM = efuse_program;

    assign efuse_dout = DOUT;

    /* signal assignments */
    /**********************************************************************************************/
    assign xpm_din                  = 1'b1;
    assign xpm_we                   = efuse_program_internal;
    assign prepare_efuse_read       = (! ENB && READ && ! PROGRAM);
    assign efuse_program_internal   = (! ENB && ! READ && PROGRAM);
    /**********************************************************************************************/

    always_ff @(posedge clk_fpga or posedge reset_fpga) begin : read_access
        if (reset_fpga) begin
            efuse_read_internal <= 0;
        end else begin
            if (prepare_efuse_read) begin
                efuse_read_internal <= 1;
            end
            if (efuse_read_internal) begin
                DOUT       <= xpm_dout;
                efuse_read_internal <= 0;
            end
        end
    end

    ram_sp_reg_rd #(
        .G_DATA_WIDTH   (1),
        .G_DEPTH        (8),
        .G_ADDR_WIDTH   (3),
        .G_INIT         (1'h0)
    ) ram_sp_inst (
        .clk            (clk_fpga),
        .data_in        (xpm_din),
        .address        (A),
        .write          (xpm_we),
        .read           (1'b1),

        .data_out       (xpm_dout)
    );

endmodule