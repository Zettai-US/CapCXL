//------------------------------------------------------------------------------
// cxl_mem_expansion_chip_defines.svh - Stub header
//------------------------------------------------------------------------------
// This file replaces the missing Intel CXL IP header that was located at:
//   /nfs/prj/cxl/qts/ips/cxl_mem_expansion_0.3.1/source/config/...
//
// The original header provided chip-level defines for the CXL memory expansion
// IP. Since the CapCXL design replaces the NVMe chai_nvm module with the
// CEU/SAT security architecture, this stub provides an empty placeholder to
// allow chai_nvm.sv to compile without errors.
//
// The chai_nvm module is retained in the Qsys system for backward
// compatibility but is not used in the CapCXL data path.
//------------------------------------------------------------------------------

`ifndef CXL_MEM_EXPANSION_CHIP_DEFINES_SVH
`define CXL_MEM_EXPANSION_CHIP_DEFINES_SVH

// No chip-level defines needed for CapCXL stub build

`endif
