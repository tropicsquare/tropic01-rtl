/**************************************************************************************************
** Delay line 2 - unit delays
**
** For the license see LICENSE.md file in the root directory of source tree.
**
** Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module delay_line_2(
        input  logic data_in,
        output logic data_out
    );

        always @(data_in)
    begin
        #2ns;
        data_out = data_in;
    end

endmodule