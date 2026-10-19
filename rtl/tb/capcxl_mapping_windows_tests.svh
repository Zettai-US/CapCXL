// Executed through the actual CSR router, SAT, context CEU, window resolver,
// demand-filled object CEU, mc_top CDC/FIFOs/RMW and a sparse DDR model.
task automatic window_read(input int off, output logic [63:0] v);
  @(negedge ipclk); native_cfg_address=22'h1c0900+22'(off); native_cfg_read=1;
  @(negedge ipclk); native_cfg_read=0;
  for(int n=0;n<30;n++) begin
    if(native_cfg_readdatavalid) begin v=native_cfg_readdata; return; end
    @(negedge ipclk);
  end
  $fatal(1,"WINDOW_INTEGRATED_CSR_TIMEOUT");
endtask
task automatic window_stage(input int slot, input logic [127:0] key,
                            input logic [63:0] base, size, input int rights);
  pause_memory();
  configure_memory(22'h1c0940,4);
  configure_memory(22'h1c0910,64'(slot));
  configure_memory(22'h1c0918,key[63:0]); configure_memory(22'h1c0920,key[127:64]);
  configure_memory(22'h1c0928,base); configure_memory(22'h1c0930,size);
  configure_memory(22'h1c0938,64'(rights));
endtask
task automatic window_command(input int op, input bit good);
  logic [63:0] s, before_seq, after_seq;
  window_read('h48,before_seq); configure_memory(22'h1c0940,64'(op));
  for(int n=0;n<20;n++) begin window_read('h48,after_seq); if(after_seq==before_seq+1) break; end
  window_read('h08,s);
  assert(after_seq==before_seq+1 && s[0]==!good)
    else $fatal(1,"WINDOW_INTEGRATED_COMMAND op=%0d status=%h seq=%0d/%0d",op,s,before_seq,after_seq);
endtask
task automatic stress_window_channel(input int c, input logic [31:0] seed);
  logic [31:0] r=seed;
  logic [511:0] data;
  int slot, off, alias_line, physical_line;
  bit wr;
  for(int k=0;k<2048;k++) begin
    r=r^(r<<13); r=r^(r>>17); r=r^(r<<5);
    slot=int'(r[3:0]); off=int'(r[8:4]); wr=r[9];
    alias_line=(slot<<24)+off; physical_line=(slot%4)*32+off;
    expected[c][alias_line]=expected[c][physical_line];
    data={16{r^32'(k)}};
    if(wr && (slot%2==1)) denied_line(1,c,alias_line);
    else if(wr) begin
      write_line(c,alias_line,data,64'h8102040810204081,k & 255);
      expected[c][physical_line]=expected[c][alias_line];
    end else read_line(c,alias_line,k & 255);
  end
endtask
task automatic run_mapping_windows(input object_record_t full_record);
  logic [127:0] key=128'h719a3cd5da124580019748fa9c02d1fe;
  logic [63:0] status, s0, s1;
  logic [511:0] data;
  object_record_t rec;
  int alias_line, reads_before, writes_before;
  window_read(0,status); assert(status==64'h43415057494e0001) else $fatal(1,"WINDOW_INTEGRATED_MAGIC");
  configure_memory(22'h1c3000,0);
  reads_before=backend_reads; writes_before=backend_writes;
  for(int c=0;c<2;c++) begin denied_line(0,c,0); denied_line(1,c,0); end
  assert(backend_reads==reads_before && backend_writes==writes_before)
    else $fatal(1,"WINDOW_RESET_BYPASS reached DDR before grant");
  // An RW window and a RO alias share backing storage without allocating a
  // duplicate object. Alias 15 exercises native CXL DPA bits 34:31.
  window_stage(0,key,0,TEST_PAYLOAD,3); window_command(1,1);
  window_stage(15,key+1,0,TEST_PAYLOAD,1); window_command(1,1);
  configure_memory(22'h1c3000,0);
  for(int c=0;c<2;c++) for(int k=0;k<64;k++) begin
    data={16{32'hfa719503^32'(k+c*128)}};
    write_line(c,k,data,'1,8'h19);
    write_line(c,k,~data,64'h8102040810204081,8'h1a);
    read_line(c,k,8'h1b);
    alias_line=(15<<24)+k;
    expected[c][alias_line]=expected[c][k];
    read_line(c,alias_line,8'h1c);
    assert(memory[c][k]===expected[c][k]) else $fatal(1,"WINDOW_BACKING_ORACLE");
    denied_line(1,c,alias_line);
  end
  reads_before=backend_reads; writes_before=backend_writes;
  for(int c=0;c<2;c++) begin
    denied_line(0,c,(15<<24)+int'(TEST_PAYLOAD/128));
    denied_line(1,c,1<<24); // never minted slot 1
  end
  assert(backend_reads==reads_before && backend_writes==writes_before)
    else $fatal(1,"WINDOW_RANGE_BYPASS");
  // The dynamic CEU still enforces backing-object policy after translation.
  rec=full_record; rec.valid=0; rec.generation=2;
  command(OBJ_UPDATE,0,rec); configure_memory(22'h1c3000,0);
  for(int c=0;c<2;c++) begin denied_line(0,c,0); denied_line(0,c,15<<24); end
  command(OBJ_UPDATE,0,full_record);
  window_stage(15,key,0,TEST_PAYLOAD,1); window_command(2,0);
  configure_memory(22'h1c3000,0); read_line(1,15<<24,8'h1d);
  window_stage(15,key+1,0,TEST_PAYLOAD,1); window_command(2,1);
  configure_memory(22'h1c3000,0);
  for(int c=0;c<2;c++) begin denied_line(0,c,15<<24); read_line(c,0,8'h1e); end
  // Reuse requires OS mapping invalidation in deployment. Here no source is
  // issuing, both response owners are retired and the board is paused.
  window_stage(15,key+2,4096,4096,3); window_command(1,1);
  window_read('h50,status); assert(status==2) else $fatal(1,"WINDOW_REUSE_GENERATION");
  configure_memory(22'h1c3000,0);
  for(int c=0;c<2;c++) begin
    expected[c][15<<24]=expected[c][32];
    read_line(c,15<<24,8'h1f);
    write_line(c,15<<24,{16{32'h12f47a69}},64'h1,8'h20);
    expected[c][32][7:0]=8'h69; read_line(c,32,8'h21);
    assert(memory[c][32]===expected[c][32]) else $fatal(1,"WINDOW_REUSE_BACKING");
  end
  // Alias translation must still enter the existing bad-page quarantine.
  window_stage(14,key+3,64'h20000,4096,3); window_command(1,1);
  configure_memory(22'h1c3000,0);
  for(int c=0;c<2;c++) for(int k=0;k<32;k++) begin
    data={16{32'h93715ace^32'(k+c*32)}};
    write_line(c,(14<<24)+k,data,'1,8'h22); read_line(c,(14<<24)+k,8'h23);
    assert(memory[c][1024+k]==0 && memory[c][int'(OBJECT_SPARE_PAGE>>7)+k]===data)
      else $fatal(1,"WINDOW_RETIRED_PAGE_BYPASS");
  end
  window_stage(0,key,0,TEST_PAYLOAD,3); window_command(2,1);
  window_stage(15,key+2,4096,4096,3); window_command(2,1);
  window_stage(14,key+3,64'h20000,4096,3); window_command(2,1);
  // All 16 windows concurrently address four shared pages. Independent
  // per-stripe PRNG streams make the operation mix reproducible in VCS and
  // both simulators despite different scheduling. Writes wrap all 8-bit IDs.
  for(int s=0;s<16;s++) begin
    window_stage(s,key+128'(256+s),64'(s%4)*4096,4096,(s%2==0)?3:1);
    window_command(1,1);
  end
  configure_memory(22'h1c3000,0);
  fork
    stress_window_channel(0,32'h73195ace);
    stress_window_channel(1,32'h8c012f37);
  join
  for(int c=0;c<2;c++) for(int p=0;p<4;p++) for(int k=0;k<32;k++) begin
    expected[c][(p<<24)+k]=expected[c][p*32+k];
    read_line(c,(p<<24)+k,8'h24);
    assert(memory[c][p*32+k]===expected[c][p*32+k]) else $fatal(1,"WINDOW_STRESS_FINAL_ORACLE");
  end
  pause_memory(); window_read('h48,s0);
  $display("MAPPING_WINDOWS_STRESS_PASS operations=4096 concurrent_stripes=2 windows=16 shared_pages=4 final_lines=256 retired_lines=64 seeds=73195ace,8c012f37");
  $display("MAPPING_WINDOWS_BACKEND_PASS transactions=%0d denied=%0d stripes=2 high_alias_slot=15 partial=%0d command_sequence=%0d",
           transactions,denied_transactions,partial_writes,s0);
endtask
