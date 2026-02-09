/**************************************************************************************************
* TPDI - tx data module
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module tpdi_txdata (
    // Clocks and resets
        input  logic                             tpdi_clk,
        input  logic                             tpdi_csn,

    // tpdi data output and data output enable
        output logic [3:0]                       tpdi_dout,
        output logic [3:0]                       tpdi_doen,

    // signals from sys clk domain
        //Input data which are transmited to TPDI BUS
        input  logic [31:0]                      tpdi_txdata_odd_sys_clk,
        input  logic [31:0]                      tpdi_txdata_even_sys_clk,
        input  logic                             tpdi_read_en_cdc
    );

    //Pointers to when and what data shift out
    typedef enum logic [5:0] {
        TX_DATA_DUMMY_0      = 6'd18,
        TX_DATA_ODD_7        = 6'd19,
        TX_DATA_ODD_6        = 6'd20,
        TX_DATA_ODD_5        = 6'd21,
        TX_DATA_ODD_4        = 6'd22,
        TX_DATA_ODD_3        = 6'd23,
        TX_DATA_ODD_2        = 6'd24,
        TX_DATA_ODD_1        = 6'd25,
        TX_DATA_ODD_0        = 6'd26} cntr_ptr;

    //Pointer counter for data output shifting
    logic [5:0]                                 tpdi_tx_data_cntr;

    //Output shift register
    logic [3:0]                                 tpdi_tx_data_shift_0;
    logic [3:0]                                 tpdi_tx_data_shift_1;
    logic [3:0]                                 tpdi_tx_data_shift_2;
    logic [3:0]                                 tpdi_tx_data_shift_3;
    logic [3:0]                                 tpdi_tx_data_shift_4;
    logic [3:0]                                 tpdi_tx_data_shift_5;
    logic [3:0]                                 tpdi_tx_data_shift_6;
    logic [3:0]                                 tpdi_tx_data_shift_7;

    // Output enable signals
    logic                                       tdpi_doen_reg;
    logic                                       read_enable;

    logic                                       tpdi_tx_data_phase;


    sig_sync #(
        .G_RESET_VALUE(1'b0)
        )
    i_tpdi_read_enable (
        .clk(tpdi_clk),
        .rst(tpdi_csn),
        .data_in(tpdi_read_en_cdc),
        .data_out(read_enable)
    );

    //TX data pointer counter
    always_ff @(posedge tpdi_clk or posedge tpdi_csn) begin
        if (tpdi_csn) begin
            tpdi_tx_data_cntr       <= 6'b000000;
        end else begin
            if (tpdi_tx_data_cntr < TX_DATA_ODD_0) begin
                tpdi_tx_data_cntr       <= tpdi_tx_data_cntr + 6'b000001;
            end else begin
                tpdi_tx_data_cntr       <= TX_DATA_ODD_7;
            end
        end
    end

    //Data output shift register
    always_ff @(posedge tpdi_clk or posedge tpdi_csn) begin
        if (tpdi_csn)begin
            tpdi_tx_data_shift_0           <= 4'h0;
            tpdi_tx_data_shift_1           <= 4'h0;
            tpdi_tx_data_shift_2           <= 4'h0;
            tpdi_tx_data_shift_3           <= 4'h0;
            tpdi_tx_data_shift_4           <= 4'h0;
            tpdi_tx_data_shift_5           <= 4'h0;
            tpdi_tx_data_shift_6           <= 4'h0;
            tpdi_tx_data_shift_7           <= 4'h0;

        end else begin
            //Preload tx data
            if ((tpdi_tx_data_cntr == TX_DATA_DUMMY_0) || (tpdi_tx_data_cntr == TX_DATA_ODD_0)) begin
                if (!tpdi_tx_data_phase) begin
                    tpdi_tx_data_shift_0       <= tpdi_txdata_odd_sys_clk[31:28];
                    tpdi_tx_data_shift_1       <= tpdi_txdata_odd_sys_clk[27:24];
                    tpdi_tx_data_shift_2       <= tpdi_txdata_odd_sys_clk[23:20];
                    tpdi_tx_data_shift_3       <= tpdi_txdata_odd_sys_clk[19:16];
                    tpdi_tx_data_shift_4       <= tpdi_txdata_odd_sys_clk[15:12];
                    tpdi_tx_data_shift_5       <= tpdi_txdata_odd_sys_clk[11:08];
                    tpdi_tx_data_shift_6       <= tpdi_txdata_odd_sys_clk[07:04];
                    tpdi_tx_data_shift_7       <= tpdi_txdata_odd_sys_clk[03:00];
                end else begin
                    tpdi_tx_data_shift_0       <= tpdi_txdata_even_sys_clk[31:28];
                    tpdi_tx_data_shift_1       <= tpdi_txdata_even_sys_clk[27:24];
                    tpdi_tx_data_shift_2       <= tpdi_txdata_even_sys_clk[23:20];
                    tpdi_tx_data_shift_3       <= tpdi_txdata_even_sys_clk[19:16];
                    tpdi_tx_data_shift_4       <= tpdi_txdata_even_sys_clk[15:12];
                    tpdi_tx_data_shift_5       <= tpdi_txdata_even_sys_clk[11:08];
                    tpdi_tx_data_shift_6       <= tpdi_txdata_even_sys_clk[07:04];
                    tpdi_tx_data_shift_7       <= tpdi_txdata_even_sys_clk[03:00];
                end
            //Shift out of tx_data
            end else if (tpdi_tx_data_cntr >= TX_DATA_ODD_7 && read_enable) begin
                tpdi_tx_data_shift_0       <= tpdi_tx_data_shift_1;
                tpdi_tx_data_shift_1       <= tpdi_tx_data_shift_2;
                tpdi_tx_data_shift_2       <= tpdi_tx_data_shift_3;
                tpdi_tx_data_shift_3       <= tpdi_tx_data_shift_4;
                tpdi_tx_data_shift_4       <= tpdi_tx_data_shift_5;
                tpdi_tx_data_shift_5       <= tpdi_tx_data_shift_6;
                tpdi_tx_data_shift_6       <= tpdi_tx_data_shift_7;
                tpdi_tx_data_shift_7       <= 4'h0;
            end
        end
    end

    // TX data phase register.
    always_ff @(posedge tpdi_clk or posedge tpdi_csn) begin
        if (tpdi_csn) begin
            tpdi_tx_data_phase              <= 1'b0;
        end else begin
            if (tpdi_tx_data_cntr == TX_DATA_ODD_7 && read_enable) begin
                tpdi_tx_data_phase          <= ~tpdi_tx_data_phase;
            end
        end
    end

    //outpit enable signal doen
    always_ff @(posedge tpdi_clk or posedge tpdi_csn) begin
        if (tpdi_csn) begin
            tdpi_doen_reg                  <= 1'b1;
        //end else if (tpdi_read_done && tpdi_tx_data_cntr < TX_DATA_DUMMY_0) begin
        //    tdpi_doen_reg                  <= 1'b1;
        end else if (tpdi_tx_data_cntr >= TX_DATA_DUMMY_0 && read_enable) begin
             tdpi_doen_reg                 <= 1'b0;
        end
    end

    assign tpdi_dout = tpdi_tx_data_shift_0;
    assign tpdi_doen = {tdpi_doen_reg,tdpi_doen_reg,tdpi_doen_reg,tdpi_doen_reg};

endmodule