//------------------------------------------------------------------------------
// ntc_pkg.sv - Stub package for NTC (NVMe-to-CXL) adapter parameters
//------------------------------------------------------------------------------
// Provides width constants required by chai_nvm.sv. These match the NVMe
// specification and the original Intel CXL NVMe accelerator IP.
//
// This stub allows chai_nvm.sv to compile even though the NVMe accelerator
// is not active in the CapCXL design.
//------------------------------------------------------------------------------

package ntc_pkg;

  // NVMe command field widths
  parameter int NVME_CMD_CID_WIDTH     = 16;   // Command ID
  parameter int NVME_CMD_LBA_WIDTH     = 64;   // Logical Block Address
  parameter int NVME_CMD_OPCODE_WIDTH  = 8;    // NVMe opcode
  parameter int NVME_CMD_PRPADR_WIDTH  = 64;   // PRP address
  parameter int NVME_CMD_SECCNT_WIDTH  = 16;   // Sector count

  // NVMe device capability widths
  parameter int NVME_MAX_LBA_WIDTH     = 64;   // Max LBA
  parameter int NVME_MAX_NTAG_WIDTH    = 16;   // Max number of tags
  parameter int NVME_BLK_SIZE_WIDTH    = 32;   // Block size
  parameter int NVME_PAGE_SIZE_WIDTH   = 32;   // Page size
  parameter int NVME_MAX_XFR_WIDTH     = 32;   // Max transfer size
  parameter int NVME_CQSTS_WIDTH       = 16;   // Completion queue status

  // PCIe AVMM interface widths
  parameter int PCIE_AVMM_DATA_WIDTH   = 32;
  parameter int PCIE_AVMM_ADDR_WIDTH   = 64;

  // NTC data path widths
  parameter int CONTEXT_ID_WIDTH       = 16;
  parameter int NUM_DEVICES_WIDTH      = 4;
  parameter int IO_DATA_WIDTH          = 256;
  parameter int DATA_CPL_REQ_WIDTH     = 256;
  parameter int DATA_CPL_RSP_WIDTH     = 256;
  parameter int MEM_RD_ADDR_WIDTH      = 64;
  parameter int MEM_DATA_RSP_WIDTH     = 256;

endpackage
