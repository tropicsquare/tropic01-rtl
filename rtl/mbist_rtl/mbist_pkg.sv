/***************************************************************************************************
* TSMBIST - Main Package
*
* For the license see LICENSE.md file in the root directory of source tree.
*
* Copyright (c) 2020-2025 Tropic Square s.r.o.
***************************************************************************************************/

package mbist_pkg;

    // BLOCK_ID_CODE
    const logic [15:0] C_ID_CODE = 16'h0320;

    // Precomputed CRC table
    const logic [31:0] C_CRC_TABLE [0:255] = {
        32'h00000000, 32'hC9D204F5, 32'h5A760D1F, 32'h93A409EA,
        32'hB4EC1A3E, 32'h7D3E1ECB, 32'hEE9A1721, 32'h274813D4,
        32'hA00A3089, 32'h69D8347C, 32'hFA7C3D96, 32'h33AE3963,
        32'h14E62AB7, 32'hDD342E42, 32'h4E9027A8, 32'h8742235D,
        32'h89C665E7, 32'h40146112, 32'hD3B068F8, 32'h1A626C0D,
        32'h3D2A7FD9, 32'hF4F87B2C, 32'h675C72C6, 32'hAE8E7633,
        32'h29CC556E, 32'hE01E519B, 32'h73BA5871, 32'hBA685C84,
        32'h9D204F50, 32'h54F24BA5, 32'hC756424F, 32'h0E8446BA,
        32'hDA5ECF3B, 32'h138CCBCE, 32'h8028C224, 32'h49FAC6D1,
        32'h6EB2D505, 32'hA760D1F0, 32'h34C4D81A, 32'hFD16DCEF,
        32'h7A54FFB2, 32'hB386FB47, 32'h2022F2AD, 32'hE9F0F658,
        32'hCEB8E58C, 32'h076AE179, 32'h94CEE893, 32'h5D1CEC66,
        32'h5398AADC, 32'h9A4AAE29, 32'h09EEA7C3, 32'hC03CA336,
        32'hE774B0E2, 32'h2EA6B417, 32'hBD02BDFD, 32'h74D0B908,
        32'hF3929A55, 32'h3A409EA0, 32'hA9E4974A, 32'h603693BF,
        32'h477E806B, 32'h8EAC849E, 32'h1D088D74, 32'hD4DA8981,
        32'h7D6F9A83, 32'hB4BD9E76, 32'h2719979C, 32'hEECB9369,
        32'hC98380BD, 32'h00518448, 32'h93F58DA2, 32'h5A278957,
        32'hDD65AA0A, 32'h14B7AEFF, 32'h8713A715, 32'h4EC1A3E0,
        32'h6989B034, 32'hA05BB4C1, 32'h33FFBD2B, 32'hFA2DB9DE,
        32'hF4A9FF64, 32'h3D7BFB91, 32'hAEDFF27B, 32'h670DF68E,
        32'h4045E55A, 32'h8997E1AF, 32'h1A33E845, 32'hD3E1ECB0,
        32'h54A3CFED, 32'h9D71CB18, 32'h0ED5C2F2, 32'hC707C607,
        32'hE04FD5D3, 32'h299DD126, 32'hBA39D8CC, 32'h73EBDC39,
        32'hA73155B8, 32'h6EE3514D, 32'hFD4758A7, 32'h34955C52,
        32'h13DD4F86, 32'hDA0F4B73, 32'h49AB4299, 32'h8079466C,
        32'h073B6531, 32'hCEE961C4, 32'h5D4D682E, 32'h949F6CDB,
        32'hB3D77F0F, 32'h7A057BFA, 32'hE9A17210, 32'h207376E5,
        32'h2EF7305F, 32'hE72534AA, 32'h74813D40, 32'hBD5339B5,
        32'h9A1B2A61, 32'h53C92E94, 32'hC06D277E, 32'h09BF238B,
        32'h8EFD00D6, 32'h472F0423, 32'hD48B0DC9, 32'h1D59093C,
        32'h3A111AE8, 32'hF3C31E1D, 32'h606717F7, 32'hA9B51302,
        32'hFADF3506, 32'h330D31F3, 32'hA0A93819, 32'h697B3CEC,
        32'h4E332F38, 32'h87E12BCD, 32'h14452227, 32'hDD9726D2,
        32'h5AD5058F, 32'h9307017A, 32'h00A30890, 32'hC9710C65,
        32'hEE391FB1, 32'h27EB1B44, 32'hB44F12AE, 32'h7D9D165B,
        32'h731950E1, 32'hBACB5414, 32'h296F5DFE, 32'hE0BD590B,
        32'hC7F54ADF, 32'h0E274E2A, 32'h9D8347C0, 32'h54514335,
        32'hD3136068, 32'h1AC1649D, 32'h89656D77, 32'h40B76982,
        32'h67FF7A56, 32'hAE2D7EA3, 32'h3D897749, 32'hF45B73BC,
        32'h2081FA3D, 32'hE953FEC8, 32'h7AF7F722, 32'hB325F3D7,
        32'h946DE003, 32'h5DBFE4F6, 32'hCE1BED1C, 32'h07C9E9E9,
        32'h808BCAB4, 32'h4959CE41, 32'hDAFDC7AB, 32'h132FC35E,
        32'h3467D08A, 32'hFDB5D47F, 32'h6E11DD95, 32'hA7C3D960,
        32'hA9479FDA, 32'h60959B2F, 32'hF33192C5, 32'h3AE39630,
        32'h1DAB85E4, 32'hD4798111, 32'h47DD88FB, 32'h8E0F8C0E,
        32'h094DAF53, 32'hC09FABA6, 32'h533BA24C, 32'h9AE9A6B9,
        32'hBDA1B56D, 32'h7473B198, 32'hE7D7B872, 32'h2E05BC87,
        32'h87B0AF85, 32'h4E62AB70, 32'hDDC6A29A, 32'h1414A66F,
        32'h335CB5BB, 32'hFA8EB14E, 32'h692AB8A4, 32'hA0F8BC51,
        32'h27BA9F0C, 32'hEE689BF9, 32'h7DCC9213, 32'hB41E96E6,
        32'h93568532, 32'h5A8481C7, 32'hC920882D, 32'h00F28CD8,
        32'h0E76CA62, 32'hC7A4CE97, 32'h5400C77D, 32'h9DD2C388,
        32'hBA9AD05C, 32'h7348D4A9, 32'hE0ECDD43, 32'h293ED9B6,
        32'hAE7CFAEB, 32'h67AEFE1E, 32'hF40AF7F4, 32'h3DD8F301,
        32'h1A90E0D5, 32'hD342E420, 32'h40E6EDCA, 32'h8934E93F,
        32'h5DEE60BE, 32'h943C644B, 32'h07986DA1, 32'hCE4A6954,
        32'hE9027A80, 32'h20D07E75, 32'hB374779F, 32'h7AA6736A,
        32'hFDE45037, 32'h343654C2, 32'hA7925D28, 32'h6E4059DD,
        32'h49084A09, 32'h80DA4EFC, 32'h137E4716, 32'hDAAC43E3,
        32'hD4280559, 32'h1DFA01AC, 32'h8E5E0846, 32'h478C0CB3,
        32'h60C41F67, 32'hA9161B92, 32'h3AB21278, 32'hF360168D,
        32'h742235D0, 32'hBDF03125, 32'h2E5438CF, 32'hE7863C3A,
        32'hC0CE2FEE, 32'h091C2B1B, 32'h9AB822F1, 32'h536A2604
    };

    // Test Types
    const logic[2:0] C_TST_X        = 3'b000;
    const logic[2:0] C_TST_C        = 3'b001;
    const logic[2:0] C_TST_SS       = 3'b010;
    const logic[2:0] C_TST_CRC      = 3'b011;
    const logic[2:0] C_MEM_CLR      = 3'b100;

    // Row Patterns
    const logic[1:0] C_RP_WX        = 2'b00;
    const logic[1:0] C_RP_RX        = 2'b01;
    const logic[1:0] C_RP_RXWY      = 2'b10;
    const logic[1:0] C_RP_SS        = 2'b11;

    // A/B Sel
    const logic     C_SEL_XA_YB     = 1'b0;
    const logic     C_SEL_XB_YA     = 1'b1;

    // Address UP/DW
    const logic     C_UP            = 1'b1;
    const logic     C_DW            = 1'b0;

    // Address UP/DW
    const logic     C_ADDRSEL_CNT   = 1'b0;
    const logic     C_ADDRSEL_CRC   = 1'b1;

    // Chip Select
    const logic     C_SEL_CTRL      = 1'b0;
    const logic     C_SEL_CRC       = 1'b1;

    // WDATA Sel
    const logic [1:0] C_WX          = 2'b10;
    const logic [1:0] C_WY          = 2'b01;
    const logic [1:0] C_WR          = 2'b11;

    // Fault Analysis Mode Indicator
    const logic     C_FA_MODE       = 1'b1;

    // Mem Sel Enabled Source
    const logic     C_MSES_SW       = 1'b0;
    const logic     C_MSES_HW       = 1'b1;

endpackage
