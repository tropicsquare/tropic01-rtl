/**************************************************************************************************
* EDB - Controller
*
*   -   Control logic of EDB, implemented as Mealy FSM 
*
*   -   Contains two additional registers for managing the data loaded into KECCAK and the rate
*       sent as response on RBUS
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module edb_ctrl import edb_pkg::*; #(
        parameter logic [31:0]                              G_LOCK_KEY,
        parameter int                                       G_NUM_RBUS_SLAVES,
        parameter logic                                     P_ONE = 0
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                                        clk_sys_stealed,
        input  logic                                        rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RBUS Slave(s)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                                        rbus_req    [G_NUM_RBUS_SLAVES],
        input  logic                                        rbus_fresh  [G_NUM_RBUS_SLAVES],

        output logic                                        rbus_gnt    [G_NUM_RBUS_SLAVES],
        output logic [31:0]                                 rbus_data   [G_NUM_RBUS_SLAVES],

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Entropy source output sampling
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                                        ptrng_gnt,
        input  logic [31:0]                                 ptrng_data,

        output logic                                        ptrng_req,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Control Signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                                        keccak_done,
        input  logic                                        arb_done,

        output logic                                        arb_enable,
        output logic                                        set_trf_pend,
        output logic [10:0]                                 rawcnt,
        output logic                                        keccak_enable,
        output logic                                        keccak_load,
        output logic                                        keccak_fresh,
        output logic                                        bit_flip_err,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Regmap regs
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  t_config_reg                                 config_reg,
        input  logic                                        dbg_trf_pend,


        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                                 debug_val,
        input  logic [31:0]                                 lock_bus,
        input  logic [31:0]                                 keccak_rate,
        input  logic [$clog2(G_NUM_RBUS_SLAVES+P_ONE)-1:0]  channel,

        output logic [31:0]                                 keccak_data_in

    );


    typedef enum logic [7:0] {
        S_RESET                    = 8'b00001000,
        S_CLEAR_SPONGE             = 8'b10100001,
        S_PREPARE                  = 8'b10010100,
        S_ARBITRATION              = 8'b11110111,
        S_TRNG_REQUEST             = 8'b01000101,
        S_TRNG_READ                = 8'b00010011,
        S_TRNG_RELEASE             = 8'b01110000,
        S_DEBUG_TRANSFER_PENDING   = 8'b11011001,
        S_DEBUG_READ               = 8'b00100110,
        S_KECCAK_PREP              = 8'b10001111,
        S_KECCAK_LOAD              = 8'b01011110,
        S_KECCAK_READ              = 8'b00111101,
        S_RBUS_REPLY               = 8'b01101011,
        S_FINISH                   = 8'b11101100    
    } t_edb_state;


    t_edb_state     next_state;
    t_edb_state     curr_state;

    logic [3:0]     dmy_rounds;
    logic [3:0]     enpy_rounds;
    logic [10:0]    max_trf;
    logic           mode_raw;
    logic           raw_cleared;
    logic           raw_cnt_inc;
    logic           raw_cnt_clr;
    logic           rbus_clear;
    logic           rbus_reply;
    logic           rounds_inc;
    logic [3:0]     rounds_cnt;
    logic           set_debug;
    logic           set_kck;
    logic           set_trng;
    logic           trng_req;
    logic [2:0]     true_mode;


    assign          enpy_rounds  = config_reg.enpy_rounds != 0 ? config_reg.enpy_rounds : 1;
    assign          dmy_rounds   = config_reg.dmy_rounds != 0 ? config_reg.dmy_rounds : 1;
    assign          keccak_fresh = (rbus_fresh[channel] == 1 || (raw_cleared == 0)); 
    assign          max_trf      = config_reg.max_trf != 0 ? config_reg.max_trf : 1;
    assign          mode_raw     = (config_reg.mode == C_MODE_RAW);
    
    /***********************************************************************************************
    *   FSM Trans Logic
    ***********************************************************************************************/
    always_comb begin
        next_state = curr_state;

        case (curr_state)
        S_RESET: 
        begin
            next_state      = S_CLEAR_SPONGE; 
        end

        S_CLEAR_SPONGE: 
        begin
            if (keccak_done) begin
                next_state  = S_ARBITRATION;
            end
        end

        S_ARBITRATION: 
        begin
            if (arb_done) begin
                next_state  = S_PREPARE;
            end
        end

        S_PREPARE: 
        begin
            case (true_mode)
            C_MODE_RAW:
            begin
                next_state  = S_TRNG_REQUEST;
            end

            C_MODE_DEBUG:
            begin
                if (config_reg.dbg_wait) begin
                    next_state = S_DEBUG_TRANSFER_PENDING; 
                end else begin
                    next_state = S_DEBUG_READ;
                end
            end

            default:
            //C_MODE_NORMAL or non-valid mode behaves as normal mode 
            begin
                if (keccak_fresh) begin
                    next_state = S_TRNG_REQUEST;
                end else begin
                    next_state = S_KECCAK_LOAD;
                end
            end
            endcase
        end

        S_TRNG_REQUEST: 
        begin
            if (ptrng_gnt) begin
                next_state = S_TRNG_READ;     
            end       
        end

        S_TRNG_READ: 
        begin
            next_state = S_TRNG_RELEASE;
        end

        S_TRNG_RELEASE: 
        begin
            if (ptrng_gnt == 0) begin
                if (mode_raw) begin
                    next_state = S_RBUS_REPLY;
                end else begin
                    next_state = S_KECCAK_LOAD;
                end
            end
        end

        S_DEBUG_TRANSFER_PENDING: 
        begin
            if (dbg_trf_pend == 0) begin
                next_state = S_DEBUG_READ;
            end
        end

        S_DEBUG_READ:
        begin
            next_state = S_RBUS_REPLY;
        end

        S_KECCAK_LOAD: 
        begin
            if (keccak_done) begin
                next_state = S_KECCAK_PREP;
            end            
        end

        S_KECCAK_PREP: 
        begin
            if (keccak_done) begin
                next_state = S_KECCAK_READ;
            end
        end

        S_KECCAK_READ: 
        begin
            if (keccak_done) begin
                next_state = S_RBUS_REPLY;
                if (keccak_fresh == 0 && rounds_cnt < dmy_rounds) begin
                    next_state = S_KECCAK_LOAD;
                end else if (keccak_fresh == 1 && rounds_cnt < enpy_rounds) begin
                    next_state = S_TRNG_REQUEST;
                end 
            end
        end

        S_RBUS_REPLY: 
        begin
            if (rbus_req[channel] == 0) begin
                next_state = S_FINISH;
            end
        end

        S_FINISH: 
        begin
            next_state = S_ARBITRATION;
        end

        default:
        begin
            next_state = S_RESET;
        end
        endcase
    end

    /***********************************************************************************************
    *   FSM Current State Output Logic
    ***********************************************************************************************/
    always_comb begin
        arb_enable              = 0;    
        bit_flip_err            = 0;
        keccak_enable           = 0;   
        keccak_load             = 0;

        raw_cnt_inc             = 0;  
        raw_cnt_clr             = 0;
        rbus_clear              = 0;
        rbus_reply              = 0;
        rounds_inc              = 0;

        set_debug               = 0;
    	set_kck                 = 0;
        set_trng                = 0;
        set_trf_pend            = 0;                
        trng_req                = 0;

        case (curr_state)
        S_RESET:
        begin
        end

        S_CLEAR_SPONGE: 
        begin
            keccak_load         = 1;
            keccak_enable       = 1;
            raw_cnt_clr         = 1;
        end            

        S_ARBITRATION: 
        begin
            arb_enable          = 1;
            if (rbus_req[channel] && true_mode == C_MODE_NORMAL) begin
                if (rbus_fresh[channel] == 1 ||  rawcnt >= max_trf-1) begin
                    raw_cnt_clr = 1;
                end
            end
        end

        S_PREPARE:
        begin
            if (true_mode == C_MODE_NORMAL) begin
                rounds_inc      = 1;
            end
            
            if (true_mode == C_MODE_DEBUG & config_reg.dbg_wait) begin
                set_trf_pend    = 1;
            end
        end

        S_TRNG_REQUEST: 
        begin
            trng_req            = 1;            
        end

        S_TRNG_READ:
        begin
            trng_req            = 1;    
            set_trng            = 1;        
        end

        S_TRNG_RELEASE:
        begin
        end

        S_DEBUG_TRANSFER_PENDING: 
        begin      
        end

        S_DEBUG_READ:
        begin
            set_debug           = 1;
        end

        S_KECCAK_LOAD:
        begin
            keccak_enable       = 1;
            keccak_load         = 1;
        end

        S_KECCAK_PREP: 
        begin
            keccak_enable       = 1;
        end

        S_KECCAK_READ:
        begin
            set_kck             = 1;
            if (keccak_done) begin
                rounds_inc      = 1;
            end 
        end

        S_RBUS_REPLY: 
        begin
            rbus_reply          = 1;  
            if (!rbus_req[channel] && !keccak_fresh && true_mode == C_MODE_NORMAL) begin
                raw_cnt_inc = 1;
            end    
        end

        S_FINISH: 
        begin
            rbus_clear          = 1;
             
        end
        
        default:
        begin
            bit_flip_err        = 1;
        end
        endcase
    end


    /***********************************************************************************************
    *   State Register
    ***********************************************************************************************/
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            curr_state <= S_RESET;
        end
        else begin
            curr_state <= next_state;
        end
    end

    /***********************************************************************************************
    *   Keccak data Register
    ***********************************************************************************************/   
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            keccak_data_in <= 0;
        end else begin
            if (set_trng & !mode_raw) begin
                keccak_data_in <= ptrng_data;
            end
        end
    end

    /***********************************************************************************************
    *   RBUS Data Register
    ***********************************************************************************************/
    genvar i;
    generate
        for (i = 0; i < G_NUM_RBUS_SLAVES; i++) begin
            always_ff @(posedge clk_sys_stealed or posedge rst) begin
                if (rst) begin
                    rbus_data[i] <= '0;
                end else begin
                    if (channel == i) begin
                        if (set_kck) begin
                            rbus_data[i] <= keccak_rate;
                        end else if (set_debug) begin
                            rbus_data[i] <= debug_val;
                        end else if (set_trng & mode_raw) begin
                            rbus_data[i] <= ptrng_data;
                        end else if (rbus_clear) begin
                            rbus_data[i] <= 'h0;
                        end
                    end;
                end
            end
        end
    endgenerate;

    /***********************************************************************************************
    *   True Mode Register
    ***********************************************************************************************/
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            true_mode <= 0;
        end else begin 
            case (config_reg.mode)            
            C_MODE_DEBUG:
            begin
                if (lock_bus == G_LOCK_KEY) begin
                    true_mode <= C_MODE_DEBUG;
                end else begin
                    true_mode <= C_MODE_NORMAL;
                end 
            end

            default:    true_mode <= config_reg.mode;
            endcase
        end
    end

    /***********************************************************************************************
    *   RAWCNT Register
    ***********************************************************************************************/   
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            rawcnt <= 11'b0;
        end else begin 
            if (raw_cnt_clr) begin
                rawcnt <= 11'b0;
            end else if (raw_cnt_inc) begin
                rawcnt <= rawcnt + 1;
            end
        end
    end

    /***********************************************************************************************
    *   RAWCNT was cleared flag
    ***********************************************************************************************/
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            raw_cleared <= 0;
        end else begin 
            if (raw_cnt_clr) begin
                raw_cleared <= 0;
            end else if (rbus_clear) begin
                raw_cleared <= 1;
            end
        end
    end

    /***********************************************************************************************
    *   Entropy Rounds Counter Register
    ***********************************************************************************************/
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            rounds_cnt <= 0;
        end else begin 
            if (rounds_inc) begin
                rounds_cnt <= rounds_cnt + 1;
            end else if (rbus_clear) begin
                rounds_cnt <= 0;
            end
        end
    end

    /***********************************************************************************************
    *   RBUS Grant Register
    ***********************************************************************************************/
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            rbus_gnt <= '{default: '0};  
        end else begin
            rbus_gnt[channel]  <= rbus_reply;
        end
    end

    /***********************************************************************************************
    *   PTRNG Request Register
    ***********************************************************************************************/
    always_ff @(posedge clk_sys_stealed or posedge rst) begin
        if (rst) begin
            ptrng_req <= 0;
        end else begin
            ptrng_req <= trng_req;
        end
    end

endmodule
