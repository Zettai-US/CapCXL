// Both R-tile CSR ingress paths reach the same CEU, SAT and HDM state.
module capcxl_csr_fabric #(
  parameter bit NATIVE_MEMORY = 1'b0,
  parameter bit OBJECT_DIRECTORY = 1'b0,
  parameter bit MAPPING_WINDOWS = 1'b0,
  parameter logic [63:0] MEMORY_BYTES = 64'h1_0000_0000,
  parameter int TARGET_TIMEOUT_CYCLES = 1024,
  parameter int CAFU_TIMEOUT_CYCLES = 1024
)(
  input logic clk, rst_n,
  input logic memory_ready, memory_idle,
  input logic [9:0] memory_status,
  output logic memory_pause, memory_hdm_enable,
  output logic [63:0] memory_base, memory_size,
  output logic [255:0] memory_cap,
  input logic [21:0] pio_address,
  input logic pio_read, pio_write,
  input logic [63:0] pio_writedata,
  input logic [7:0] pio_byteenable,
  output logic pio_waitrequest, pio_readdatavalid,
  output logic [63:0] pio_readdata,
  input logic cafu_clk, cafu_rst_n,
  input logic [21:0] cafu_address,
  input logic cafu_read, cafu_write,
  input logic [63:0] cafu_writedata,
  input logic [7:0] cafu_byteenable,
  output logic cafu_waitrequest, cafu_readdatavalid,
  output logic [63:0] cafu_readdata,
  output logic [95:0] cafu2ip_csr0_cfg_if,
  output logic csr_fault, cafu_fault,
  output logic [15:0] ceu_address,
  output logic ceu_read, ceu_write,
  output logic [63:0] ceu_writedata,
  output logic [7:0] ceu_byteenable,
  input logic [63:0] ceu_readdata,
  input logic ceu_readdatavalid, ceu_waitrequest,
  output logic [15:0] sat_address,
  output logic sat_read, sat_write,
  output logic [63:0] sat_writedata,
  input logic [63:0] sat_readdata,
  input logic sat_readdatavalid, sat_waitrequest
);
  logic [1:0][21:0] client_address;
  logic [1:0] client_read, client_write, client_waitrequest, client_readdatavalid;
  logic [1:0] client_writeresponsevalid;
  logic [1:0][63:0] client_writedata, client_readdata;
  logic [1:0][7:0] client_byteenable;
  logic [21:0] cafu_local_address, router_address;
  logic router_read, router_write, router_waitrequest, router_readdatavalid;
  logic [63:0] router_writedata, router_readdata;
  logic [7:0] router_byteenable;
  logic [21:0] fabric_address;
  logic fabric_read, fabric_write, fabric_waitrequest, fabric_readdatavalid;
  logic [63:0] fabric_writedata, fabric_readdata;
  logic [7:0] fabric_byteenable;
  logic [95:0] csr_cfg;
  logic [63:0] cafu_trace;
  logic [1:0][15:0] target_address;
  logic [1:0] target_read, target_write, target_waitrequest, target_readdatavalid;
  logic [1:0][63:0] target_writedata, target_readdata;
  logic [7:0] target_ceu_byteenable;
  logic guarded_read, guarded_write, mailbox_waitrequest, mailbox_readdatavalid, mailbox_fault;
  logic [63:0] mailbox_readdata;
  wire cfg_run_n;
  // Fault is sticky until rst_n is asserted. Cancel unaccepted target strobes
  // immediately on quarantine; release still follows the normal reset leaf.
  // Otherwise a timed-out write could execute when a stalled target recovers.
  wire target_run_n = rst_n && !csr_fault;
  (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS; -name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  logic [2:0] hdm_enable_sync_q;
  (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS; -name PRESERVE_REGISTER ON; -name DONT_MERGE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  logic [2:0] hdm_enable_return_q;
  // A native-memory enable is usable only after the management clock domain
  // has observed it. The round-trip is a functional readiness interlock, not
  // an acknowledgement from the encrypted vendor IP. Disabling remains
  // immediate in the core router even while the return synchronizer drains.
  wire managed_memory_ready = memory_ready &&
    (!NATIVE_MEMORY || !csr_cfg[2] || hdm_enable_return_q[2]);

  assign client_address[0] = pio_address;
  assign client_read[0] = pio_read;
  assign client_write[0] = pio_write;
  assign client_writedata[0] = pio_writedata;
  assign client_byteenable[0] = pio_byteenable;
  assign pio_waitrequest = client_waitrequest[0];
  assign pio_readdata = client_readdata[0];
  assign pio_readdatavalid = client_readdatavalid[0];

  capcxl_csr_guard #(.TIMEOUT_CYCLES(CAFU_TIMEOUT_CYCLES)) u_cafu_guard (
    .clk(cafu_clk), .rst_n(cafu_rst_n), .s_read(cafu_read), .s_write(cafu_write),
    .s_waitrequest(cafu_waitrequest), .s_readdatavalid(cafu_readdatavalid),
    .s_readdata(cafu_readdata), .fault(cafu_fault),
    .m_read(guarded_read), .m_write(guarded_write), .m_waitrequest(mailbox_waitrequest),
    .m_readdatavalid(mailbox_readdatavalid), .m_readdata(mailbox_readdata), .m_fault(mailbox_fault)
  );
  capcxl_csr_cdc #(.TIMEOUT_CYCLES(CAFU_TIMEOUT_CYCLES)) u_cafu_cdc (
    .src_clk(cafu_clk), .src_reset_n(cafu_rst_n),
    .s_address(cafu_address), .s_read(guarded_read), .s_write(guarded_write),
    .s_writedata(cafu_writedata), .s_byteenable(cafu_byteenable),
    .s_waitrequest(mailbox_waitrequest), .s_readdatavalid(mailbox_readdatavalid),
    .s_readdata(mailbox_readdata), .fault(mailbox_fault),
    .dst_clk(clk), .dst_reset_n(rst_n),
    .m_address(cafu_local_address), .m_read(client_read[1]), .m_write(client_write[1]),
    .m_writedata(client_writedata[1]), .m_byteenable(client_byteenable[1]),
    .m_waitrequest(client_waitrequest[1]), .m_readdatavalid(client_readdatavalid[1]),
    .m_writeresponsevalid(client_writeresponsevalid[1]),
    .m_readdata(client_readdata[1])
  );

  // CAFU sees translated, local HDM addresses, NOT the host component-array
  // offsets. Intel cafu_csr0_cfg_pkg uses 0x181000 for HDM_DEC_CAP_CR_ADDR.
  // Keep the observed live 0x151000 alias and the reference 0x181000 alias.
  // Only CAFU is translated; direct PIO retains its host BAR offset map.
  always_comb begin
    client_address[1] = cafu_local_address;
    // The vendor ccv_afu_csr_avmm_slave uses address[21] as the CFG opcode
    // bit, and strips it from the byte address. Normalize only the native
    // Device DVSEC page; tagged BAR addresses must not alias CEU/SAT.
    if (NATIVE_MEMORY && cafu_local_address[21:6] == 16'h803c)
      client_address[1] = {1'b0, cafu_local_address[20:0]};
    else if (cafu_local_address[21:6] == 16'h5440 ||
        cafu_local_address[21:6] == 16'h6040)
      client_address[1] = {cafu_local_address[21:12], 6'h3c, cafu_local_address[5:0]};
  end

  // Capture only accepted mailbox requests, in the existing destination
  // clock domain. PIO diagnostics can inspect the last real CAFU address.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) cafu_trace <= 0;
    else if ((client_read[1] || client_write[1]) && !client_waitrequest[1])
      cafu_trace <= {cafu_trace[63:32] + 32'd1, 8'b0,
                     client_write[1], client_read[1], cafu_local_address};
  end

  capcxl_csr_arbiter #(.TIMEOUT_CYCLES(TARGET_TIMEOUT_CYCLES)) u_arbiter (
    .clk, .rst_n, .s_address(client_address), .s_read(client_read), .s_write(client_write),
    .s_writedata(client_writedata), .s_byteenable(client_byteenable),
    .s_waitrequest(client_waitrequest), .s_readdatavalid(client_readdatavalid),
    .s_writeresponsevalid(client_writeresponsevalid),
    .s_readdata(client_readdata), .m_address(fabric_address), .m_read(fabric_read),
    .m_write(fabric_write), .m_writedata(fabric_writedata), .m_byteenable(fabric_byteenable),
    .m_waitrequest(fabric_waitrequest), .m_readdatavalid(fabric_readdatavalid),
    .m_readdata(fabric_readdata), .fault(csr_fault)
  );
  // Register router completion before ingress arbitration. In particular,
  // live SAT/backend drain state must not feed the arbiter's timeout/fault
  // state through the router's waitrequest decode in one 450 MHz cycle.
  capcxl_csr_target_pipeline #(.ADDRESS_WIDTH(22)) u_router_target (
    .clk, .rst_n(target_run_n), .s_address(fabric_address), .s_read(fabric_read),
    .s_write(fabric_write), .s_writedata(fabric_writedata),
    .s_byteenable(fabric_byteenable), .s_waitrequest(fabric_waitrequest),
    .s_readdata(fabric_readdata), .s_readdatavalid(fabric_readdatavalid),
    .m_address(router_address), .m_read(router_read), .m_write(router_write),
    .m_writedata(router_writedata), .m_byteenable(router_byteenable),
    .m_waitrequest(router_waitrequest), .m_readdata(router_readdata),
    .m_readdatavalid(router_readdatavalid)
  );
  capcxl_cafu_avmm_router #(.NATIVE_MEMORY(NATIVE_MEMORY), .OBJECT_DIRECTORY(OBJECT_DIRECTORY),
    .MAPPING_WINDOWS(MAPPING_WINDOWS), .MEMORY_BYTES(MEMORY_BYTES)) u_router (
    .memory_status, .cafu_trace,
    .memory_ready(managed_memory_ready), .memory_idle, .memory_pause, .memory_hdm_enable,
    .memory_base, .memory_size, .memory_cap,
    .clk, .rst_n, .cafu2ip_csr0_cfg_if(csr_cfg), .ip2cafu_csr0_cfg_if(7'b0),
    .ip_address(router_address), .ip_read(router_read), .ip_write(router_write),
    .ip_writedata(router_writedata), .ip_byteenable(router_byteenable),
    .ip_waitrequest(router_waitrequest), .ip_readdata(router_readdata),
    .ip_readdatavalid(router_readdatavalid),
    .ceu_address(target_address[0]), .ceu_read(target_read[0]),
    .ceu_write(target_write[0]), .ceu_writedata(target_writedata[0]),
    .ceu_byteenable(target_ceu_byteenable), .ceu_readdata(target_readdata[0]),
    .ceu_readdatavalid(target_readdatavalid[0]), .ceu_waitrequest(target_waitrequest[0]),
    .sat_address(target_address[1]), .sat_read(target_read[1]),
    .sat_write(target_write[1]), .sat_writedata(target_writedata[1]),
    .sat_readdata(target_readdata[1]), .sat_readdatavalid(target_readdatavalid[1]),
    .sat_waitrequest(target_waitrequest[1])
  );
  capcxl_csr_target_pipeline u_ceu_target (
    .clk, .rst_n(target_run_n), .s_address(target_address[0]), .s_read(target_read[0]),
    .s_write(target_write[0]), .s_writedata(target_writedata[0]),
    .s_byteenable(target_ceu_byteenable), .s_waitrequest(target_waitrequest[0]),
    .s_readdata(target_readdata[0]), .s_readdatavalid(target_readdatavalid[0]),
    .m_address(ceu_address), .m_read(ceu_read), .m_write(ceu_write),
    .m_writedata(ceu_writedata), .m_byteenable(ceu_byteenable),
    .m_waitrequest(ceu_waitrequest), .m_readdata(ceu_readdata),
    .m_readdatavalid(ceu_readdatavalid)
  );
  capcxl_csr_target_pipeline u_sat_target (
    .clk, .rst_n(target_run_n), .s_address(target_address[1]), .s_read(target_read[1]),
    .s_write(target_write[1]), .s_writedata(target_writedata[1]),
    .s_byteenable(8'hff), .s_waitrequest(target_waitrequest[1]),
    .s_readdata(target_readdata[1]), .s_readdatavalid(target_readdatavalid[1]),
    .m_address(sat_address), .m_read(sat_read), .m_write(sat_write),
    .m_writedata(sat_writedata), .m_byteenable(),
    .m_waitrequest(sat_waitrequest), .m_readdata(sat_readdata),
    .m_readdatavalid(sat_readdatavalid)
  );
  // All other sideband bits are constants. Only HDM enable crosses domains.
  capcxl_reset_sync u_cfg_reset_sync (
    .clk(cafu_clk), .async_reset_n(rst_n && cafu_rst_n), .reset_n(cfg_run_n)
  );
  always_ff @(posedge cafu_clk or negedge cfg_run_n) begin
    if (!cfg_run_n) hdm_enable_sync_q <= 0;
    else hdm_enable_sync_q <= {hdm_enable_sync_q[1:0], csr_cfg[2]};
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) hdm_enable_return_q <= 0;
    else hdm_enable_return_q <= {hdm_enable_return_q[1:0], hdm_enable_sync_q[2]};
  end
  assign cafu2ip_csr0_cfg_if = {csr_cfg[95:3], hdm_enable_sync_q[2], csr_cfg[1:0]};
endmodule

// Register the target address independently of ingress arbitration and router
// decode. A write is acknowledged only after the target's pipelined commit;
// the upstream arbiter cannot issue a following read or resume ahead of it.
module capcxl_csr_target_pipeline #(
  parameter int ADDRESS_WIDTH = 16
)(
  input logic clk, rst_n,
  input logic [ADDRESS_WIDTH-1:0] s_address,
  input logic s_read, s_write,
  input logic [63:0] s_writedata,
  input logic [7:0] s_byteenable,
  output logic s_waitrequest, s_readdatavalid,
  output logic [63:0] s_readdata,
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  output logic [ADDRESS_WIDTH-1:0] m_address,
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name MAX_FANOUT 32" *)
  output logic m_read, m_write,
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  output logic [63:0] m_writedata,
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON; -name ADV_NETLIST_OPT_ALLOWED NEVER_ALLOW" *)
  output logic [7:0] m_byteenable,
  input logic m_waitrequest, m_readdatavalid,
  input logic [63:0] m_readdata
);
  typedef enum logic [2:0] {IDLE, ISSUE, WAIT_READ, WRITE_COMMIT0,
                            WRITE_COMMIT1, WRITE_ACK} state_t;
  state_t state;
  logic read_q;
  wire issue_done = state == ISSUE && !m_waitrequest;
  wire read_done = read_q && m_readdatavalid &&
                   (issue_done || state == WAIT_READ);
  assign s_waitrequest = !rst_n || (s_write ? state != WRITE_ACK : state != IDLE);
  // Preserve the payload boundary instead of retiming IDLE into every SAT
  // readback bank. Register target strobes too: their asynchronous clear is
  // sufficient; global reset must not gate the wide target write-data enable.
  always_ff @(posedge clk) begin
    if (state == IDLE) begin
      m_address <= s_address;
      m_writedata <= s_writedata;
      m_byteenable <= s_byteenable;
    end
    if (read_done) s_readdata <= m_readdata;
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= IDLE;
      read_q <= 0;
      s_readdatavalid <= 0;
      m_read <= 0;
      m_write <= 0;
    end else begin
      s_readdatavalid <= 0;
      case (state)
        IDLE: if (s_read || s_write) begin
          read_q <= s_read;
          m_read <= s_read;
          m_write <= !s_read;
          state <= ISSUE;
        end
        ISSUE: if (issue_done) begin
          m_read <= 0;
          m_write <= 0;
          if (!read_q) state <= WRITE_COMMIT0;
          else if (read_done) begin
            s_readdatavalid <= 1;
            state <= IDLE;
          end else state <= WAIT_READ;
        end
        WAIT_READ: if (read_done) begin
          s_readdatavalid <= 1;
          state <= IDLE;
        end
        WRITE_COMMIT0: state <= WRITE_COMMIT1;
        WRITE_COMMIT1: state <= WRITE_ACK;
        WRITE_ACK: state <= IDLE;
        default: state <= IDLE;
      endcase
    end
  end
endmodule
