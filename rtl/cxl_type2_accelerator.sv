//------------------------------------------------------------------------------
// CXL Type 2 Accelerator Wrapper (Port 0 - x8)
//------------------------------------------------------------------------------
// Implements a CXL Type 2 device (CXL.cache + CXL.mem) with:
//   - Capability Extension Unit (CEU) for token verification
//   - Shadow registers for base+bounds enforcement (CHERI-style)
//   - Secure communication channel with host CPU
//   - MMIO doorbell for compiler<->CEU communication
//
// CXL Type 2 = accelerator with coherent access to host memory (CXL.cache)
//              and host-accessible device memory (CXL.mem)
//
// The CEU sits on the address translation path. Every memory request from
// the host goes through the CEU, which verifies the capability token in
// the LAM bits before allowing access.
//------------------------------------------------------------------------------

module cxl_type2_accelerator
  import capcxl_pkg::*;
(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- CXL.cache interface (to host memory, coherent) ---
  // Request channel (device -> host)
  output logic                          cache_req_valid,
  output logic [PHYS_ADDR_WIDTH-1:0]   cache_req_addr,
  output logic [2:0]                    cache_req_type,
  output logic [511:0]                  cache_req_data,
  input  logic                          cache_req_ready,
  // Response channel (host -> device)
  input  logic                          cache_rsp_valid,
  input  logic [511:0]                  cache_rsp_data,
  input  logic [1:0]                    cache_rsp_status,
  output logic                          cache_rsp_ready,

  // --- CXL.mem interface (host -> device memory) ---
  // From CXL IP after protocol decode
  input  logic                          mem_req_valid,
  input  logic [PHYS_ADDR_WIDTH-1:0]   mem_req_addr,
  input  logic [2:0]                    mem_req_type,    // {X, W, R}
  input  logic [511:0]                  mem_req_data,
  output logic                          mem_req_ready,
  // Response back to host
  output logic                          mem_rsp_valid,
  output logic [511:0]                  mem_rsp_data,
  output logic [1:0]                    mem_rsp_status,  // 00=OK, 01=FAULT, 10=ERR
  input  logic                          mem_rsp_ready,

  // --- Local device memory interface (Avalon-MM master) ---
  output logic [PHYS_ADDR_WIDTH-1:0]   local_mem_address,
  output logic                          local_mem_read,
  output logic                          local_mem_write,
  output logic [511:0]                  local_mem_writedata,
  output logic [63:0]                   local_mem_byteenable,
  input  logic [511:0]                  local_mem_readdata,
  input  logic                          local_mem_readdatavalid,
  input  logic                          local_mem_waitrequest,

  // --- MMIO CEU doorbell interface (from CAFU AVMM) ---
  input  logic [15:0]                   ceu_avmm_address,
  input  logic                          ceu_avmm_read,
  input  logic                          ceu_avmm_write,
  input  logic [63:0]                   ceu_avmm_writedata,
  input  logic [7:0]                    ceu_avmm_byteenable,
  output logic [63:0]                   ceu_avmm_readdata,
  output logic                          ceu_avmm_readdatavalid,
  output logic                          ceu_avmm_waitrequest,

  // --- Interrupt outputs ---
  output logic                          fault_irq,

  // --- Status ---
  output logic                          link_up,
  output cxl_device_type_t              device_type
);

  assign device_type = CXL_TYPE2;

  //--------------------------------------------------------------------------
  // CEU instance - sits on the CXL.mem request path
  //--------------------------------------------------------------------------
  logic                          ceu_req_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   ceu_req_addr;
  logic                          ceu_req_ready;
  logic                          ceu_rsp_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   ceu_rsp_addr;
  logic                          ceu_rsp_fault;
  ceu_status_t                   ceu_rsp_status;

  shadow_reg_entry_t             shadow_regs [SHADOW_REG_COUNT];

  capability_extension_unit u_ceu (
    .clk                (clk),
    .rst_n              (rst_n),

    // Address verification path
    .req_valid          (ceu_req_valid),
    .req_addr           (ceu_req_addr),
    .req_is_cxl         (1'b1),
    .req_access_type    (mem_req_type),
    .req_ready          (ceu_req_ready),

    .rsp_valid          (ceu_rsp_valid),
    .rsp_addr           (ceu_rsp_addr),
    .rsp_fault          (ceu_rsp_fault),
    .rsp_status         (ceu_rsp_status),
    .rsp_ready          (mem_rsp_ready),

    .shadow_regs        (shadow_regs),

    // MMIO doorbell
    .avmm_address       (ceu_avmm_address),
    .avmm_read          (ceu_avmm_read),
    .avmm_write         (ceu_avmm_write),
    .avmm_writedata     (ceu_avmm_writedata),
    .avmm_byteenable    (ceu_avmm_byteenable),
    .avmm_readdata      (ceu_avmm_readdata),
    .avmm_readdatavalid (ceu_avmm_readdatavalid),
    .avmm_waitrequest   (ceu_avmm_waitrequest),

    // SPDM key (not connected in this wrapper - use capcxl_g5x8x2_top instead)
    .spdm_derived_key   ({XOR_KEY_WIDTH{1'b0}}),
    .spdm_key_valid     (1'b0),

    .fault_irq          (fault_irq)
  );

  //--------------------------------------------------------------------------
  // CXL.mem request path: Host -> CEU -> Local Memory
  //--------------------------------------------------------------------------
  // Feed incoming CXL.mem requests through the CEU for verification
  assign ceu_req_valid = mem_req_valid;
  assign ceu_req_addr  = mem_req_addr;
  assign mem_req_ready = ceu_req_ready;

  // Pipeline register for data (aligns with CEU latency)
  logic [511:0] mem_data_pipe;
  logic [2:0]   mem_type_pipe;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mem_data_pipe <= '0;
      mem_type_pipe <= '0;
    end else if (ceu_req_ready && mem_req_valid) begin
      mem_data_pipe <= mem_req_data;
      mem_type_pipe <= mem_req_type;
    end
  end

  // After CEU verification, route to local memory or return fault
  typedef enum logic [1:0] {
    MEM_IDLE,
    MEM_ACCESS,
    MEM_WAIT_RSP
  } mem_state_t;

  mem_state_t mem_state;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mem_state          <= MEM_IDLE;
      local_mem_address  <= '0;
      local_mem_read     <= 1'b0;
      local_mem_write    <= 1'b0;
      local_mem_writedata <= '0;
      local_mem_byteenable <= '0;
      mem_rsp_valid      <= 1'b0;
      mem_rsp_data       <= '0;
      mem_rsp_status     <= '0;
    end else begin
      case (mem_state)
        MEM_IDLE: begin
          mem_rsp_valid <= 1'b0;
          if (ceu_rsp_valid) begin
            if (ceu_rsp_fault) begin
              // Return fault response to host
              mem_rsp_valid  <= 1'b1;
              mem_rsp_data   <= '0;
              mem_rsp_status <= 2'b01; // FAULT
              mem_state      <= MEM_IDLE;
            end else begin
              // Verified - issue to local memory
              local_mem_address    <= ceu_rsp_addr;
              local_mem_read       <= mem_type_pipe[0]; // R bit
              local_mem_write      <= mem_type_pipe[1]; // W bit
              local_mem_writedata  <= mem_data_pipe;
              local_mem_byteenable <= {64{1'b1}};
              mem_state            <= MEM_ACCESS;
            end
          end
        end

        MEM_ACCESS: begin
          if (!local_mem_waitrequest) begin
            local_mem_read  <= 1'b0;
            local_mem_write <= 1'b0;
            if (mem_type_pipe[0]) // Read - wait for data
              mem_state <= MEM_WAIT_RSP;
            else begin // Write - done
              mem_rsp_valid  <= 1'b1;
              mem_rsp_data   <= '0;
              mem_rsp_status <= 2'b00; // OK
              mem_state      <= MEM_IDLE;
            end
          end
        end

        MEM_WAIT_RSP: begin
          if (local_mem_readdatavalid) begin
            mem_rsp_valid  <= 1'b1;
            mem_rsp_data   <= local_mem_readdata;
            mem_rsp_status <= 2'b00; // OK
            mem_state      <= MEM_IDLE;
          end
        end

        default: begin
          mem_state <= MEM_IDLE;
        end
      endcase
    end
  end

  //--------------------------------------------------------------------------
  // CXL.cache interface (device-initiated coherent access to host memory)
  //--------------------------------------------------------------------------
  // Directly exposed for accelerator logic to use.
  // The accelerator fabric connects here to issue coherent reads/writes
  // to host memory via CXL.cache protocol.
  assign cache_rsp_ready = 1'b1; // Always accept responses
  assign link_up = rst_n; // Simplified - real design checks CXL link training

endmodule
