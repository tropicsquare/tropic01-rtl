/**************************************************************************************************
*  EDB - KECCAK wrapper
*
*   -   wraps KECCAK state and round with |linear <-> cube| converting of the state 
*
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module edb_keccak_wrapper import edb_pkg::*;(
        ///////////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Control signals
        ///////////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk,                
        input  logic                    absorb_string_bit,  
        input  logic                    xor_c_head,         
        input  logic                    sel_perm,           
        input  logic                    sel_r_tail,          
        input  logic                    sel_r_data_in,      
        input  logic                    sel_c_data_in,       
        input  logic                    sel_xor_mask,       
        input  logic                    rate_ce,            
        input  logic                    capacity_ce,    

        ///////////////////////////////////////////////////////////////////////////////////////////////
        // Datapath
        ///////////////////////////////////////////////////////////////////////////////////////////////
        input  logic [C_DATA_WIDTH-1:0] data_in,             
        input  logic                    string_bit,          
        input  logic [7:0]              round_nr,     

        output logic [C_DATA_WIDTH-1:0] data_out
        
    );


    /***********************************************************************************************
    *  State <-> Round 
    ***********************************************************************************************/
 
    logic [C_LANE_WIDTH-1:0] state_cube[5][5];     
    logic [C_LANE_WIDTH-1:0] round_cube[5][5]; 
    logic [C_P-1:0]          state_linear;       
    logic [C_P-1:0]          round_linear;
    
    assign data_out = state_linear[C_DATA_WIDTH-1:0];

    ts_keccak_round #(
        .P_LANE_WIDTH(C_LANE_WIDTH)
    ) i_ts_keccak_round(
        .round_nr           (round_nr),
        .state_cube         (state_cube),
        .round_cube         (round_cube)
    );

    edb_keccak_state  #(
        .P_LANE_WIDTH       (C_LANE_WIDTH),
        .P_DATA_WIDTH       (C_DATA_WIDTH),
        .P_RATE             (C_RATE),
        .P_P                (C_P)
    ) i_edb_keccak_state (
        .clk                (clk),
        .absorb_string_bit  (absorb_string_bit),
        .xor_c_head         (xor_c_head),
        .sel_perm           (sel_perm),     //0 -> rotating, 1 -> next state from round output
        .sel_r_tail         (sel_r_tail),   //rate higher chunk <= rate lower chunk

        .sel_r_data_in      (sel_r_data_in),//sel input data to rate
        .sel_c_data_in      (sel_c_data_in),//sel input data to capacity

        .sel_xor_mask       (sel_xor_mask),
        .rate_ce            (rate_ce),      //clock en
        .capacity_ce        (capacity_ce),

        .data_in            (data_in),      //data in [P_DATA_WIDTH]
        .string_bit         (string_bit),
        .state_out          (state_linear), //keccak curr state [P_P]
        .state_in           (round_linear)  //keccak output of permutation [P_P]
    );

    genvar x,y;

    generate
    for (y = 0; y < 5; y++) begin
        for (x = 0; x < 5; x++) begin

            // Convert current state Linear -> Cube
            assign state_cube[x][y] =
                state_linear[x * 5 * C_LANE_WIDTH + y * C_LANE_WIDTH +: C_LANE_WIDTH];

            // Convert permutation output Cube -> Linear
            assign round_linear[x * 5 * C_LANE_WIDTH + y * C_LANE_WIDTH +: C_LANE_WIDTH] =
                round_cube[x][y];
        end
    end
    endgenerate

endmodule