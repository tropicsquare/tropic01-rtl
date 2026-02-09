/**************************************************************************************************
* TPDI - ts_tpdi_rw_ctrl
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module tpdi_rw_ctrl #(
    parameter G_TPDI_BUS_WIDTH    = 32,
    parameter G_TPDI_ADDR_WIDTH   = 32
    )(

    // Clocks and resets
        input  logic                            clk_sys,
        input  logic                            rst,

    // Asynchronous inputs of RX data
        input  logic                            tpdi_word_ready_cdc,
        input  logic [31:0]                     tpdi_rx_word,
        input  logic                            tpdi_csn_clk_sys,
    //Output to TX part
        output                                  tpdi_read_en_cdc,
    // output to LSU interface
        output logic [G_TPDI_BUS_WIDTH-1:0]     tpdi_lsu_wdata,
        output logic [G_TPDI_ADDR_WIDTH-1:0]    tpdi_lsu_addr,
    // LSU interface Command signals
        output logic                            tpdi_do_lsu_read,
        output logic                            tpdi_do_lsu_write,
        output logic                            tpdi_single_read,
        input  logic                            tpdi_lsu_read_done,
        input  logic                            tpdi_lsu_write_done,
        input  logic                            tpdi_lsu_gnt,
        input  logic                            tpdi_lsu_rvalid
    );

    //Resynchronized byte ready signal
    logic                                       tpdi_word_ready_sys_clk;

    //Capture registers
    logic [7:0]                                 tpdi_cmd_reg;
    logic                                       tpdi_cmd_reg_valid_reg;
    //cmd reg to ctrl signals
    logic                                       tpdi_cmd_read;
    logic                                       tpdi_cmd_write;
    //Address registers
    logic [31:0]                                tpdi_addr_reg;
    logic [31:0]                                tpdi_addr_inc4;

    // Flag for first write to not increment address in stream mode
    logic                                       tdpi_addr_loaded;

    //Data registers
    logic [31:0]                                tpdi_data_reg;

    //LSU cmd signals with handshake
    logic                                       tpdi_do_read;
    logic                                       tpdi_do_write;


    //Phase counter (Command, Address, dummy and data phase)
    logic [1:0]                                 tpdi_current_word_captured;
    logic [1:0]                                 tpdi_current_word_captured_nxt;

    //Edge_detector signals
    logic                                       tpdi_word_ready_clk_sys_reg;
    logic                                       tpdi_word_ready_edge;

    localparam
        PNTR_CMD            = 2'h0,
        PNTR_ADDR           = 2'h1,
        PNTR_DUMMY          = 2'h2,
        PNTR_DATA           = 2'h3;

    sig_sync #(
        .G_RESET_VALUE(1'b0)
        )
    i_tpdi_word_ready_resync (
        .clk(clk_sys),
        .rst(rst),
        .data_in(tpdi_word_ready_cdc),
        .data_out(tpdi_word_ready_sys_clk)
    );

    //Edge detector, captures posedge on tpdi_word_ready_sys_clk signal
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            tpdi_word_ready_clk_sys_reg <= 0;
        end else begin
            tpdi_word_ready_clk_sys_reg <= tpdi_word_ready_sys_clk;
        end
    end

    always_comb begin
        if (tpdi_word_ready_sys_clk && !tpdi_word_ready_clk_sys_reg) begin
            tpdi_word_ready_edge = 1'b1;
        end else begin
            tpdi_word_ready_edge = 1'b0;
        end
    end

    //Phase counter
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            tpdi_current_word_captured          <= PNTR_CMD;    
        end else begin
            if (tpdi_csn_clk_sys) begin
                tpdi_current_word_captured      <= PNTR_CMD;
            end else 
            if ((tpdi_current_word_captured != PNTR_DATA) && tpdi_word_ready_edge) begin 
                tpdi_current_word_captured      <= tpdi_current_word_captured_nxt;    
            end
        end 
    end 

    always_comb begin
        tpdi_current_word_captured_nxt          = tpdi_current_word_captured + 'h1;    
    end 

    //Asynchronous data capture to sys_clk:

    //---------------------------------------------------------------------------------
    //command capture
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
           tpdi_cmd_reg <= 8'h00;
        end else begin
           if ((tpdi_current_word_captured == PNTR_CMD) && tpdi_word_ready_edge) begin
                tpdi_cmd_reg <= tpdi_rx_word[7:0];
           end
       end
    end

    //command content loaded flag
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
           tpdi_cmd_reg_valid_reg <= 1'h0;
        end else begin
            if (tpdi_csn_clk_sys && (!( tpdi_do_read | tpdi_do_write))) begin
                tpdi_cmd_reg_valid_reg <= 1'h0;
            end else if ((tpdi_current_word_captured == PNTR_CMD) && tpdi_word_ready_edge) begin
                tpdi_cmd_reg_valid_reg <= 1'h1;
            end
        end
    end

    //command signals decode to internal signals
    //tpdi_cmd_reg [0] selects read or write, read is selected if this bit field is high
    //read
    assign tpdi_cmd_read = tpdi_cmd_reg_valid_reg & tpdi_cmd_reg[0];
    //write
    assign tpdi_cmd_write = tpdi_cmd_reg_valid_reg & !tpdi_cmd_reg[0];


    //---------------------------------------------------------------------------------
    //Address capture
    //[31:00] tpdi_addr_reg
    always_ff @(posedge clk_sys or posedge rst) begin
       if (rst) begin
           tpdi_addr_reg                    <= 32'h00000000;
           //Flag for first write to not increment address in stream mode
       end else begin
            if ((tpdi_current_word_captured == PNTR_ADDR) && tpdi_word_ready_edge) begin
                tpdi_addr_reg               <= tpdi_rx_word;

            //address increment in case of stream mode 
            end else if ((tpdi_cmd_write || tpdi_cmd_read) && tpdi_lsu_gnt) begin
                tpdi_addr_reg               <= tpdi_addr_inc4; 
            end 
       end
    end

    always_comb begin
       tpdi_addr_inc4 = tpdi_addr_reg + 32'h00000004;
    end

    //----------------------------------------------------------------------------------
    //Data capture
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            tpdi_data_reg           <= 'h0;    
        end else begin
            if ((tpdi_current_word_captured == PNTR_DATA) && tpdi_word_ready_edge) begin
                tpdi_data_reg       <= tpdi_rx_word;    
            end
        end
    end 
    //------------------------------------------------------------------------------------

    //Address and data output
    assign tpdi_lsu_wdata   = tpdi_cmd_write ? tpdi_data_reg : 'h0;
    assign tpdi_lsu_addr    = tpdi_addr_reg;

    //Read and write outputs
    //do write
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            tpdi_do_write <= 1'b0;
        end else begin
            if ((tpdi_current_word_captured == PNTR_DATA) && tpdi_word_ready_edge && tpdi_cmd_write) begin
                tpdi_do_write <= 1'b1;
            end else if (tpdi_lsu_write_done) begin
                tpdi_do_write <= 1'b0;
            end
        end
    end

    //do read
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            tpdi_do_read <= 1'b0;
        end else begin
            //do read in single beat mode (used in stream mode as well)
            if ((tpdi_current_word_captured == PNTR_ADDR) &&
                tpdi_word_ready_edge &&
                tpdi_cmd_read)
            begin
                tpdi_do_read <= 1'b1;
            //do read in stream mode only (repetitive generation)
            end else if ((tpdi_current_word_captured_nxt == PNTR_DATA || 
                          tpdi_current_word_captured     == PNTR_DATA ) &&
                          tpdi_word_ready_edge &&
                          tpdi_cmd_read &&
                          !tpdi_cmd_reg[1])
            begin
                tpdi_do_read <= 1'b1;
            end else if (tpdi_lsu_read_done)
            begin
                tpdi_do_read <= 1'b0;
            end
        end
    end

    assign tpdi_do_lsu_read     = tpdi_do_read;
    assign tpdi_do_lsu_write    = tpdi_do_write;
    assign tpdi_read_en_cdc     = tpdi_cmd_reg[0];
    assign tpdi_single_read     = tpdi_cmd_reg[1];
endmodule