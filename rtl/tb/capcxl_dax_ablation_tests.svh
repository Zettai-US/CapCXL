// Deliberate policy bypass exists ONLY in an explicitly compiled lab image.
// These are RTL tests, not permission-denial traffic to a physical CPU.
task automatic dax_program(input logic [255:0] cap);
  pause_memory();
  for(int w=0;w<4;w++) configure_memory(22'h1c3020+22'(8*w),cap[64*w+:64]);
endtask

task automatic run_dax_production_lock(input logic [255:0] original);
  logic [255:0] cap=original;
  cap[199]=1;
  dax_program(cap); configure_memory(22'h1c3000,0);
  // No windows have been minted. A reserved bit must never grant access.
  for(int c=0;c<2;c++) begin denied_line(0,c,0); denied_line(1,c,0); end
  assert(!sat0.dax_bypass && !sat1.dax_bypass && !objects.dax_bypass)
    else $fatal(1,"DAX_PRODUCTION_BYPASS: laboratory bit active in production");
  dax_program(original);
  $display("DAX_PRODUCTION_LOCK_PASS reserved_bit_199_ignored stripes=2");
endtask

`ifdef CAPCXL_DAX_ABLATION
// A full raw-DAX request must not enter any authorization engine. Even a
// parallel unused lookup would contaminate the requested protection-off arm.
always @(posedge ipclk) if(ipresetn && memory_cap[199] && !memory_pause) begin
  assert(!sat0.u_sat.mem_req_valid && !sat1.u_sat.mem_req_valid &&
         !sat0.g_memory_ceu.u_ceu.req_valid && !sat1.g_memory_ceu.u_ceu.req_valid &&
         objects.window_valid==0 &&
         !objects.g_stripe[0].u_filter.check_valid && !objects.g_stripe[1].u_filter.check_valid)
    else $fatal(1,"DAX_LOOKUP_NOT_BYPASSED");
end

task automatic run_dax_ablation(input logic [255:0] original);
  logic [255:0] cap='0;
  logic [511:0] data;
  int before_reads, before_writes;
  cap[199]=1;
  pause_memory(); configure_sat(SAT_TEST_ENTRY,0);
  dax_program(cap); configure_memory(22'h1c3000,0);
  // Context invalid, SAT empty, no windows, directory not initialized.
  // Both raw stripes nevertheless transfer actual bytes, including sublines.
  assert(!object_hold && objects.armed==0) else $fatal(1,"DAX_INITIAL_HOLD");
  for(int c=0;c<2;c++) for(int k=0;k<32;k++) begin
    data={16{32'hdabe3100^32'(c*256+k)}};
    write_line(c,k,data,'1,8'h31);
    write_line(c,k,~data,64'h8001001080010010,8'h32);
    read_line(c,k,8'h33);
    assert(memory[c][k]===expected[c][k]) else $fatal(1,"DAX_RAW_DATA_ORACLE");
  end
  // Same quarantine as the protected path, not a different physical location.
  for(int c=0;c<2;c++) begin
    data={16{32'h35c119a2^32'(c)}};
    write_line(c,1024,data,'1,8'h34); read_line(c,1024,8'h35);
    assert(memory[c][1024]==0 && memory[c][int'(OBJECT_SPARE_PAGE>>7)]===data)
      else $fatal(1,"DAX_RETIRED_PAGE_ORACLE");
  end
  // Equal advertised payload capacity; neither metadata nor spare is public.
  before_reads=backend_reads; before_writes=backend_writes;
  for(int c=0;c<2;c++) begin
    denied_line(0,c,int'(TEST_PAYLOAD/128));
    denied_line(1,c,int'(TEST_PAYLOAD/128));
    denied_line(0,c,int'(OBJECT_SPARE_PAGE>>7));
    denied_line(1,c,32'h10000000); // outside the 32-GiB HDM aperture
  end
  assert(backend_reads==before_reads && backend_writes==before_writes)
    else $fatal(1,"DAX_RANGE_SIDE_EFFECT");
  pause_memory(); configure_memory(22'h151f20,0); configure_memory(22'h1c3000,0);
  for(int c=0;c<2;c++) begin denied_line(0,c,0); denied_line(1,c,0); end
  pause_memory(); configure_memory(22'h151f20,64'h1200); configure_memory(22'h1c3000,0);
  // A live write cannot switch mode, including while a response is outstanding.
  force_backend_stall[0]=1;
  fork
    write_line(0,0,512'h13971,64'h1,8'h36);
    begin
      wait(!memory_idle[0]);
      configure_memory(22'h1c3038,original[255:192]);
      assert(memory_cap[199]) else $fatal(1,"DAX_UNDRAINED_MODE_CHANGE");
      repeat(12) @(negedge ipclk);
      assert(!memory_idle[0]) else $fatal(1,"DAX_EARLY_RETIRE");
      force_backend_stall[0]=0;
    end
  join
  read_line(0,0,8'h37);
  pause_memory(); configure_memory(22'h1c3000,5); // clear rejected-write diagnostic
  assert(objects.lookups==0 && objects.misses==0 && objects.fills==0)
    else $fatal(1,"DAX_DIRECTORY_TRAFFIC");
  dax_program(original);
  configure_sat(SAT_TEST_ENTRY,(64'd1<<48)|(64'd3<<29)|(64'd1<<28));
  assert(!memory_cap[199] && object_hold) else $fatal(1,"DAX_RESTORE_HOLD");
  // The independent window regression expects pristine payload for its
  // retired-page checks. Test-only RAM reset; no change to authorization state.
  for(int c=0;c<2;c++) for(int k=0;k<int'(TEST_PAYLOAD/128);k++) begin
    memory[c][k]=0; expected[c][k]=0;
  end
  $display("DAX_ABLATION_PASS stripes=2 SAT_context_windows_directory_bypassed HDM_payload_bounds_quarantine_retained partial_writes live_mode_rejected restored_protection");
endtask
`endif
