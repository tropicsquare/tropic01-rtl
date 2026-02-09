/**************************************************************************************************
* OTP Subsystem Main Controller -- Firewall
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module otpss_ctrl_firewall import otpss_pkg::*; #(
        parameter int                           G_NUM_DMIS                  ,
        parameter logic [2047:0]                G_DMI_RIGHTS  [G_NUM_DMIS]  ,
        parameter logic [2047:0]                G_AHB_RIGHTS                ,
        parameter logic [  31:0]                G_LOCK_KEY
    )(
        ///////////////////////////////////////////////////////////////////////////////////////////
        // Lock Bus Value
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [31:0]                     i_lock_bus                  ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        // Adresses (dmi, ahb read, ahb write), DMI index, Test enable
        ///////////////////////////////////////////////////////////////////////////////////////////
        input  logic [12:0]                     i_ahb_addr                  ,
        input  logic [$clog2(G_NUM_DMIS)-1:0]   i_dmi_req_idx               ,
        input  logic [31:0]                     i_dmi_address               ,
        input  logic [12:0]                     i_prog_addr                 ,
        input  logic                            i_test_en                   ,

        ///////////////////////////////////////////////////////////////////////////////////////////
        //  Authorization and Test enable pass
        ///////////////////////////////////////////////////////////////////////////////////////////
        output logic                            o_ahb_auth_r                ,
        output logic                            o_ahb_auth_w                ,
        output logic                            o_dmi_auth                  ,
        output logic                            o_test_en
    );

    always_comb begin : dmi_auth_proc
        if (i_dmi_address[31:13] == 0
            && G_DMI_RIGHTS[i_dmi_req_idx][i_dmi_address[12:0]>>2] == 1'b1
        ) begin
            o_dmi_auth = 1'b1;
        end
        else begin
            o_dmi_auth = 1'b0;
        end
    end

    always_comb begin : ahb_read_auth_proc
        if (i_lock_bus == G_LOCK_KEY
         || G_AHB_RIGHTS[i_ahb_addr[12:0]>>2] == 1'b1
        ) begin
            o_ahb_auth_r = 1'b1;
        end
        else begin
            o_ahb_auth_r = 1'b0;
        end
    end
    
    always_comb begin : ahb_write_auth_proc
        if (i_lock_bus == G_LOCK_KEY
         || G_AHB_RIGHTS[i_prog_addr[12:0]>>2] == 1'b1
        ) begin
            o_ahb_auth_w = 1'b1;
        end
        else begin
            o_ahb_auth_w = 1'b0;
        end
    end

    always_comb begin : test_en_proc
        if (i_lock_bus == G_LOCK_KEY && i_test_en == 1'b1) begin
            o_test_en = 1'b1;
        end
        else begin
            o_test_en = 1'b0;
        end
    end
    
endmodule