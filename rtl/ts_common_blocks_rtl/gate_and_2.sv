/**************************************************************************************************
** AND gate - 2 inputs
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module gate_and_2 (
      input  logic  a,
      input  logic  b,
      output logic  y
  );

  assign y = a & b;

endmodule
