/**************************************************************************************************
* TPDI - Top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module tpdi_lsu_master #(
        parameter G_TPDI_BUS_WIDTH    = 32,
        parameter G_TPDI_ADDR_WIDTH   = 32,
        parameter G_TPDI_WIDTH        = 4,
        parameter G_TPDI_BYTE_CNT     = 4
    )(
    
    // Clocks and resets
        input  logic                            clk_sys,
        input  logic                            rst,

    // LSU interface Command signals to ts_tpdi_rw_ctrl.sv
        input  logic                            tpdi_do_lsu_read,
        input  logic                            tpdi_do_lsu_write,
        input  logic                            tpdi_single_read,
        input  logic                            tpdi_csn_clk_sys,
        output logic                            tpdi_lsu_read_done,
        output logic                            tpdi_lsu_write_done,
        output logic [G_TPDI_BUS_WIDTH-1:0]     tpdi_lsu_rdata_odd,
        output logic [G_TPDI_BUS_WIDTH-1:0]     tpdi_lsu_rdata_even,

    //LSU master interface
        output logic                            tpdi_req,   //Operation reqest signal (similar to AHB hsel)
        output logic                            tpdi_we,    //Write enable 
        output logic [G_TPDI_BYTE_CNT-1:0]      tpdi_be,    //Byte enable 
        input  logic                            tpdi_gnt,   //ACK signal form addressed device (similiar to hready)
        input  logic                            tpdi_rvalid,//read data valid 
        input  logic [G_TPDI_BUS_WIDTH-1:0]     tpdi_rdata  //Read data
    );


    typedef enum logic [2:0]
        {   S__IDLE        ,
            S__WRITE       , 
            S__WRITE_DONE  ,
            S__READ_RQ     ,
            S__READ_GNT    ,
            S__READ_DATA   ,
            S__READ_DONE   }           fsm_state;
            
    fsm_state                       state_reg;
    fsm_state                       state_next;


    //registers for output

    logic                           lsu_req;
    logic                           lsu_we;
    
    //Handshake with ts_tpdi_rw_ctrl
    logic                           lsu_read_done;
    logic                           lsu_write_done;

    //rdata_reg

    logic [G_TPDI_BUS_WIDTH-1:0]    rdata_reg_odd;
    logic [G_TPDI_BUS_WIDTH-1:0]    rdata_reg_even;
    logic                           tpdi_tx_data_phase_sys_clk;

    //SEQ part
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            state_reg <= S__IDLE;
        end else begin
            state_reg <= state_next;
        end
    end
    
    //Comb part
    always_comb begin: tpdi_fsm_state
        case(state_reg)
        S__IDLE:
            if (tpdi_do_lsu_write) begin
                state_next =    S__WRITE;
            end else if (tpdi_do_lsu_read) begin
                state_next =    S__READ_RQ;
            end else  begin
                state_next = state_reg;
            end

        //Read part
        S__READ_RQ:
            if (tpdi_gnt) begin
                state_next = S__READ_DATA;
            end else begin
                state_next = S__READ_RQ;
            end

        S__READ_DATA:
            if (tpdi_rvalid) begin
                state_next = S__READ_DONE;
            end else begin
                state_next = S__READ_DATA;
            end

        S__READ_DONE:
            if (!tpdi_do_lsu_read) begin
                state_next = S__IDLE;
            end else begin
                state_next = S__READ_DONE;
            end

        // WRITE part
        S__WRITE:
            if (tpdi_gnt) begin
                state_next = S__WRITE_DONE;
            end else begin
                state_next = S__WRITE;
            end

        S__WRITE_DONE:
            if (tpdi_do_lsu_write) begin
                state_next = S__WRITE_DONE;
            end else begin
                state_next = S__IDLE;
            end

        default: state_next = S__IDLE;

        endcase
    end

    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            lsu_req             <= 1'b0;
            lsu_we              <= 1'b0;
            lsu_read_done       <= 1'b0;
            lsu_write_done      <= 1'b0;
            rdata_reg_odd       <= 32'h00000000;
            rdata_reg_even      <= 32'h00000000;
        end
        else begin
            if (state_next == S__READ_RQ || state_next == S__WRITE) begin
                lsu_req         <= 1'b1;
                if (state_next == S__WRITE) begin
                    lsu_we      <= 1'b1;    
                end 
            end else begin
                lsu_we          <= 1'b0;
                lsu_req         <= 1'b0;
            end
            // must be incorrect lsu transaction, lsu rdvalid
            if (state_reg == S__READ_DATA && tpdi_rvalid) begin
                if (!tpdi_tx_data_phase_sys_clk) begin 
                    rdata_reg_odd   <= tpdi_rdata;
                    if (tpdi_single_read)begin
                        rdata_reg_even  <= tpdi_rdata;
                    end
                end else begin
                    rdata_reg_even  <= tpdi_rdata;
                end      
            end

            //READ done to ts_tpdi_rw_ctrl
            if (state_next == S__READ_DONE) begin
                lsu_read_done   <= 1'b1;
            end else begin
                lsu_read_done   <= 1'b0;
            end

            //WRITE done to ts_tpdi_rw_ctrl
            if (state_next == S__WRITE_DONE) begin
                lsu_write_done   <= 1'b1;
            end else begin
                lsu_write_done   <= 1'b0;
            end
  
        end
    end
    
    always_ff @(posedge clk_sys or posedge rst) begin
        if (rst) begin
           tpdi_tx_data_phase_sys_clk       <= 1'b0; 
        end else begin
            if (tpdi_lsu_read_done && tpdi_do_lsu_read) begin
                tpdi_tx_data_phase_sys_clk  <= ~tpdi_tx_data_phase_sys_clk;
            end else if (tpdi_csn_clk_sys) begin
                tpdi_tx_data_phase_sys_clk  <= 1'b0;
            end
        end
    end

    //Always all 4 bytes
    assign tpdi_be = 4'b1111;

    assign tpdi_lsu_rdata_odd   = rdata_reg_odd;
    assign tpdi_lsu_rdata_even  = rdata_reg_even;

    assign tpdi_req = lsu_req;
    assign tpdi_we  = lsu_we;

    assign tpdi_lsu_read_done  = lsu_read_done;
    assign tpdi_lsu_write_done = lsu_write_done;

    endmodule