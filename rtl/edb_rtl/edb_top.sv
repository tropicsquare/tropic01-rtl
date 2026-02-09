/**************************************************************************************************
* Entropy Distribution Block Top 
*
*   -   Contains controller, regmap, arbiter and keccak top
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/
module edb_top import edb_pkg::*; #(
        parameter logic [31:0]     G_LOCK_KEY         = 32'h1234567,
        parameter int              G_NUM_RBUS_SLAVES  = 4
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and Reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic               clk_sys,
        input  logic               clk_sys_stealed,
        input  logic               rst,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // AHB Bus to register map
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic               ahb_hsel,
        input  logic               ahb_hwrite,
        input  logic [15:0]        ahb_haddr,
        input  logic [31:0]        ahb_hwdata,
        input  logic [2:0]         ahb_hsize,
        input  logic [1:0]         ahb_htrans,
        input  logic               ahb_hready_in,
        output logic               ahb_hready,
        output logic [31:0]        ahb_hrdata,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RBUS Slave(s)
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic               rbus_req    [G_NUM_RBUS_SLAVES],
        output logic               rbus_gnt    [G_NUM_RBUS_SLAVES],
        input  logic               rbus_fresh  [G_NUM_RBUS_SLAVES],
        output logic [31:0]        rbus_data   [G_NUM_RBUS_SLAVES],

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Entropy source output sampling
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic               ptrng_req,
        input  logic               ptrng_gnt,
        input  logic [31:0]        ptrng_data,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Others
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic               int_edb,
        output logic               bit_flip_err,

        input  logic [3:0]         rev_code,
        input  logic               scan_mode,
        input  logic [31:0]        lock_bus
    );


    localparam logic P_ONE = G_NUM_RBUS_SLAVES < 2;


    /***********************************************************************************************
    *   Core -> Reg. Map
    ***********************************************************************************************/
    logic                                        h2l_set_trf_pend;

    /***********************************************************************************************
    *   Reg. Map -> Core
    ***********************************************************************************************/
    t_config_reg                                 config_reg;
    logic [10:0]                                 rawcnt;
    logic                                        dbg_trf_pend;
    logic                                        l2h_dbg_int_en;
    logic [31:0]                                 l2h_debug_val;

    /***********************************************************************************************
    *   Control Signals
    ***********************************************************************************************/
    logic                                        kck_done;
    logic                                        kck_en;
    logic                                        kck_load;
    logic                                        kck_fresh;
    logic                                        arb_done;
    logic                                        arb_enable;
    logic                                        bit_flip_err_ctrl;
    logic                                        bit_flip_err_kck;
    
    /***********************************************************************************************
    *   Other
    ***********************************************************************************************/
    logic [31:0]                                 data_to_kck;
    logic [31:0]                                 data_from_kck;
    logic [$clog2(G_NUM_RBUS_SLAVES+P_ONE)-1:0]  channel;
   
    logic                                        d_ahb_addr_valid;
    logic                                        r_ahb_addr_valid;
    logic [31:0]                                 pio_data;

    assign ahb_hrdata = r_ahb_addr_valid ? pio_data : '0;
    assign d_ahb_addr_valid = ahb_haddr[15:2] <= 13'h4 && ahb_haddr[1:0] == 0;
    
    assign int_edb = l2h_dbg_int_en & dbg_trf_pend;

    assign bit_flip_err    = bit_flip_err_ctrl | bit_flip_err_kck;
    
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Valid address reg
    ///////////////////////////////////////////////////////////////////////////////////////////////
    
    always_ff @(posedge clk_sys or posedge rst) begin
        if ( rst ) begin
            r_ahb_addr_valid <= 1'b0;
        end else begin
            r_ahb_addr_valid <= d_ahb_addr_valid;
        end
    end


    edb_ctrl #(
        .G_LOCK_KEY             (G_LOCK_KEY),
        .G_NUM_RBUS_SLAVES      (G_NUM_RBUS_SLAVES),
        .P_ONE                  (P_ONE)
    )i_edb_ctrl(
        .clk_sys_stealed        (clk_sys_stealed),            
        .rst                    (rst),
        .config_reg             (config_reg),  
        .rawcnt                 (rawcnt),
        .dbg_trf_pend           (dbg_trf_pend),
        .debug_val              (l2h_debug_val),    
        .keccak_done            (kck_done),        
        .keccak_rate            (data_from_kck),        
        .arb_done               (arb_done),    
        .channel                (channel),    
        .ptrng_gnt              (ptrng_gnt),    
        .ptrng_data             (ptrng_data),    
        .rbus_gnt               (rbus_gnt),    
        .rbus_fresh             (rbus_fresh),    
        .rbus_data              (rbus_data),    
        .rbus_req               (rbus_req),    
        .ptrng_req              (ptrng_req),  
        .lock_bus               (lock_bus),     
        .arb_enable             (arb_enable),
        .set_trf_pend           (h2l_set_trf_pend), 
        .bit_flip_err           (bit_flip_err_ctrl),
        .keccak_data_in         (data_to_kck),        
        .keccak_enable          (kck_en),   
        .keccak_fresh           (kck_fresh),     
        .keccak_load            (kck_load)  
    );

    edb_reg_map i_edb_reg_map(
        .uclk                   (clk_sys),
        .scan_mode              (scan_mode),
        .reset                  (rst),
        .h2l_id_code            (C_ID_CODE),        
        .h2l_rev_code           (rev_code),                
        .h2l_dbg_trf_pend_set   (h2l_set_trf_pend),                               
        .h2l_rawcnt_out         (rawcnt),      
        .ahb_hwdata             (ahb_hwdata),    
        .ahb_hsel               (ahb_hsel),    
        .ahb_hwrite             (ahb_hwrite),    
        .ahb_haddr              (ahb_haddr[4:2]),    
        .ahb_hsize              (ahb_hsize),    
        .ahb_htrans             (ahb_htrans), 
        .ahb_hready_in          (ahb_hready_in),     
        .l2h_edb_mode           (config_reg.mode),        
        .l2h_debug_wait         (config_reg.dbg_wait),        
        .l2h_rounds_num         (config_reg.kck_rounds_num),        
        .l2h_max_transfers      (config_reg.max_trf),    
        .l2h_enpy_rounds_num    (config_reg.enpy_rounds),
        .l2h_dmy_rounds_num     (config_reg.dmy_rounds), 
        .l2h_dbg_trf_pend       (dbg_trf_pend),            
        .l2h_dbg_int_en         (l2h_dbg_int_en),        
        .l2h_debug_val          (l2h_debug_val),        
        .ahb_hready             (ahb_hready),    
        .ahb_hrdata             (pio_data)   
    );

   
    edb_keccak_top i_edb_keccak_top(
        .scan_mode              (scan_mode),
        .clk_sys_stealed        (clk_sys_stealed),                
        .rst                    (rst),    
        .enable                 (kck_en),    
        .load                   (kck_load), 
        .fresh                  (kck_fresh),   
        .rounds_num             (config_reg.kck_rounds_num),        
        .keccak_rate_in         (data_to_kck),            
        .keccak_rate_out        (data_from_kck),  
        .bit_flip_err           (bit_flip_err_kck),              
        .done                   (kck_done)
    );
    edb_arbiter #(
        .G_NUM_RBUS_SLAVES      (G_NUM_RBUS_SLAVES),
        .P_ONE                  (P_ONE)
    )i_edb_arbiter(
        .clk_sys                (clk_sys),
        .rst                    (rst),
        .enable                 (arb_enable),
        .rbus_req               (rbus_req),
        .channel                (channel),
        .done                   (arb_done)
    );
    




endmodule
