/**************************************************************************************************
* TPDI RX data capture block form TPDI bus
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module tpdi_rxdata_cap (

    //TPDI IO
        input  logic                            tpdi_clk,
        input  logic                            tpdi_csn,
        input  logic [3:0]                      tpdi_din,

    //Captured data
        output logic                            tpdi_word_ready_cdc,
        output logic [31:0]                     tpdi_rx_word,
    //Scan mode
        input  logic                            scan_mode    
    );

    //Data capture register
    logic [27:0]                                tpdi_rx_word_accum_reg;
    logic [31:0]                                tpdi_rx_word_data_reg;

    logic                                       tpdi_word_ready_reg;

    //Counter nibble capture phase
    logic [2:0]                                 tpdi_phase_cntr;
    logic [2:0]                                 tpdi_phase_cntr_next; 

    //Skip first data valid
    logic                                       tpdi_first_data_valid_remove;

    logic                                       tpdi_csn_scan_mode;

    //counter for capture phase timing 
    always_ff @(negedge tpdi_clk or posedge tpdi_csn) begin
        if (tpdi_csn) begin
            tpdi_phase_cntr <= 'h6;
        end else begin
            tpdi_phase_cntr <= tpdi_phase_cntr_next;
        end    
    
    end   

    //Combo part of counter

    always_comb begin
        tpdi_phase_cntr_next = tpdi_phase_cntr + 'b1;
    end 

    //RX data register accumulator
    always_ff @(negedge tpdi_clk or posedge tpdi_csn) begin
        if (tpdi_csn) begin
            tpdi_rx_word_data_reg                   <= 'h0;
        end else begin
            if (tpdi_phase_cntr == 7) begin
                tpdi_rx_word_data_reg               <=  {tpdi_rx_word_accum_reg, tpdi_din};    
            end     
        end
    end 

    //RX data register accumulator
    always_ff @(negedge tpdi_clk or posedge tpdi_csn) begin
        if (tpdi_csn) begin
            tpdi_rx_word_accum_reg                   <= 'h0;
        end else begin
            case (tpdi_phase_cntr)
                0:
                begin
                    tpdi_rx_word_accum_reg[27:24]    <= tpdi_din; 
                end
                1:
                begin
                    tpdi_rx_word_accum_reg[23:20]    <= tpdi_din;  
                end 
                2:
                begin
                    tpdi_rx_word_accum_reg[19:16]    <= tpdi_din;   
                end 
                3:
                begin
                    tpdi_rx_word_accum_reg[15:12]    <= tpdi_din;
                end 
                4:
                begin
                    tpdi_rx_word_accum_reg[11:8]     <= tpdi_din;
                end 
                5:
                begin
                    tpdi_rx_word_accum_reg[7:4]      <= tpdi_din;
                end 
                6:
                begin
                    tpdi_rx_word_accum_reg[3:0]      <= tpdi_din;
                end 
            endcase     
        end
    end 

    assign tpdi_rx_word = tpdi_rx_word_data_reg;

    //Data valid signal
    always_ff @(negedge tpdi_clk or posedge tpdi_csn) begin
        if (tpdi_csn) begin
           tpdi_word_ready_reg      <= 1'b0; 
        end else begin
            if (tpdi_phase_cntr == 7) begin
                tpdi_word_ready_reg <= 1'b1;
            end else begin
                tpdi_word_ready_reg <= 1'b0;
            end
        end    
    end

    assign tpdi_word_ready_cdc = tpdi_word_ready_reg;

    assign tpdi_csn_scan_mode = scan_mode ? tpdi_csn : 1'b0;
    

endmodule