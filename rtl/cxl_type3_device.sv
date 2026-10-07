//------------------------------------------------------------------------------
// CXL Type 3 Device Wrapper (Port 1 - x8)
//------------------------------------------------------------------------------
// Implements a CXL Type 3 memory expander with device-side access control.
// Responsibilities:
//   - CXL.mem protocol handling (memory read/write from multiple hosts)
//   - SAT (Source Address Table) based inter-host access control
//   - DCD (Dynamic Capacity Device) region management
//   - Global user group enforcement for shared memory
//   - Index checking from device side
//
// The key insight: CXL hardware + SAT table handles inter-host isolation.
// The CEU on each host handles intra-host (application-level) isolation.
// Together they provide end-to-end capability-based protection for
// disaggregated memory.
//------------------------------------------------------------------------------

module cxl_type3_device
  import capcxl_pkg::*;
(
  input  logic                          clk,
  input  logic                          rst_n,

  // --- CXL.mem interface (from CXL IP, host-initiated) ---
  input  logic                          mem_req_valid,
  input  logic [PHYS_ADDR_WIDTH-1:0]   mem_req_addr,
  input  logic [15:0]                   mem_req_host_id,
  input  logic [2:0]                    mem_req_type,     // {X, W, R}
  input  logic [511:0]                  mem_req_data,
  output logic                          mem_req_ready,

  output logic                          mem_rsp_valid,
  output logic [511:0]                  mem_rsp_data,
  output logic [1:0]                    mem_rsp_status,
  input  logic                          mem_rsp_ready,

  // --- Device-attached memory interface (Avalon-MM master) ---
  output logic [PHYS_ADDR_WIDTH-1:0]   ddr_address,
  output logic                          ddr_read,
  output logic                          ddr_write,
  output logic [511:0]                  ddr_writedata,
  output logic [63:0]                   ddr_byteenable,
  input  logic [511:0]                  ddr_readdata,
  input  logic                          ddr_readdatavalid,
  input  logic                          ddr_waitrequest,

  // --- Configuration MMIO (Avalon-MM slave, from CAFU AVMM) ---
  input  logic [15:0]                   cfg_avmm_address,
  input  logic                          cfg_avmm_read,
  input  logic                          cfg_avmm_write,
  input  logic [63:0]                   cfg_avmm_writedata,
  output logic [63:0]                   cfg_avmm_readdata,
  output logic                          cfg_avmm_readdatavalid,
  output logic                          cfg_avmm_waitrequest,

  // --- Interrupt ---
  output logic                          violation_irq,

  // --- Status ---
  output logic                          link_up,
  output cxl_device_type_t              device_type
);

  assign device_type = CXL_TYPE3;

  //--------------------------------------------------------------------------
  // Access Control Module
  //--------------------------------------------------------------------------
  logic                          ac_mem_valid;
  logic [PHYS_ADDR_WIDTH-1:0]   ac_mem_addr;
  logic [2:0]                    ac_mem_type;
  logic [63:0]                   ac_mem_data_narrow;
  logic                          ac_mem_ready;
  logic                          ac_violation;
  logic [15:0]                   ac_violation_host;
  logic [PHYS_ADDR_WIDTH-1:0]   ac_violation_addr;

  capcxl_access_control u_access_ctrl (
    .clk                (clk),
    .rst_n              (rst_n),

    // CXL.mem requests
    .mem_req_valid      (mem_req_valid),
    .mem_req_addr       (mem_req_addr),
    .mem_req_end        ({1'b0, mem_req_addr} + 65'd64),
    .mem_req_host_id    (mem_req_host_id),
    .mem_req_type       (mem_req_type),
    .mem_req_data       (mem_req_data[63:0]),
    .mem_req_ready      (mem_req_ready),

    // Validated output
    .mem_out_valid      (ac_mem_valid),
    .mem_out_addr       (ac_mem_addr),
    .mem_out_type       (ac_mem_type),
    .mem_out_data       (ac_mem_data_narrow),
    .mem_out_ready      (ac_mem_ready),

    // Violations
    .access_violation   (ac_violation),
    .violation_host_id  (ac_violation_host),
    .violation_addr     (ac_violation_addr),

    // SAT table configuration
    .cfg_address        (cfg_avmm_address),
    .cfg_read           (cfg_avmm_read),
    .cfg_write          (cfg_avmm_write),
    .cfg_writedata      (cfg_avmm_writedata),
    .cfg_readdata       (cfg_avmm_readdata),
    .cfg_readdatavalid  (cfg_avmm_readdatavalid),
    .cfg_waitrequest    (cfg_avmm_waitrequest),

    .violation_irq      (violation_irq)
  );

  //--------------------------------------------------------------------------
  // Memory access state machine
  //--------------------------------------------------------------------------
  // Routes validated requests to device-attached DDR
  //--------------------------------------------------------------------------
  typedef enum logic [1:0] {
    DDR_IDLE,
    DDR_ACCESS,
    DDR_WAIT_RSP,
    DDR_VIOLATION
  } ddr_state_t;

  ddr_state_t ddr_state;

  // Data pipeline (full 512-bit CXL flit)
  logic [511:0] req_data_pipe;
  logic [2:0]   req_type_pipe;

  assign ac_mem_ready = (ddr_state == DDR_IDLE);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ddr_state       <= DDR_IDLE;
      ddr_address     <= '0;
      ddr_read        <= 1'b0;
      ddr_write       <= 1'b0;
      ddr_writedata   <= '0;
      ddr_byteenable  <= '0;
      mem_rsp_valid   <= 1'b0;
      mem_rsp_data    <= '0;
      mem_rsp_status  <= '0;
      req_data_pipe   <= '0;
      req_type_pipe   <= '0;
    end else begin
      case (ddr_state)
        DDR_IDLE: begin
          mem_rsp_valid <= 1'b0;
          if (ac_violation) begin
            // Access denied - return error to host
            mem_rsp_valid  <= 1'b1;
            mem_rsp_data   <= '0;
            mem_rsp_status <= 2'b10; // Access error
            ddr_state      <= DDR_IDLE;
          end else if (ac_mem_valid) begin
            // Access permitted - route to DDR
            ddr_address    <= ac_mem_addr;
            ddr_read       <= ac_mem_type[0];
            ddr_write      <= ac_mem_type[1];
            ddr_writedata  <= {448'b0, ac_mem_data_narrow}; // Extend
            ddr_byteenable <= {64{1'b1}};
            req_type_pipe  <= ac_mem_type;
            ddr_state      <= DDR_ACCESS;
          end
        end

        DDR_ACCESS: begin
          if (!ddr_waitrequest) begin
            ddr_read  <= 1'b0;
            ddr_write <= 1'b0;
            if (req_type_pipe[0])
              ddr_state <= DDR_WAIT_RSP;
            else begin
              mem_rsp_valid  <= 1'b1;
              mem_rsp_data   <= '0;
              mem_rsp_status <= 2'b00;
              ddr_state      <= DDR_IDLE;
            end
          end
        end

        DDR_WAIT_RSP: begin
          if (ddr_readdatavalid) begin
            mem_rsp_valid  <= 1'b1;
            mem_rsp_data   <= ddr_readdata;
            mem_rsp_status <= 2'b00;
            ddr_state      <= DDR_IDLE;
          end
        end

        default: ddr_state <= DDR_IDLE;
      endcase
    end
  end

  //--------------------------------------------------------------------------
  // Violation logging (ring buffer for forensics)
  //--------------------------------------------------------------------------
  localparam VLOG_DEPTH = 64;
  localparam VLOG_AW    = $clog2(VLOG_DEPTH);

  typedef struct packed {
    logic [15:0]                  host_id;
    logic [PHYS_ADDR_WIDTH-1:0]  addr;
    logic [2:0]                   req_type;
  } violation_log_t;

  violation_log_t vlog [VLOG_DEPTH];
  logic [VLOG_AW-1:0] vlog_wptr;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      vlog_wptr <= '0;
    end else if (ac_violation) begin
      vlog[vlog_wptr].host_id  <= ac_violation_host;
      vlog[vlog_wptr].addr     <= ac_violation_addr;
      vlog[vlog_wptr].req_type <= mem_req_type;
      vlog_wptr <= vlog_wptr + 1'b1;
    end
  end

  assign link_up = rst_n;

endmodule
