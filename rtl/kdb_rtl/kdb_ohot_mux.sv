/***************************************************************************************************
* Key Distribution Block - Multiplexer with one-hot selection with no priority
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

module kdb_ohot_mux #(
    parameter int G_WORD_WIDTH,
    parameter int G_WORD_COUNT
) (
  input  logic [G_WORD_COUNT - 1 : 0] select                    ,
  input  logic [G_WORD_WIDTH - 1 : 0] words_in    [G_WORD_COUNT],
  output logic [G_WORD_WIDTH - 1 : 0] word_out
);

  logic [G_WORD_WIDTH - 1 : 0] words_masked  [G_WORD_COUNT];
  logic [G_WORD_COUNT - 1 : 0] words_combined[G_WORD_WIDTH];


  generate
    genvar widx, bidx;
    // mask words
    for (widx = 0; widx < G_WORD_COUNT; widx++) begin
      assign words_masked[widx] = words_in[widx] & {G_WORD_WIDTH{select[widx]}};
    end

    // reshufle to bit words and OR reduce
    for (bidx = 0; bidx < G_WORD_WIDTH; bidx++) begin
      for (widx = 0; widx < G_WORD_COUNT; widx++) begin
        assign words_combined[bidx][widx] = words_masked[widx][bidx];
      end

      assign word_out[bidx] = (|words_combined[bidx]);
    end
  endgenerate
endmodule
