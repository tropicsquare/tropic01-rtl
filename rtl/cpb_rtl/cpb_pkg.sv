/***************************************************************************************************
* Command Processing Block - Main Package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

package cpb_pkg;

const logic [15 : 0]        C_CPB_ID_CODE   = 16'h0040;

////////////////////////////////////////////////////////////////////
// STATUS register
////////////////////////////////////////////////////////////////////

typedef enum logic [3:0] {
    e_COM_AUTORIZED     = 4'b0001,
    e_COM_UNAUTORIZED   = 4'b0010,
    e_COM_INVALID       = 4'b0100,
    e_DECS_ERR          = 4'b1000
} T_STATUS_PCR;

// Not packed structure, has to be explicitlly mapped to logic
typedef struct {
    logic                       sec;
    logic                       rua;
    T_STATUS_PCR                pcr;
    logic                       cna;
    logic                       pcd;
} T_STATUS_REG;

////////////////////////////////////////////////////////////////////
// PCR_RES register
////////////////////////////////////////////////////////////////////

// Not packed structure, has to be explicitlly mapped to logic
typedef struct {
    logic    [7:0]   cmd_id;
    logic    [3:0]   coi_id;
} T_PCR_RES_REG;


////////////////////////////////////////////////////////////////////
// USER ACCESS DESCRIPTOR
////////////////////////////////////////////////////////////////////

typedef struct packed {
    logic       [ 7 : 0]        dmask;
    logic       [ 3 : 0]        dlsb;
    logic       [ 3 : 0]        dcoix;
    logic       [ 7 : 0]        did;
} T_PCHECK_DESCRIPTOR;


endpackage
