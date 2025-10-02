`timescale 1ps/1ps

// ref:
//  testsuite/dut/apcit_mem_region.sv
//
module mem2nvme_test;

import avery_pkg::*;
import apci_pkg::*;
import apci_pkg_test::*;
`include "apci_defines.svh"

class mem_callbacks extends apci_callbacks;
  apci_device bfm_handle;
  event m_event;

  function new(apci_device bfm_handle);
		this.bfm_handle = bfm_handle;
  endfunction

  virtual function void read_mem_cb(
    input bit             is_host_mem,
    input bit[63:0]       addr       ,
    input bit[31:0]       ndw        ,
    input bit[3:0]        first_be   ,
    input bit[3:0]        last_be    ,
    ref   bit[31:0]       va[]       ,
    input avery_data_base src         );
		test_log.info($psprintf("read me cb: ADDR %0h, NDW %0h, FBE %0h, LBE  %0h,",
	    addr, ndw, first_be, last_be));
	  -> m_event;
  endfunction

  virtual function void write_mem_cb(
    input bit             is_host_mem,
    input bit[63:0]       addr       ,
    input bit[3:0]        first_be   ,
    input bit[3:0]        last_be    ,
    ref   bit[31:0]       va[]       ,
    input avery_data_base src
		);
		test_log.info($psprintf("write mem cb: ADDR %0h, FBE %0h, LBE  %0h,",
	    addr, first_be, last_be));
	  -> m_event;
  endfunction
endclass

class mytest extends apci_testcase_base;
  function new();
		super.new("mem2nvme_test");
  endfunction

  virtual task test_body();
		apci_device_mgr  mgrs[$];
		apci_seq_util    seq0 = new(bfm, rc_app_bfm);
		apci_addr_range_t ranges[$];
		bit [63:0] sq_base;
		bit [63:0] cq_base;
		bit [63:0] hmem;
		mem_callbacks cb;

		// wait for bus enumeration finish
		rc_app_bfm.collect_devices(-1, mgrs);
		// and wait for enumeration done
		foreach(mgrs[i]) begin
	    mgrs[i].wait_configured(1e9);
		end

		cb = new(rc);
		rc.append_callback(cb);

		rc.get_host_mem_ranges(ranges);
		foreach (ranges[i]) begin
	    test_log.info($psprintf("mem2nvme: Host mem range[%0d]: %s", i, apci_sprint_addr_range(ranges[i])));
		end
		hmem    = ranges[0].base + ranges[0].len;
		sq_base = hmem + 32'h1_0000;
		cq_base = hmem + 32'h2_0000;
	  test_log.info($psprintf("mem2nvme: hmem=%h, sq=%h, cq=%h", hmem, sq_base, cq_base));

		// find a memory BAR in the endpoints
		foreach (mgrs[i])  begin
	    if (mgrs[i].dev_type inside {APCI_DEVICE_ep, APCI_DEVICE_legacy_ep}) begin
				foreach (mgrs[i].finfs[j]) begin
		    	apci_func_info func = mgrs[i].finfs[j];
		    	if (func.mem_ranges.size > 0) begin
						apci_transaction tr;
						apci_bar_t vbar = func.mem_ranges[0];
						apci_bar_t mbar = func.mem_ranges[1];
						test_log.info($psprintf("mem2nvme: vbar %h", vbar.base));
						test_log.info($psprintf("mem2nvme: mbar %h", mbar.base));

						test_log.info($psprintf("mem2nvme: read reg"));
		    		tr = seq0.create_tr(func, 0/*read*/, APCI_TRANS_mem);
		    		tr.tc = 0;
		    		tr.addr = mbar.base;
		    		tr.length = 1;
						rc_app_bfm.post_transaction(tr);
						tr.wait_done(test_info.wait_tr_done, "wait reg0");

						test_log.info($psprintf("mem2nvme: prep reg"));
		    		tr = seq0.create_tr(func, 1/*write*/, APCI_TRANS_mem);
		    		tr.tc = 0;
		    		tr.addr = mbar.base + 32'h3200;
		    		tr.length = 1;
		    		tr.payload.delete();
		    		tr.payload.push_back(32'h0000_0001);
						rc_app_bfm.post_transaction(tr);

		    		tr = seq0.create_tr(func, 1/*write*/, APCI_TRANS_mem, 2);
		    		tr.tc = 0;
		    		tr.addr = mbar.base + 32'h3300;
		    		tr.length = 2;
		    		tr.payload.delete();
		    		tr.payload.push_back(sq_base[31:0]);  // sq base lo
		    		tr.payload.push_back(sq_base[63:32]); // sq base hi
						rc_app_bfm.post_transaction(tr);

		    		tr = seq0.create_tr(func, 1/*write*/, APCI_TRANS_mem, 2);
		    		tr.tc = 0;
		    		tr.addr = mbar.base + 32'h3400;
		    		tr.length = 2;
		    		tr.payload.delete();
		    		tr.payload.push_back(cq_base[31:0]);  // cq base lo
		    		tr.payload.push_back(cq_base[63:32]); // cq base hi
						rc_app_bfm.post_transaction(tr);

		    		tr = seq0.create_tr(func, 1/*write*/, APCI_TRANS_mem);
		    		tr.tc = 0;
		    		tr.addr = mbar.base + 32'h0010;
		    		tr.length = 1;
		    		tr.payload.delete();
		    		tr.payload.push_back(32'h0000_0001); // nvme ready #, select axi bus
						rc_app_bfm.post_transaction(tr);

		    		tr = seq0.create_tr(func, 0/*read*/, APCI_TRANS_mem);
		    		tr.tc = 0;
		    		tr.addr = vbar.base;
		    		tr.length = 1;
						rc_app_bfm.post_transaction(tr);

						test_log.info($psprintf("mem2nvme: waiting for db"));
						// wait for sq db
						@cb.m_event;

						begin 
							apci_transaction tr0;

		    			tr0 = seq0.create_tr(func, 0/*read*/, APCI_TRANS_mem, 16);
		    			tr0.tc = 0;
		    			tr0.addr = mbar.base + 64'h1_8000_0000; // sq
							rc_app_bfm.post_transaction(tr0);
							test_log.info($psprintf("mem2nvme: waiting for sq entry read back"));
							tr0.wait_done(test_info.wait_tr_done, "wait sq entry");
						end

						// 4096 byte data xfer, 8x512
						repeat(8) begin
							apci_transaction tr0;
		    			int k = $urandom;

		    			tr0 = seq0.create_tr(func, 1/*read*/, APCI_TRANS_mem, 512/4);
		    			tr0.tc = 0;
		    			tr0.addr = mbar.base + 64'h1_1000_0000; // dat
							rc_app_bfm.post_transaction(tr0);
						end

						// cq entry
						begin
							apci_transaction tr0;
							bit [127:0] cqe_data;

							cqe_data[63:0]   = 64'h0;       // dw1,dw0
  						cqe_data[79:64]  = 1;           // sq_hdr_ptr;
  						cqe_data[95:80]  = 16'h0;
  						cqe_data[111:96] = 0;           // cid;
  						cqe_data[112]    = 1;           // phase;
  						cqe_data[127:113]= 16'h0;

		    			tr0 = seq0.create_tr(func, 1/*read*/, APCI_TRANS_mem, 4);
		    			tr0.tc = 0;
		    			tr0.addr = mbar.base + 64'h1_9000_0000; // dat
		    			tr0.length = 4;
		    			tr0.payload.delete();
		    			tr0.payload.push_back(cqe_data[3*32 +: 32]);
		    			tr0.payload.push_back(cqe_data[2*32 +: 32]);
		    			tr0.payload.push_back(cqe_data[1*32 +: 32]);
		    			tr0.payload.push_back(cqe_data[0*32 +: 32]);
							rc_app_bfm.post_transaction(tr0);
						end

						tr.wait_done(test_info.wait_tr_done, "wait vbar");
					end
				end
	    end
		end

    endtask
	endclass


	`APCI_START_TEST
	endmodule
