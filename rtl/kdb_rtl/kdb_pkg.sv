/***************************************************************************************************
* Key Distribution Block - Main Package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

package kdb_pkg;

  const logic [15 : 0] C_KDB_ID_CODE = 16'h0430;

  ////////////////////////////////////////////////////////////////////
  // AHB memory regions
  ////////////////////////////////////////////////////////////////////

  localparam logic [15 : 0] C_RM_ADDR_LOW           = 16'h0000;
  localparam logic [15 : 0] C_RM_ADDR_HIGH          = 16'h0014;
        
  localparam logic [15 : 0] C_CMEM_ADDR_LOW         = 16'h1000;
  localparam int            C_CMEM_ADDR_ENTRY_SIZE  = 'h10;


  ////////////////////////////////////////////////////////////////////
  // Indexes of master interfaces (DEBUG, PUF, DMI)
  ////////////////////////////////////////////////////////////////////

  // number of other masters then DMI ones (ERROR, DEBUG, PUF)
  localparam int C_NUM_NONDMI_MASTERS = 3;

  localparam int C_ERROR_MASTER_IDX = 0;
  localparam int C_DEBUG_MASTER_IDX = 1;
  localparam int C_PUF_MASTER_IDX = 2;
  localparam int C_DMI_BASE_MASTER_IDX = 3;

  ////////////////////////////////////////////////////////////////////
  // Configuration Memory record
  ////////////////////////////////////////////////////////////////////

  typedef struct {
    logic [3 : 0]  slot_size;
    logic [31 : 0] dmi_base_address;
    logic          puf_lp;
    logic [7 : 0]  puf_offset;
    logic [20 : 0] puf_challenge;
    logic [7 : 0]  key_type;
  } T_CMEM_UNPACKED;

  typedef struct packed {
    // 0x03
    logic [31 : 0]  _reserved_03;
    // 0x02
    logic [31 : 0]  dmi_base_address;
    // 0x01
    logic [31 : 21] _reserved_01;
    logic [20 : 0]  puf_challenge;
    // 0x00
    logic [31 : 25] _reserved_00_1;
    logic [24 : 24] puf_lp;
    logic [23 : 20] _reserved_00_0;
    logic [19 : 16] slot_size;
    logic [15 : 8]  puf_offset;
    logic [7 : 0]   key_type;
  } T_CMEM_PACKED;

  typedef union packed {
    T_CMEM_PACKED         sview;
    logic [3 : 0][31 : 0] aview;
  } T_CMEM_UNION;

endpackage
