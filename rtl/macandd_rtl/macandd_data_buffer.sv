/**************************************************************************************************
* MAC and destroy - Data buffer for F1 Outputs A/B/C.
*
* Decription:
*       Stores outputs from F1 KMAC to 3 buffers (32 bytes each).
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module macandd_data_buffer import macandd_pkg::*; (

        //////////////////////////////////////////////////////////////////////////////////////////
        // Clock, Reset, Scan mode control
        //////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            clk_sys_stealed,
        input  logic                            rst,
        input  logic                            scan_mode,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Control from MACANDD controller
        //////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            data_out_buffer_clr,

        //////////////////////////////////////////////////////////////////////////////////////////
        // Write port from F1 KMAC
        //////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            f1_kmac_cmd_get_output,
        input  logic [31:0]                     f1_kmac_data_out_a,
        input  logic [31:0]                     f1_kmac_data_out_b,
        input  logic [31:0]                     f1_kmac_data_out_c,
        
        //////////////////////////////////////////////////////////////////////////////////////////
        // Control/Status signals to/from register map
        //////////////////////////////////////////////////////////////////////////////////////////
        input  logic                            mode_drd,

        input  logic [2:0]                      dbuf_addr,

        output logic [31:0]                     dbuf_read_data_a,
        output logic [31:0]                     dbuf_read_data_b,
        output logic [31:0]                     dbuf_read_data_c
    );

    // Data buffers
    logic [31:0] data_buf_a[8];
    logic [31:0] data_buf_b[8];
    logic [31:0] data_buf_c[8];

    // Write Address pointer
    logic [2:0]  wr_addr_ptr;

    // Write enable
    logic        write_en;
    logic        write_en_q;

    logic        rst_buffer;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Merge reset from controller and from external world
    ///////////////////////////////////////////////////////////////////////////////////////////////
    rst_reg #(
        .G_RST_VALUE                (1'b1)
    ) rst_reg_inst (
        .rst                        (rst),
        .clk                        (clk_sys_stealed),

        .tst_en                     (scan_mode),

        .d                          (data_out_buffer_clr),
        .q                          (rst_buffer)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Write enable 
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst)
    begin
        if (rst) begin
            write_en <= 1'b0;
            write_en_q <= 1'b0;
        end else begin
            write_en <= f1_kmac_cmd_get_output & mode_drd;
            write_en_q <= write_en;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Data buffers and address pointer
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk_sys_stealed or posedge rst_buffer)
    begin
        if (rst_buffer) begin
            data_buf_a <= '{8{32'h00000000}};
            data_buf_b <= '{8{32'h00000000}};
            data_buf_c <= '{8{32'h00000000}};
            wr_addr_ptr <= 3'b000;
        end else begin
            if (write_en_q) begin
                data_buf_a[wr_addr_ptr] <= f1_kmac_data_out_a;
                data_buf_b[wr_addr_ptr] <= f1_kmac_data_out_b;
                data_buf_c[wr_addr_ptr] <= f1_kmac_data_out_c;
                wr_addr_ptr <= wr_addr_ptr + 1;
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Read logic
    ///////////////////////////////////////////////////////////////////////////////////////////////
    assign dbuf_read_data_a = data_buf_a[dbuf_addr];
    assign dbuf_read_data_b = data_buf_b[dbuf_addr];
    assign dbuf_read_data_c = data_buf_c[dbuf_addr];

endmodule