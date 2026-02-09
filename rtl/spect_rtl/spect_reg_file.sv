/**************************************************************************************************
* SPECT - DTPH - Register File
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
*
* * Register File for SPECT datapath. Stores 32 256-bit values.
* * Is implemented as RAM with registered read.
*
* Reading process:
*   1. External system sets "i_address" to register number that it wants to read,
*      e. g. "00001" = r1, "01001" = r9, and sets "i_read" = '1'.
*   2. In the next cycle, content of the read register is available on "o_data".
*      In the same cycle, external system can already set new "i_address" and "i_read" = '1'.
*
* Storing process:
*   1. External system sets "i_address" to register number to store the value on "i_data"
*      and sets "i_write" = '1'.
*   2. On the next rising edge, the value on "i_data" is stored to the register on "i_address".
*
**************************************************************************************************/

module spect_reg_file (
    ///////////////////////////////////////////////////////////////////////////////////////////
    // Clock and Reset
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic            clk_sys         ,
    input  logic            rst             ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Register File Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [4:0]      i_address       ,
    input  logic            i_write         ,
    input  logic            i_read          ,
    input  logic [255:0]    i_data          ,
    output logic [255:0]    o_data          ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // Control and Test Inputs
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic            scram_init      ,
    input  logic            scram_en        ,
    input  logic            precharge_en    ,
    input  logic            scan_mode       ,
    input  logic [31:0]     rubbish         ,

    ///////////////////////////////////////////////////////////////////////////////////////////
    // MBIST Interface
    ///////////////////////////////////////////////////////////////////////////////////////////
    input  logic [1:0]      mbist_en        ,
    input  logic [1:0]      mbist_clk       ,
    input  logic [1:0]      mbist_cs        ,
    input  logic            mbist_write     ,
    input  logic [4:0]      mbist_addr      ,
    input  logic [127:0]    mbist_wdata     ,
    output logic [255:0]    mbist_rdata
);

    logic [4:0]     address_scram_mask;
    logic [4:0]     address_scram;

    logic [255:0]   data_in;
    logic           write;

    always_ff @( posedge clk_sys or posedge rst ) begin : address_scram_mask_reg_proc
        if (rst) begin
            address_scram_mask <= '0;
        end
        else if (scram_init) begin
            address_scram_mask <= rubbish[4:0];
        end
    end

    always_comb begin : precharge_proc
        if (precharge_en) begin
            for (int I = 0; I <= 7; I++) begin
                data_in[(I*32) +: 32] = rubbish;
            end
        end
        else begin
            data_in = i_data;
        end
    end

    assign write = i_write | precharge_en;

    assign address_scram = (scram_en == 1'b1) ? (i_address ^ address_scram_mask) : i_address;

    spect_reg_file_ram reg_file_ram_inst (
        .clk_sys         (clk_sys),
        .i_data          (data_in),
        .i_address       (address_scram),
        .i_write         (write),
        .i_read          (i_read),
        .o_data          (o_data),
        .scan_mode       (scan_mode),
        .mbist_en        (mbist_en),
        .mbist_clk       (mbist_clk),
        .mbist_cs        (mbist_cs),
        .mbist_write     (mbist_write),
        .mbist_addr      (mbist_addr),
        .mbist_wdata     (mbist_wdata),
        .mbist_rdata     (mbist_rdata)
    );

endmodule