/**************************************************************************************************
* Flash controller module.
*
*  This module is not publicly available, as its functionality is tightly coupled to
*  licensed third-party intellectual property.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module fss_fctrl import fss_pkg::*; #(
        // Access / Lock key for manufacturing testability
        parameter logic [31:0]      G_LOCK_KEY                  = C_DEFAULT_LOCK_BUS
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Clock and reset
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic                clk_sys                     ,
        input  logic                rst_fctrl                   ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Main controller + configuration interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // Commands to kick-off an action
        input  logic [1:0]          do_trim                     ,
        input  logic [1:0]          do_prog                     ,
        input  logic [1:0]          do_read                     ,
        input  logic [1:0]          do_erase                    ,
        input  logic [1:0]          do_verf_erase               ,
        output logic [1:0]          fctrl_done                  ,
        output logic                fctrl_verif_err             ,

        // Metadata
        input  t_erase_kind         fl_erase_kind               ,
        input  t_src_kind           fl_read_src                 ,
        input  t_src_kind           fl_prog_src                 ,

        input  logic [127:0]        fl_prog_mask                ,
        input  logic [31:0]         fl_wdata                    ,
        input  logic [18:0]         fl_address                  ,
        output logic [31:0]         fl_rdata                    ,

        // Configuration
        input  logic [2:0]          fl_page_sel                 ,

        // Status signals
        output logic                status_active               ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Direct Register map interface
        ///////////////////////////////////////////////////////////////////////////////////////////

        // CONFIG
        input  logic                config_ecc_en               ,
        input  logic                config_vta_en               ,
        input  logic [1:0]          config_read_mode            ,
        input  logic                config_tmen                 ,

        // STATUS
        output logic                status_trim_sts_w           ,
        output logic                status_ecc_sec_f_hwset      ,
        output logic                status_ecc_ded_f_hwset      ,
        output logic                status_vt_rec_hwset         ,

        // TIMING_COURSE
        input  logic [7:0]          timing_course_10ns          ,
        input  logic [15:0]         timing_course_1us           ,

        // TIMING_*
        input  t_flash_timing       timing                      ,

        // Flash Memory Scrambling
        input  logic [3:0]          sector_scram [7]            ,
        input  logic [3:0]          page_scram   [10]           ,

        // Direct Macro control
        input  logic [1:0]          debug_en                    ,
        input  t_flash_ctrl_sigs    debug_sigs                  ,
        input  logic [16:0]         debug_a                     ,
        input  logic [38:0]         debug_data_in               ,
        output logic [38:0]         debug_data_out              ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // RAM Buffer interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                fctrl_ram_req               ,
        input  logic                fctrl_ram_done              ,
        output logic                fctrl_ram_wr_en             ,
        output logic [8:0]          fctrl_ram_addr              ,
        output logic [31:0]         fctrl_ram_wdata             ,

        input  logic [31:0]         ram_rdata                   ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Flash Memory Macro interface
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic  [16:0]        flash_a                     ,
        output logic  [38:0]        flash_din                   ,
        input  logic  [38:0]        flash_dout                  ,
        output t_flash_ctrl_sigs    flash                       ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Other signals
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]         lock_bus                    ,
        output logic                bit_flip_err
    );

    assign fctrl_done                  = '0;
    assign fctrl_verif_err             = '0;
    assign fl_rdata                    = '0;
    assign status_active               = '0;
    assign status_trim_sts_w           = '0;
    assign status_ecc_sec_f_hwset      = '0;
    assign status_ecc_ded_f_hwset      = '0;
    assign status_vt_rec_hwset         = '0;
    assign debug_data_out              = '0;
    assign fctrl_ram_req               = '0;
    assign fctrl_ram_wr_en             = '0;
    assign fctrl_ram_addr              = '0;
    assign fctrl_ram_wdata             = '0;
    assign flash_a                     = '0;
    assign flash_din                   = '0;
    assign flash                       = '{default: '0};
    assign bit_flip_err                = '0;

endmodule
