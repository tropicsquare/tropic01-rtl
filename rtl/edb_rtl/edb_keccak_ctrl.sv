module edb_keccak_ctrl import edb_pkg::*;(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    clk_sys_stealed,
        input  logic                    rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control Signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                    enable,
        input  logic                    load,
        input  logic                    fresh,
        
        output logic                    done,
        output logic                    bit_flip_err,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Datapath
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [7:0]              rounds_num,
        input  logic [31:0]             keccak_rate_in,
        input  logic [C_DATA_WIDTH-1:0] w_scan_data_out,

        output logic [31:0]             keccak_rate_out,
        output logic                    w_sel_xor_mask,
        output logic                    w_sel_perm,
        output logic                    w_sel_r_data_in,
        output logic                    w_sel_c_data_in,
        output logic                    w_sel_r_ce,
        output logic                    w_sel_c_ce,
        output logic[C_DATA_WIDTH-1:0]  w_s_data_in,
        output logic[7:0]               w_round_nr
    );

    typedef enum logic [7:0] {
        S_IDLE                 = 8'b01111110,
        S_INIT_LOAD_R          = 8'b01010101,
        S_INIT_LOAD_C          = 8'b01000010,
        S_LOAD_FINISH          = 8'b11101000,
        S_LOAD                 = 8'b00100001,
        S_ROUNDS               = 8'b00001111,
        S_READ_OUTPUT          = 8'b11100111    
    } t_kck_state;

    t_kck_state                  curr_state;
    t_kck_state                  next_state;

    logic [7:0]                  cnt;
    logic                        idle;
    logic		                 rounds;
    logic [4:0]                  load_cnt;
    logic                        init_load;

    /***********************************************************************************************
    *   FSM Current State Output Logic
    ***********************************************************************************************/
    always_comb begin
        keccak_rate_out        = 0;
        init_load              = 0;
        done                   = 0;
        bit_flip_err           = 0;
        idle                   = 0;
        rounds	    	       = 0;
        w_sel_perm             = 0;
        w_sel_xor_mask         = 0;
        w_sel_r_data_in        = 0;
        w_sel_c_data_in        = 0;
        w_sel_r_ce             = 0;
        w_sel_c_ce             = 0;
        w_s_data_in            = 'h0;
        w_round_nr             = 'h0;

        case(curr_state)
        S_IDLE:
        begin
            idle               = 1;
        end

        S_INIT_LOAD_R:
        begin
            init_load          = 1;
            w_sel_c_ce         = 1;
            w_sel_r_ce         = 1;
            w_sel_r_data_in    = 1;
            w_sel_c_data_in    = 1;
        end

        S_INIT_LOAD_C:
        begin
            w_sel_c_ce          = 1;
            w_sel_c_data_in     = 1;
            done                = load_cnt == 0;
        end

        

        S_LOAD:
        begin
            w_sel_xor_mask      = fresh ? 1'b1 : 1'b0;
            w_s_data_in[31:0]   = fresh ? keccak_rate_in : '0;
            w_sel_r_ce          = 1;
            w_sel_r_data_in     = 1;
            done                = 1;
        end

        S_LOAD_FINISH:
        begin
            w_s_data_in[31:0]   = fresh ? keccak_rate_in : '0;
            w_sel_r_data_in     = 1;
            done                = 1;
        end

        S_ROUNDS:
        begin
            rounds              = 1;
            w_sel_perm          = 1;
            w_sel_c_ce          = 1;
            w_sel_r_ce          = 1;
            w_round_nr          = (cnt - 1);
        end

        S_READ_OUTPUT:
        begin
            done                = 1;
            keccak_rate_out     = w_scan_data_out;
        end

        default:
        begin
            bit_flip_err        = 1;
        end
        endcase
    end
    
    /***********************************************************************************************
    *   FSM Next State Logic
    ***********************************************************************************************/
 
    always_comb begin
        next_state = curr_state;

        case(curr_state)
        S_IDLE:
        begin
            if (load) begin
                if (keccak_rate_in == 0) begin
                    next_state = S_INIT_LOAD_R;
                end else begin
                    next_state = S_LOAD;
                end
            end 
        end

        S_INIT_LOAD_R:
        begin
            next_state = S_INIT_LOAD_C;
        end

        S_INIT_LOAD_C:
        begin
            if (!enable) begin
                next_state = S_IDLE;
            end
        end

        S_LOAD:
        begin
            next_state = S_LOAD_FINISH;
        end

        S_LOAD_FINISH:
        begin
            next_state = S_ROUNDS;
        end

        S_ROUNDS:
        begin
            if (cnt >= rounds_num) begin
                next_state = S_READ_OUTPUT;
            end
        end

        S_READ_OUTPUT:
        begin
            if (!enable) begin
                next_state = S_IDLE;
            end
        end

        default:
        begin
            next_state = S_IDLE;
        end
        endcase
    end

    /***********************************************************************************************
    *   Counter Register
    ***********************************************************************************************/
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            cnt <= 0;
        end else begin
            if (rounds) begin
                cnt <= cnt + 1;
            end else begin
                cnt <= 1;
            end
        end
    end 

    /***********************************************************************************************
    *   State Register
    ***********************************************************************************************/  
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            curr_state <= S_IDLE;
        end else begin
            curr_state <= next_state;
        end            
    end 

    /***********************************************************************************************
    *   Zero load counter Register
    ***********************************************************************************************/  


    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if(rst) begin
            load_cnt <= 0;
        end else begin
            if (init_load) begin
                load_cnt <= unsigned'(C_P-(C_RATE*8) >> 5);
            end else if (load_cnt > 0) begin
                load_cnt <= load_cnt - 1;
            end
        end        
    end


endmodule
