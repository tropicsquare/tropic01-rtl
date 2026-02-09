/**************************************************************************************************
** Combinatorial scan mode wrapper for un-scanned logic.
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module scan_wrapper_reg #(
        parameter int                       G_INPUT_WIDTH             = 32,
        parameter int                       G_OUTPUT_WIDTH            = 8,
        parameter logic [G_INPUT_WIDTH-1:0] G_INPUT_VAL               = {G_INPUT_WIDTH{1'b0}}
    )(
        // Clock and Reset
        input  logic                            clk,
        input  logic                            rst,

        // Scan mode control
        input  logic                            scan_mode,

        // Inputs to non-scanned block
        input  logic [G_INPUT_WIDTH-1:0]        input_sigs,
        output logic [G_INPUT_WIDTH-1:0]        input_sigs_scan,

        // Outputs from non-scanned block
        input  logic [G_OUTPUT_WIDTH-1:0]       output_sigs,
        output logic [G_OUTPUT_WIDTH-1:0]       output_sigs_scan
    );

    logic [G_OUTPUT_WIDTH-1:0] bypass_sigs;
    logic [G_OUTPUT_WIDTH-1:0] bypass_sigs_q;

    localparam P_MAX_IN_OUT_WIDTH = ((G_INPUT_WIDTH > G_OUTPUT_WIDTH) ?
                                        G_INPUT_WIDTH : G_OUTPUT_WIDTH);

    // In scan mode gate control signals to avoid toggling of un-scanned logic.
    assign input_sigs_scan = (scan_mode) ? G_INPUT_VAL : input_sigs;

    // In scan mode, bypass input signals to output signals
    gate_mux_2_vect #(
        .G_WIDTH        (G_OUTPUT_WIDTH)
    ) gate_mux_2_vect_inst (
        .a              (output_sigs),
        .b              (bypass_sigs_q),
        .sel            (scan_mode),

        .y              (output_sigs_scan)
    );


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Generic bypass implementation
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_comb
    begin
        bypass_sigs = '0;

        for (int i = 0; i < P_MAX_IN_OUT_WIDTH; i++) begin
            // First index connects directly
            if (i < G_OUTPUT_WIDTH) begin
                bypass_sigs[i] = input_sigs[i % G_INPUT_WIDTH];

            // Xor with whats already in there
            end else begin
                bypass_sigs[i % G_OUTPUT_WIDTH] = bypass_sigs[i % G_OUTPUT_WIDTH] ^
                                                  input_sigs[i % G_INPUT_WIDTH];
            end
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Registering bypassed inputs
    ///////////////////////////////////////////////////////////////////////////////////////////////
    always_ff @(posedge clk or posedge rst)
    begin
        if (rst) begin
            bypass_sigs_q <= '0;
        end else begin
            if (scan_mode) begin
                bypass_sigs_q <= bypass_sigs;
            end
        end
    end

endmodule