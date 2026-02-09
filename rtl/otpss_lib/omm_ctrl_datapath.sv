/**************************************************************************************************
* OTP Memory Macro Controller -- Datapath
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module omm_ctrl_datapath import otpss_pkg::*; (
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys             ,
        input  logic                    rst                 ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Scrambling and Rubbish
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [ 3:0]             i_scram [C_OMM_AW]  ,
        input  logic [31:0]             rubbish             ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Direct OTP Memory Macro Controll (from reg map)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_test_en           , // Test enable
        input  logic [10:0]             i_test_omm_pa       , // Address
        input  logic [31:0]             i_test_omm_pdin     , // Data input
        output logic [31:0]             o_test_omm_pdout    , // Data output
        input  t_omm_sigs               i_test_omm_sigs     , // OTP controll signals

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OTP Memory Macro Controller Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [ 3:0]             i_ptm               ,
        input  logic                    i_ptr               ,
        input  logic [ 5:0]             i_paio              ,
        input  logic [10:0]             i_pa                ,
        input  logic [31:0]             i_pdin              ,
        output logic [31:0]             o_pdout             ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // FSM Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    i_pdout_ce          ,
        input  logic                    i_pdin_ce           ,
        input  logic                    i_paio_ce           ,
        input  t_omm_sigs_set           i_omm_sigs_set      ,
        input  t_omm_sigs_clr           i_omm_sigs_clr      ,
        input  logic                    i_pdout_precharge   ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // OTP Memory Macro Interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic [10:0]             o_omm_pa            ,
        output logic [31:0]             o_omm_pdin          ,
        input  logic [31:0]             i_omm_pdout         ,
        output t_omm_sigs               o_omm_sigs
    );

    logic [10:0]            omm_pa_scrambled    ;

    t_omm_sigs              omm_sigs_q          ;

    logic [10:0]            omm_pa_q            ;
    logic [10:0]            omm_pa_d            ;

    logic [31:0]            omm_pdin_q          ;
    logic [31:0]            omm_pdin_d          ;
    
    logic [31:0]            omm_pdout_q         ;

    genvar i;
    generate
        // Address Scrambling
        for (i = 0; i < C_OMM_AW; i++) begin
            assign omm_pa_scrambled[i] = i_pa[i_scram[i]];
        end
    endgenerate

    // OMM controll signals with test mux
    always_ff @( posedge clk_sys or posedge rst ) begin : omm_sigs_reg_proc
        if (rst) begin
            omm_sigs_q <= '{
                1'b0, 1'b0, 1'b0,
                1'b0, 1'b0, 1'b0,
                1'b0, 4'h0, 6'h00
            };
        end
        else begin
            if (i_test_en == 1'b1) begin
                omm_sigs_q <= i_test_omm_sigs;
            end
            else begin
                // pdstb
                if (i_omm_sigs_set.SIG1) begin
                    omm_sigs_q.SIG1 <= 1'b1;
                end
                else if (i_omm_sigs_clr.SIG1) begin
                    omm_sigs_q.SIG1 <= 1'b0;
                end
                
                // pas
                if (i_omm_sigs_set.SIG2) begin
                    omm_sigs_q.SIG2 <= 1'b1;
                end
                else if (i_omm_sigs_clr.SIG2) begin
                    omm_sigs_q.SIG2 <= 1'b0;
                end

                // pce
                if (i_omm_sigs_set.SIG3) begin
                    omm_sigs_q.SIG3 <= 1'b1;
                end
                else if (i_omm_sigs_clr.SIG3) begin
                    omm_sigs_q.SIG3 <= 1'b0;
                end

                // pclk
                if (i_omm_sigs_set.SIG4) begin
                    omm_sigs_q.SIG4 <= 1'b1;
                end
                else if (i_omm_sigs_clr.SIG4) begin
                    omm_sigs_q.SIG4 <= 1'b0;
                end

                // pprog
                if (i_omm_sigs_set.SIG5) begin
                    omm_sigs_q.SIG5 <= 1'b1;
                end
                else if (i_omm_sigs_clr.SIG5) begin
                    omm_sigs_q.SIG5 <= 1'b0;
                end

                // ptr
                if (i_omm_sigs_set.SIG6) begin
                    omm_sigs_q.SIG6 <= i_ptr;
                end

                // pwe
                if (i_omm_sigs_set.SIG7) begin
                    omm_sigs_q.SIG7 <= 1'b1;
                end
                else if (i_omm_sigs_clr.SIG6) begin
                    omm_sigs_q.SIG7 <= 1'b0;
                end

                // ptm
                if (i_omm_sigs_set.SIG8) begin
                    omm_sigs_q.SIG9 <= i_ptm;
                end
                else if (i_omm_sigs_set.SIG9) begin
                    omm_sigs_q.SIG9 <= C_OMM_PTM_WRITE;
                end

                if (i_paio_ce) begin
                    omm_sigs_q.SIG8 <= i_paio;
                end
            end
        end
    end

    // Address register
    assign omm_pa_d = i_test_en == 1'b1 ? i_test_omm_pa : omm_pa_scrambled;

    always_ff @( posedge clk_sys or posedge rst ) begin : omm_pa_reg_proc
        if (rst) begin
            omm_pa_q <= '0;
        end
        else begin
            if (i_test_en == 1'b1 || i_omm_sigs_set.SIG10) begin
                omm_pa_q <= omm_pa_d;
            end
        end
    end

    // Data In register
    assign omm_pdin_d = i_test_en == 1'b1 ? i_test_omm_pdin : i_pdin;

    always_ff @( posedge clk_sys or posedge rst ) begin : omm_pdin_reg_proc
        if (rst) begin
            omm_pdin_q <= '0;
        end
        else begin
            if (i_test_en == 1'b1 || i_pdin_ce) begin
                omm_pdin_q <= omm_pdin_d;
            end
        end
    end

    // Data Out register
    always_ff @( posedge clk_sys or posedge rst ) begin : omm_pdout_reg_proc
        if (rst) begin
            omm_pdout_q <= '0;
        end
        else begin
            if (i_pdout_ce || i_test_en == 1'b1) begin
                omm_pdout_q <= i_omm_pdout;
            end
            else if (i_pdout_precharge) begin
                omm_pdout_q <= rubbish;
            end
        end
    end

    assign o_omm_sigs   = omm_sigs_q;
    assign o_omm_pa     = omm_pa_q;
    assign o_omm_pdin   = omm_pdin_q;
    assign o_pdout      = omm_pdout_q;

    assign o_test_omm_pdout = (i_test_en == 1'b1) ? omm_pdout_q : '0;

endmodule