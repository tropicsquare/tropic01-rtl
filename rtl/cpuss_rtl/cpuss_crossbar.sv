/**************************************************************************************************
* CPU Subsystem - Main crossbar (CPU, Debugger -> Mems + Peripherals)
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cpuss_crossbar import cpuss_pkg::*; (

    // Clock and reset
    input  logic                                clk_sys_bus,
    input  logic                                rst,

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Slave interfaces
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // LSU Interface - CPU Data port interface
    input  logic                                cpu_data_req,
    output logic                                cpu_data_gnt,
    output logic                                cpu_data_rvalid,
    input  logic                                cpu_data_we,
    input  logic [C_CPUSS_BYTE_CNT-1:0]         cpu_data_be,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        cpu_data_addr,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        cpu_data_wdata,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  cpu_data_wdata_intg,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        cpu_data_rdata,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  cpu_data_rdata_intg,

    // LSU Interface - CPU Instruction port interface
    input  logic                                cpu_instr_req,
    output logic                                cpu_instr_gnt,
    output logic                                cpu_instr_rvalid,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        cpu_instr_addr,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        cpu_instr_rdata,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  cpu_instr_rdata_intg,

    // LSU Interface - TPDI Interface
    input  logic                                tpdi_req,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        tpdi_addr,
    input  logic                                tpdi_we,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        tpdi_wdata,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  tpdi_wdata_intg,
    input  logic [C_CPUSS_BYTE_CNT-1:0]         tpdi_be,

    output logic                                tpdi_gnt,
    output logic                                tpdi_rvalid,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        tpdi_rdata,

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Master interfaces
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Memory interface - Instruction ROM
    output logic [C_CPUSS_IROM_ADDR_WIDTH-1:0]  instr_rom_address,
    output logic                                instr_rom_read,

    input  logic [C_CPUSS_BUS_WIDTH-1:0]        instr_rom_data_out,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  instr_rom_data_out_intg,

    // Memory interface - Instruction RAM
    output logic [C_CPUSS_BUS_WIDTH-1:0]        instr_ram_data_in,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  instr_ram_data_in_intg,
    output logic [C_CPUSS_IRAM_ADDR_WIDTH-1:0]  instr_ram_address,
    output logic                                instr_ram_write,
    output logic                                instr_ram_read,
    output logic [C_CPUSS_BYTE_CNT-1:0]         instr_ram_byte_enable,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        instr_ram_data_out,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  instr_ram_data_out_intg,

    // Memory interface - Data RAM
    output logic [C_CPUSS_BUS_WIDTH-1:0]        data_ram_data_in,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  data_ram_data_in_intg,
    output logic [C_CPUSS_DRAM_ADDR_WIDTH-1:0]  data_ram_address,
    output logic                                data_ram_write,
    output logic                                data_ram_read,
    output logic [C_CPUSS_BYTE_CNT-1:0]         data_ram_byte_enable,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        data_ram_data_out,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  data_ram_data_out_intg,

    // AHB - Peripherals
    output logic                                periph_ahb_hsel,
    output logic                                periph_ahb_hwrite,
    output logic [2:0]                          periph_ahb_hsize,
    output logic [1:0]                          periph_ahb_htrans,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        periph_ahb_haddr,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        periph_ahb_hwdata,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        periph_ahb_hrdata,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  periph_ahb_hrdata_intg,
    input  logic                                periph_ahb_hready
);

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Load store unit bus definitions
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Master to Slave signals - Routed from Slave ports to master ports
    typedef struct {
        logic                         req;
        logic [C_CPUSS_BUS_WIDTH-1:0] addr;
        logic [C_CPUSS_BYTE_CNT-1:0]  be;
        logic                         we;
        logic [C_CPUSS_BUS_WIDTH-1:0] wdata;
        logic [C_CPUSS_DATA_INTG_WIDTH-1:0] wdata_intg;
    } t_ifc_m_to_s;

    // Slave to Master signals - Routed from Master ports to Slave ports!
    // We leave out gnt and rvalid, since Simple master interfaces always access memory which
    // never stalls, and always provides data in the next cycle!
    typedef logic [31:0] t_ifc_rdata;

    // Master interfaces (to Memories, and Debug module, NOT AHB!)
    t_ifc_m_to_s mast_ifc_m_to_s[C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT];
    t_ifc_rdata mast_ifc_rdata[C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT];
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0] mast_ifc_rdata_intg[C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT];

    // Slave Interfaces (from Instruction/Data port, Debugger and TPDI)
    t_ifc_m_to_s slv_ifc_m_to_s[C_CPUSSS_CROSSBAR_SLAVE_CNT];
    t_ifc_rdata slv_ifc_rdata[C_CPUSSS_CROSSBAR_SLAVE_CNT];
    logic [C_CPUSS_DATA_INTG_WIDTH-1:0] slv_ifc_rdata_intg[C_CPUSSS_CROSSBAR_SLAVE_CNT];

    // Attempt to acceess from each slave to each master - can be multiple outstanding (per slave)!
    logic [C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT-1:0][C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] access_req;

    // Accesses allowed from each slave to each master - can NOT be multiple outstanding (per slave)!
    // Should hold only single 1 within each array!
    logic [C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT-1:0][C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] access_ok;
    logic [C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT-1:0][C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] access_ok_q;
    logic [C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT-1:0][C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] access_ok_q_q;

    // Access to invalid memory location on slave interfaces
    logic [C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] inv_location_access;
    logic [C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] inv_location_access_q;
    logic [C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] inv_location_access_q_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // AHB port related signals
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // Attempt to access AHB port by each slave port
    logic [C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] ahb_acc_req;

    // Accessed allowed to AHB port by each slave port
    logic [C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] ahb_acc_ok;
    logic [C_CPUSSS_CROSSBAR_SLAVE_CNT-1:0] ahb_acc_ok_q;

    logic [31:0] ahb_wdata_d;
    logic [31:0] ahb_wdata_q;

    // Additional stall logic
    logic        periph_ahb_hready_q;
    logic        periph_ahb_hsel_q;

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Crossbar from all slave interfaces to IROM, IRAM, DRAM, Debug Memory
    // Makes use of the fact that memory NEVER stalls!
    // Design of Crossbar/arbitration is greatly simplified by this fact!
    // Conversion to AHB (which may stall) is done separate below!
    //
    // Arbitration on outgoing master interfaces to avoid stalls if multiple accesses are executed
    // from different slave ports to different master ports!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // i - iterate over masters, j - iterate over slaves
    genvar i,j;
    generate
        for (i=0; i<C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT; i++) begin : masters
            logic busy;

            for (j=0; j<C_CPUSSS_CROSSBAR_SLAVE_CNT; j++) begin : slaves

                // Decode access from each master to each slave!
                always_comb
                begin
                    if (slv_ifc_m_to_s[j].req &
                        (slv_ifc_m_to_s[j].addr >= C_CPUSS_MEM_ADDR_LOW[i]) &
                        (slv_ifc_m_to_s[j].addr <= C_CPUSS_MEM_ADDR_HIGH[i]))
                    begin
                        access_req[i][j] = 1'b1;
                    end else begin
                        access_req[i][j] = 1'b0;
                    end
                end

            end

            // Implement arbitration. Allow access to a master only by lowest index slave.
            // This only decodes highest priority slave currently trying to access i-th
            // master in one-hot.
            always_comb
            begin
                access_ok[i] = '0;
                busy = 1'b0;

                for (int k=0; k<C_CPUSSS_CROSSBAR_SLAVE_CNT; k++) begin
                    if (!busy & access_req[i][k]) begin
                        busy = 1'b1;
                        access_ok[i][k] = 1'b1;
                    end
                end
            end

            // Mux MASTER -> SLAVE control signals of slaves to selected master. Only single
            // slave can be selected per each master (access_ok[i] is one hot)!
            always_comb
            begin
                // By default, no access is selected
                mast_ifc_m_to_s[i].req = '0;
                mast_ifc_m_to_s[i].addr = '0;
                mast_ifc_m_to_s[i].be = '0;
                mast_ifc_m_to_s[i].we = '0;
                mast_ifc_m_to_s[i].wdata = '0;
                mast_ifc_m_to_s[i].wdata_intg = C_ECC_ZERO_DATA;

                for (int k=0; k<C_CPUSSS_CROSSBAR_SLAVE_CNT; k++)begin
                    if (access_ok[i][k]) begin
                        mast_ifc_m_to_s[i] = slv_ifc_m_to_s[k];
                    end
                end
            end

        end
    endgenerate

    // Register selected Master interface for read data muxing!
    always_ff @(posedge clk_sys_bus or posedge rst)
    begin
        if (rst) begin
            access_ok_q <= '0;
            access_ok_q_q <= '0;
        end else begin
            access_ok_q <= access_ok;
            access_ok_q_q <= access_ok_q;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Slave-to-master - Mux read data + add read data from AHB!
    ///////////////////////////////////////////////////////////////////////////////////////////////
    genvar k;
    generate
        for (k=0; k<C_CPUSSS_CROSSBAR_SLAVE_CNT; k++) begin : slaves

            ///////////////////////////////////////////////////////////////////////////////////////
            // Connect SLAVE->MASTER if particular slave interface is selected routed to this
            // master interface.
            ///////////////////////////////////////////////////////////////////////////////////////

            // Mux read data
            always_comb
            begin
                // By default, return nothing!
                slv_ifc_rdata[k] = '0;
                slv_ifc_rdata_intg[k] = C_ECC_ZERO_DATA;

                //  MUX with AHB read data
                if (ahb_acc_ok_q[k]) begin
                    slv_ifc_rdata[k] = periph_ahb_hrdata;
                    slv_ifc_rdata_intg[k] = periph_ahb_hrdata_intg;
                end

                // Mux read data from chosen interface one cycle later!
                for (int l=0; l<C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT; l++) begin
                    if (access_ok_q_q[l][k]) begin
                        slv_ifc_rdata[k] = mast_ifc_rdata[l];
                        slv_ifc_rdata_intg[k] = mast_ifc_rdata_intg[l];
                    end
                end
            end

        end
    endgenerate

    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Access to AHB Master port
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // l - iterate over slaves
    genvar l;
    generate
        for(l=0; l<C_CPUSSS_CROSSBAR_SLAVE_CNT; l++) begin : slaves_ahb

            // Decode attempt to acess AHB region by any LSU slave port
            always_comb
            begin
                if (slv_ifc_m_to_s[l].req &
                    (slv_ifc_m_to_s[l].addr >= C_CPUSS_AHB_ADDR_LOW) &
                    (slv_ifc_m_to_s[l].addr <= C_CPUSS_AHB_ADDR_HIGH))
                begin
                    ahb_acc_req[l] = 1'b1;
                end else begin
                    ahb_acc_req[l] = 1'b0;
                end
            end

        end
    endgenerate

    // Decode access granted, only one highest priority slave port.
    always_comb
    begin
        logic busy;
        busy = 1'b0;
        ahb_acc_ok = '0;

        for (int k=0; k<C_CPUSSS_CROSSBAR_SLAVE_CNT; k++) begin

            // We need to insert stall to decoding of next AHB transfer.
            // If periph_ahb_* bus stalls, we must NOT change AHB address in the cycle
            // when the stall occurred (periph_ahb_hready=0). But, since we decode
            // next AHB addres combinatorially (based on ahb_acc_ok), we need to use
            // registered version of the ahb_hready, so that the address changes only
            // once the hready is high.
            // So, the best option would be to stall by condition:
            //   periph_ahb_hready == 1 && periph_ahb_hready_q == 1
            // However, this would make "ahb_acc_ok" combinatorially dependant on
            // periph_ahb_hready. This may cause timing / max frequency issues.
            // Instead, we register "periph_ahb_hsel", and use this to gate the
            // back-to-back transfer going to AHB. It is equivalent to assuming that
            // slave would always stall. This might not be the case, but it should not
            // cause functional issues, it should only stall back-to-back transfer
            // by one clock cycle more!
            // This approach is chosen as risk reduction close before Tropic01
            // production tapeout!

            if (!busy & ahb_acc_req[k] &
                 // Stall conditions:
                 periph_ahb_hready_q & !periph_ahb_hsel_q)
            begin
                busy = 1'b1;
                ahb_acc_ok[k] = 1'b1;
            end
        end
    end

    // Mux slave interface to AHB master port
    always_comb
    begin
        periph_ahb_hsel = 1'b0;
        periph_ahb_hwrite = 1'b0;
        periph_ahb_hsize = '0;
        periph_ahb_htrans = '0;  // IDLE transfer
        periph_ahb_haddr = '0;
        ahb_wdata_d = '0;

        for (int k=0; k<C_CPUSSS_CROSSBAR_SLAVE_CNT; k++) begin
            if (ahb_acc_ok[k]) begin
                periph_ahb_hsel = 1'b1;                     // No need to decode, acess must be already outstanding
                periph_ahb_hwrite = slv_ifc_m_to_s[k].we;
                periph_ahb_hsize = 3'b010;                  // Ignore access size, always assume 32 bit
                periph_ahb_htrans = 2'b10;                  // Assume non-sequential transfer
                periph_ahb_haddr = slv_ifc_m_to_s[k].addr;
                ahb_wdata_d = slv_ifc_m_to_s[k].wdata;
            end
        end
    end

    // Register selected slave port, and write data
    always_ff @(posedge clk_sys_bus or posedge rst)
    begin
        if (rst) begin
            ahb_acc_ok_q <= '0;
            ahb_wdata_q <= '0;
        end else begin

            // If stall occurs, do not update since bus throttles
            if (periph_ahb_hready) begin
                ahb_acc_ok_q <= ahb_acc_ok;

                // Choose data from selected slave and register them. For AHB, write data
                // must be provided one clock cycle later, but LSU protocol provides them
                // in the same cycle!
                ahb_wdata_q <= ahb_wdata_d;
            end
        end
    end

    // Propagate write data to HADDR from selected slave port
    assign periph_ahb_hwdata = ahb_wdata_q;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Detection of access to undefined memory location
    ///////////////////////////////////////////////////////////////////////////////////////////////
    genvar m;
    generate
        for (m=0; m<C_CPUSSS_CROSSBAR_SLAVE_CNT; m++) begin : slaves_inv_access

            always_comb
            begin
                inv_location_access[m] = 1'b0;

                if (slv_ifc_m_to_s[m].req) begin

                    // If access comes, by default assume it goes to invalid location!
                    inv_location_access[m] = 1'b1;

                    // Decode if access goes to any master interfaces.
                    // Set invalid access low if yes.
                    for (int n=0; n<C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT; n++) begin
                        if (access_req[n][m]) begin
                            inv_location_access[m] = 1'b0;
                        end
                    end

                    // Decode if access is going to AHB interface, set invalid access low if yes
                    if ((slv_ifc_m_to_s[m].addr >= C_CPUSS_AHB_ADDR_LOW) &
                        (slv_ifc_m_to_s[m].addr <= C_CPUSS_AHB_ADDR_HIGH))
                    begin
                        inv_location_access[m] = 1'b0;
                    end
                end
            end
        end
    endgenerate

    always_ff @(posedge clk_sys_bus or posedge rst)
    begin
        if (rst) begin
            inv_location_access_q <= '0;
            inv_location_access_q_q <= '0;
            periph_ahb_hready_q <= '1;
            periph_ahb_hsel_q <= '0;
        end else begin
            inv_location_access_q <= inv_location_access;
            inv_location_access_q_q <= inv_location_access_q;
            periph_ahb_hready_q <= periph_ahb_hready;
            periph_ahb_hsel_q <= periph_ahb_hsel;
        end
    end


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Interface connections
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Slave Interfaces
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // CPU Data port
    assign slv_ifc_m_to_s[0].req = cpu_data_req;
    assign slv_ifc_m_to_s[0].addr = cpu_data_addr;
    assign slv_ifc_m_to_s[0].be = cpu_data_be;
    assign slv_ifc_m_to_s[0].we = cpu_data_we;
    assign slv_ifc_m_to_s[0].wdata = cpu_data_wdata;
    assign slv_ifc_m_to_s[0].wdata_intg = cpu_data_wdata_intg;

    assign cpu_data_rdata = slv_ifc_rdata[0];
    assign cpu_data_rdata_intg = slv_ifc_rdata_intg[0];
    // Only AHB has capability to stall, other masters always grant and read valid
    always_comb
    begin
        cpu_data_gnt = inv_location_access[0];
        cpu_data_rvalid = inv_location_access_q_q[0];

        if (ahb_acc_ok[0] & periph_ahb_hready)
            cpu_data_gnt = 1'b1;
        if (ahb_acc_ok_q[0] & periph_ahb_hready)
            cpu_data_rvalid = 1'b1;

        for (int i=0; i<C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT; i++) begin
            if (access_ok[i][0])
                cpu_data_gnt = 1'b1;
            if (access_ok_q_q[i][0])
                cpu_data_rvalid = 1'b1;
        end
    end

    // TPDI
    assign slv_ifc_m_to_s[1].req = tpdi_req;
    assign slv_ifc_m_to_s[1].addr = tpdi_addr;
    assign slv_ifc_m_to_s[1].be = tpdi_be;
    assign slv_ifc_m_to_s[1].we = tpdi_we;
    assign slv_ifc_m_to_s[1].wdata = tpdi_wdata;
    assign slv_ifc_m_to_s[1].wdata_intg = tpdi_wdata_intg;

    assign tpdi_rdata = slv_ifc_rdata[1];
    // Only AHB has capability to stall, other masters always grant and read valid
    always_comb
    begin
        tpdi_gnt = inv_location_access[1];
        tpdi_rvalid = inv_location_access_q_q[1];

        if (ahb_acc_ok[1] & periph_ahb_hready)
            tpdi_gnt = 1'b1;
        if (ahb_acc_ok_q[1] & periph_ahb_hready)
            tpdi_rvalid = 1'b1;

        for (int i=0; i<C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT; i++) begin
            if (access_ok[i][1])
                tpdi_gnt = 1'b1;
            if (access_ok_q_q[i][1])
                tpdi_rvalid = 1'b1;
        end
    end

    // CPU Instruction port
    assign slv_ifc_m_to_s[2].req = cpu_instr_req;
    assign slv_ifc_m_to_s[2].addr = cpu_instr_addr;
    assign slv_ifc_m_to_s[2].be = 4'hF; // Always fetches whole word!
    assign slv_ifc_m_to_s[2].we = 1'b0; // No write from Instruction port!
    assign slv_ifc_m_to_s[2].wdata = 32'h00000000;
    assign slv_ifc_m_to_s[2].wdata_intg = C_ECC_ZERO_DATA;

    assign cpu_instr_rdata = slv_ifc_rdata[2];
    assign cpu_instr_rdata_intg = slv_ifc_rdata_intg[2];
    // Only AHB has capability to stall, other masters always grant and read valid
    always_comb
    begin
        cpu_instr_gnt = inv_location_access[2];
        cpu_instr_rvalid = inv_location_access_q_q[2];

        if (ahb_acc_ok[2] & periph_ahb_hready)
            cpu_instr_gnt = 1'b1;
        if (ahb_acc_ok_q[2] & periph_ahb_hready)
            cpu_instr_rvalid = 1'b1;

        for (int i=0; i<C_CPUSSS_CROSSBAR_SIMPLE_MASTER_CNT; i++) begin
            if (access_ok[i][2])
                cpu_instr_gnt = 1'b1;
            if (access_ok_q_q[i][2])
                cpu_instr_rvalid = 1'b1;
        end
    end

    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Master Interfaces
    ///////////////////////////////////////////////////////////////////////////////////////////////

    // IROM
    assign instr_rom_address = mast_ifc_m_to_s[0].addr;
    assign instr_rom_read = mast_ifc_m_to_s[0].req & (!mast_ifc_m_to_s[0].we);

    assign mast_ifc_rdata[0] = instr_rom_data_out;
    assign mast_ifc_rdata_intg[0] = instr_rom_data_out_intg;

    // IRAM
    assign instr_ram_data_in = mast_ifc_m_to_s[1].wdata;
    assign instr_ram_data_in_intg = mast_ifc_m_to_s[1].wdata_intg;
    assign instr_ram_address = mast_ifc_m_to_s[1].addr;
    assign instr_ram_write = (mast_ifc_m_to_s[1].req & mast_ifc_m_to_s[1].we);
    assign instr_ram_read = mast_ifc_m_to_s[1].req;
    assign instr_ram_byte_enable = mast_ifc_m_to_s[1].be;

    assign mast_ifc_rdata[1] = instr_ram_data_out;
    assign mast_ifc_rdata_intg[1] = instr_ram_data_out_intg;

    // DRAM
    assign data_ram_data_in = mast_ifc_m_to_s[2].wdata;
    assign data_ram_data_in_intg = mast_ifc_m_to_s[2].wdata_intg;
    assign data_ram_address = mast_ifc_m_to_s[2].addr;
    assign data_ram_write = (mast_ifc_m_to_s[2].req & mast_ifc_m_to_s[2].we);
    assign data_ram_read = mast_ifc_m_to_s[2].req;
    assign data_ram_byte_enable = mast_ifc_m_to_s[2].be;

    assign mast_ifc_rdata[2] = data_ram_data_out;
    assign mast_ifc_rdata_intg[2] = data_ram_data_out_intg;


    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////
    // Assertions
    ///////////////////////////////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////

// synthesis translate_off
// synthesis translate_on

endmodule