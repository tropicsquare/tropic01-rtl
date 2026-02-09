/**************************************************************************************************
** One Hot to Binary encoder
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module one_hot_to_bin #(
        parameter int                           G_WIDTH_IN   = 32,
        parameter int                           G_WIDTH_OUT  = 5
    )(
        input  logic [G_WIDTH_IN-1 : 0]         data_in,
        input  logic                            en,
        output logic [G_WIDTH_OUT-1 : 0]        data_out
    );

    logic [G_WIDTH_OUT-1:0] bin;

    always_comb begin
        bin = '0;
        for (int i = 1; i < G_WIDTH_IN; i++) begin
            if (data_in[i]) begin
                bin = i;
            end
        end
    end

    assign data_out = en ? bin : '0;

// synthesis translate_off
`ifndef TS_CMN_BLOCKS_SYNTHESIS

    always @(en or data_in)
    begin
        if (en) begin
            assert ($onehot0(data_in))
                else $error("one_hot_to_bin: 'data_in' is not one-hot signal when 'en'=1!");
        end
    end

    initial
    begin
        assert ( G_WIDTH_OUT == $clog2(G_WIDTH_IN) )
            else $error("one_hot_to_bin: G_WIDTH_OUT != log2(G_WIDTH_OUT)!");
    end

`endif
// synthesis translate_on

endmodule