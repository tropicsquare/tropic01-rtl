/**************************************************************************************************
* CPU Subsystem - CPU Data port pipeline
*
* IBEX CPU port MUST be pipelined to avoid timing issues. Stall is inserted to upstream bus
* on all accesses, therefore each data access address phase takes two cycles!
*
* This pipeline could be potentially implemented with stall inserted only on read access to
* rvalid signal of slave interface. Thus, write access would not stall, and it would be "posted"
* write. However, from documentation of LSU protocol, it seems that even write transfer requires
* rvalid signal to be set, so even write transfer would stall due to rvalid inserted stall.
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
**************************************************************************************************/

module cpuss_data_port_pipeline import cpuss_pkg::*; (

    // Clock and reset
    input  logic                                clk_sys_bus,
    input  logic                                rst,

    // Input Data port interface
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

    // Output Data port interface
    output logic                                p_cpu_data_req,
    input  logic                                p_cpu_data_gnt,
    input  logic                                p_cpu_data_rvalid,
    output logic                                p_cpu_data_we,
    output logic [C_CPUSS_BYTE_CNT-1:0]         p_cpu_data_be,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        p_cpu_data_addr,
    output logic [C_CPUSS_BUS_WIDTH-1:0]        p_cpu_data_wdata,
    output logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  p_cpu_data_wdata_intg,
    input  logic [C_CPUSS_BUS_WIDTH-1:0]        p_cpu_data_rdata,
    input  logic [C_CPUSS_DATA_INTG_WIDTH-1:0]  p_cpu_data_rdata_intg
);

    logic stall_from_p;

    // Pipeline slave to master interface
    always_ff @(posedge clk_sys_bus or posedge rst)
    begin
        if (rst) begin
            p_cpu_data_req <= '0;
            p_cpu_data_we <= '0;
            p_cpu_data_be <= '0;
            p_cpu_data_addr <= '0;
            p_cpu_data_wdata <= '0;
            p_cpu_data_wdata_intg <= '0;
        end else begin
            if (!stall_from_p) begin
                p_cpu_data_req <= cpu_data_req;
                p_cpu_data_we <= cpu_data_we;
                p_cpu_data_be <= cpu_data_be;
                p_cpu_data_addr <= cpu_data_addr;
                p_cpu_data_wdata <= cpu_data_wdata;
                p_cpu_data_wdata_intg <= cpu_data_wdata_intg;
            end
        end
    end

    // Stall on outgoing LSU insterface when LSU slave has request, but it
    // does not have grant.
    assign stall_from_p = p_cpu_data_req & (!p_cpu_data_gnt);

    // Stall back to incoming LSU interface when we get request incoming,
    // and we can sample it, so CPU master can change address.
    assign cpu_data_gnt = cpu_data_req & (!stall_from_p);

    always_ff @(posedge clk_sys_bus or posedge rst)
    begin
        if (rst) begin
            cpu_data_rdata      <= '0;
            cpu_data_rdata_intg <= '0;
            cpu_data_rvalid     <= '0;
        end else begin
            // Clock only when rdata are ready
            if (cpu_data_rvalid | p_cpu_data_rvalid) begin
                cpu_data_rdata      <= p_cpu_data_rdata;
                cpu_data_rdata_intg <= p_cpu_data_rdata_intg;
                cpu_data_rvalid     <= p_cpu_data_rvalid;
            end
        end
    end

endmodule