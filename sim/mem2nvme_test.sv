`timescale 1ps/1ps

// ref:
//  testsuite/dut/apcit_mem_region.sv
//
module mem2nvme_test;

import avery_pkg::*;
import apci_pkg::*;
import apci_pkg_test::*;
`include "apci_defines.svh"

// Captures memory accesses and raises an event once a queue doorbell fires.
class mem_callbacks extends apci_callbacks;
  apci_device bfm_handle;
  event m_event;

  function new(apci_device bfm_handle);
    this.bfm_handle = bfm_handle;
  endfunction

  virtual function void read_mem_cb(
    input bit             is_host_mem,
    input bit[63:0]       addr,
    input bit[31:0]       ndw,
    input bit[3:0]        first_be,
    input bit[3:0]        last_be,
    ref   bit[31:0]       va[],
    input avery_data_base src
  );
    test_log.info($psprintf("mem2nvme: read_cb addr=%0h ndw=%0h fbe=%0h lbe=%0h",
                            addr, ndw, first_be, last_be));
    -> m_event;
  endfunction

  virtual function void write_mem_cb(
    input bit             is_host_mem,
    input bit[63:0]       addr,
    input bit[3:0]        first_be,
    input bit[3:0]        last_be,
    ref   bit[31:0]       va[],
    input avery_data_base src
  );
    test_log.info($psprintf("mem2nvme: write_cb addr=%0h fbe=%0h lbe=%0h",
                            addr, first_be, last_be));
    -> m_event;
  endfunction
endclass

class mytest extends apci_testcase_base;
  localparam time        ENUM_TIMEOUT_PS         = 1_000_000_000;       // 1 ms @ 1 ps time unit
  localparam bit [15:0]  AVERY_VENDOR_ID         = 16'h1172;
  localparam bit [15:0]  DEVICE_ID_PCIE_VMEM     = 16'h0000;
  localparam bit [15:0]  DEVICE_ID_MEM2NVME      = 16'h0001;
  localparam bit [63:0]  NVME_CTRL_OFFSET        = 64'h0000_0000_0000_3200;
  localparam bit [63:0]  NVME_SQ_BASE_OFFSET     = 64'h0000_0000_0000_3300;
  localparam bit [63:0]  NVME_CQ_BASE_OFFSET     = 64'h0000_0000_0000_3400;
  localparam bit [63:0]  NVME_READY_OFFSET       = 64'h0000_0000_0000_0010;
  localparam bit [63:0]  NVME_SQ_WINDOW          = 64'h0000_0001_8000_0000;
  localparam bit [63:0]  NVME_DATA_WINDOW        = 64'h0000_0001_1000_0000;
  localparam bit [63:0]  NVME_CQ_WINDOW          = 64'h0000_0001_9000_0000;
  localparam bit [31:0]  NVME_ENABLE_VALUE       = 32'h0000_0001;
  localparam int unsigned DATA_CHUNK_DW          = 512 / 4;
  localparam int unsigned NUM_DATA_CHUNKS        = 8;

  function new();
    super.new("mem2nvme_test");
  endfunction

  virtual task test_body();
    apci_device_mgr   mgrs[$];
    apci_seq_util     seq_util = new(bfm, rc_app_bfm);
    apci_addr_range_t host_mem_ranges[$];
    bit [63:0]        host_mem_top;
    bit [63:0]        sq_base;
    bit [63:0]        cq_base;
    mem_callbacks     cb;
    apci_func_info    mem_funcs[$];
    apci_func_info    ctrl_funcs[$];
    int               mem_ports[$];
    int               ctrl_ports[$];

    enumerate_devices(mgrs);
    cb = register_mem_callback();
    log_device_identity(mgrs);

    rc.get_host_mem_ranges(host_mem_ranges);
    report_host_mem_ranges(host_mem_ranges);

    if (host_mem_ranges.size == 0) begin
      test_log.fatal("mem2nvme: no host memory ranges discovered");
    end

    host_mem_top = host_mem_ranges[2].base + host_mem_ranges[2].len; // for port1
    sq_base      = host_mem_top + 32'h1_0000;
    cq_base      = host_mem_top + 32'h2_0000;

    test_log.info($psprintf("mem2nvme: hmem_top=%h sq_base=%h cq_base=%h",
                            host_mem_top, sq_base, cq_base));

    foreach (mgrs[i]) begin
      if (!(mgrs[i].dev_type inside {APCI_DEVICE_ep, APCI_DEVICE_legacy_ep})) begin
        continue;
      end

      foreach (mgrs[i].finfs[j]) begin
        apci_func_info func = mgrs[i].finfs[j];
        string role = classify_device(func);

        if (role == "mem2nvme") begin
          int port_id = derive_port_id(func);
          if (func.mem_ranges.size == 0) begin
            test_log.warn($psprintf("mem2nvme: device %0s reports no memory BARs",
                                    apci_sprint_bdf(func.bdf)));
          end else begin
            ctrl_funcs.push_back(func);
            ctrl_ports.push_back(port_id);
            test_log.info($psprintf("mem2nvme: queued mem2nvme endpoint %0s port=%0d window_bar=%h ctrl_bar=%h",
                                    apci_sprint_bdf(func.bdf),
                                    port_id,
                                    func.mem_ranges[0].base,
                                    (func.mem_ranges.size > 1) ? func.mem_ranges[1].base : 64'h0));
          end
        end else if (role == "pcie_vmem") begin
          int port_id = derive_port_id(func);
          if (func.mem_ranges.size == 0) begin
            test_log.warn($psprintf("mem2nvme: pcie_vmem %0s reports no memory BARs",
                                    apci_sprint_bdf(func.bdf)));
          end else begin
            mem_funcs.push_back(func);
            mem_ports.push_back(port_id);
            test_log.info($psprintf("mem2nvme: detected pcie_vmem memory window %0s port=%0d bar=%h",
                                    apci_sprint_bdf(func.bdf),
                                    port_id,
                                    func.mem_ranges[0].base));
          end
        end else begin
          // other devices are ignored; identity already logged by log_device_identity()
        end
      end
    end

    if (ctrl_funcs.size == 0) begin
      test_log.fatal("mem2nvme: no mem2nvme endpoint discovered; nothing to exercise");
    end

    if (mem_funcs.size == 0) begin
      test_log.fatal("mem2nvme: no pcie_vmem device discovered; cannot exercise memory translation path");
    end

    begin
      program_nvme_path(seq_util,
                        mem_funcs[0],
                        0, //mem_ports[0],
                        mem_funcs[0].mem_ranges[0],
                        ctrl_funcs[0],
                        1, //ctrl_ports[0],
                        ctrl_funcs[0].mem_ranges[0],
                        sq_base,
                        cq_base,
                        cb);
    end
  endtask

  // Identify which device the function represents so the test can skip helpers.
  function automatic string classify_device(apci_func_info func);
    if (func.vendor_id == AVERY_VENDOR_ID) begin
      case (func.device_id)
        DEVICE_ID_PCIE_VMEM: return "pcie_vmem";
        DEVICE_ID_MEM2NVME : return "mem2nvme";
        default            : return "unknown_avery";
      endcase
    end
    return "non_avery";
  endfunction

  function automatic apci_func_info select_pcie_vmem(
      apci_func_info     mem_func,
      ref apci_func_info window_funcs[$]);
    apci_device_mgr mem_mgr = mem_func.get_device_mgr();

    foreach (window_funcs[idx]) begin
      if (window_funcs[idx].get_device_mgr() == mem_mgr) begin
        return window_funcs[idx];
      end
    end

    if (window_funcs.size() > 0) begin
      return window_funcs[0];
    end

    return null;
  endfunction

  function automatic int derive_port_id(apci_func_info func);
    apci_device_mgr mgr = func.get_device_mgr();
    if (mgr == null) begin
      test_log.warn($psprintf("mem2nvme: unable to determine port for %0s; defaulting to port0",
                              apci_sprint_bdf(func.bdf)));
      return 0;
    end
    return int'(mgr.bus_num.df.dev);
  endfunction

  // Block until the root complex finishes enumerating all devices.
  task automatic enumerate_devices(ref apci_device_mgr mgrs[$]);
    rc_app_bfm.collect_devices(-1, mgrs);
    foreach (mgrs[idx]) begin
      mgrs[idx].wait_configured(ENUM_TIMEOUT_PS);
    end
  endtask

  // Install a callback to detect queue activity.
  function automatic mem_callbacks register_mem_callback();
    mem_callbacks cb = new(rc);
    rc.append_callback(cb);
    return cb;
  endfunction

  // Report enumeration results to the log for traceability.
  task automatic log_device_identity(ref apci_device_mgr mgrs[$]);
    foreach (mgrs[idx]) begin
      foreach (mgrs[idx].finfs[func_idx]) begin
        apci_func_info func = mgrs[idx].finfs[func_idx];
        test_log.info($psprintf("mem2nvme: device %0s vendor=%04h device=%04h",
                                apci_sprint_bdf(func.bdf), func.vendor_id, func.device_id));
      end
    end
  endtask

  // Dump discovered host memory windows so the queue placement is easy to follow.
  task automatic report_host_mem_ranges(ref apci_addr_range_t ranges[$]);
    foreach (ranges[idx]) begin
      test_log.info($psprintf("mem2nvme: Host mem range[%0d]: %s",
                              idx, apci_sprint_addr_range(ranges[idx])));
    end
  endtask

  // Helper that creates a deterministic memory transaction targeting the provided BAR.
  function automatic apci_transaction make_mem_transaction(
      apci_seq_util   seq_util,
      apci_func_info  func,
      bit             is_write,
      bit [63:0]      addr,
      int unsigned    length_dw = 1,
      int             port_id   = -1);
    apci_transaction tr;

    tr      = seq_util.create_tr(func, is_write, APCI_TRANS_mem, length_dw);
    tr.tc   = 0;
    tr.addr = addr;
    tr.port_id = port_id;
    return tr;
  endfunction

  // Program queue locations, wait for traffic, then stage completion data.
  task automatic program_nvme_path(apci_seq_util   seq_util,
                                   apci_func_info  mem_func,
                                   int             mem_port_id,
                                   apci_bar_t      mem_bar,
                                   apci_func_info  ctrl_func,
                                   int             ctrl_port_id,
                                   apci_bar_t      ctrl_bar,
                                   bit [63:0]      sq_base,
                                   bit [63:0]      cq_base,
                                   mem_callbacks   cb);
    apci_transaction ctrl_tr;
    apci_transaction sq_base_tr;
    apci_transaction cq_base_tr;
    apci_transaction ready_tr;
    apci_transaction status_probe_tr;
    apci_transaction doorbell_poll_tr;
    apci_transaction sq_read_tr;
    apci_transaction cq_write_tr;

    bit [127:0]      cqe_data;

    test_log.info($psprintf("mem2nvme: ctrl_bar=%h (mem2nvme %0s) mem_bar=%h (pcie_vmem %0s)",
                            ctrl_bar.base,
                            apci_sprint_bdf(ctrl_func.bdf),
                            mem_bar.base,
                            apci_sprint_bdf(mem_func.bdf)));

    // Prime the BAR by issuing a read.
    status_probe_tr = make_mem_transaction(seq_util, ctrl_func, 0, ctrl_bar.base, 1, ctrl_port_id);
    rc_app_bfm.post_transaction(status_probe_tr);
    status_probe_tr.wait_done(test_info.wait_tr_done, "wait mbar probe");

    // Configure control and queue bases.
    ctrl_tr = make_mem_transaction(seq_util, ctrl_func, 1, ctrl_bar.base + NVME_CTRL_OFFSET, 1, ctrl_port_id);
    ctrl_tr.payload.delete();
    ctrl_tr.payload.push_back(NVME_ENABLE_VALUE);
    rc_app_bfm.post_transaction(ctrl_tr);

    sq_base_tr = make_mem_transaction(seq_util, ctrl_func, 1, ctrl_bar.base + NVME_SQ_BASE_OFFSET, 2, ctrl_port_id);
    sq_base_tr.payload.delete();
    sq_base_tr.payload.push_back(sq_base[31:0]);
    sq_base_tr.payload.push_back(sq_base[63:32]);
    rc_app_bfm.post_transaction(sq_base_tr);

    cq_base_tr = make_mem_transaction(seq_util, ctrl_func, 1, ctrl_bar.base + NVME_CQ_BASE_OFFSET, 2, ctrl_port_id);
    cq_base_tr.payload.delete();
    cq_base_tr.payload.push_back(cq_base[31:0]);
    cq_base_tr.payload.push_back(cq_base[63:32]);
    rc_app_bfm.post_transaction(cq_base_tr);

    ready_tr = make_mem_transaction(seq_util, ctrl_func, 1, ctrl_bar.base + NVME_READY_OFFSET, 1, ctrl_port_id);
    ready_tr.payload.delete();
    ready_tr.payload.push_back(NVME_ENABLE_VALUE);
    rc_app_bfm.post_transaction(ready_tr);

    // access memory region and wait for the nvme sq db req sent.
    doorbell_poll_tr = make_mem_transaction(seq_util, mem_func, 0, mem_bar.base, 1, mem_port_id);
    rc_app_bfm.post_transaction(doorbell_poll_tr);

    test_log.info("mem2nvme: waiting for submission queue doorbell");
    @cb.m_event;

    // Mirror the submission queue entry.
    sq_read_tr = make_mem_transaction(seq_util, ctrl_func, 0, ctrl_bar.base + NVME_SQ_WINDOW, 16, ctrl_port_id);
    rc_app_bfm.post_transaction(sq_read_tr);
    test_log.info("mem2nvme: waiting for submission queue entry readback");
    sq_read_tr.wait_done(test_info.wait_tr_done, "wait sq entry");

    // Issue eight 512-byte payload writes into the data window.
    repeat (NUM_DATA_CHUNKS) begin
      apci_transaction data_tr;
      data_tr = make_mem_transaction(seq_util,
                                     ctrl_func,
                                     1,
                                     ctrl_bar.base + NVME_DATA_WINDOW,
                                     DATA_CHUNK_DW,
                                     ctrl_port_id);
      rc_app_bfm.post_transaction(data_tr);
    end

    // Stage a completion entry inside the CQ window.
    cqe_data[63:0]    = 64'h0;        // dw1/dw0
    cqe_data[79:64]   = 16'h1;        // sq_hdr_ptr
    cqe_data[95:80]   = 16'h0;
    cqe_data[111:96]  = 16'h0;        // cid
    cqe_data[112]     = 1'b1;         // phase
    cqe_data[127:113] = 15'h0;

    cq_write_tr = make_mem_transaction(seq_util,
                                       ctrl_func,
                                       1,
                                       ctrl_bar.base + NVME_CQ_WINDOW,
                                       4,
                                       ctrl_port_id);
    cq_write_tr.payload.delete();
    cq_write_tr.payload.push_back(cqe_data[3*32 +: 32]);
    cq_write_tr.payload.push_back(cqe_data[2*32 +: 32]);
    cq_write_tr.payload.push_back(cqe_data[1*32 +: 32]);
    cq_write_tr.payload.push_back(cqe_data[0*32 +: 32]);
    rc_app_bfm.post_transaction(cq_write_tr);

    doorbell_poll_tr.wait_done(test_info.wait_tr_done, "wait doorbell poll");
  endtask
endclass

`APCI_START_TEST
endmodule
