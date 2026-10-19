// Testbench-only Intel LAM_U57 + affine page mapping model, followed by the
// real native SAT/context CEU/mc_top RTL. This is NOT a CPU/MMU/cache model,
// an implemented key sideband, or evidence of bearer enforcement.
logic lam_model_active = 0;
logic [5:0] lam_model_tag = 0;
localparam logic [63:0] LAM_MODEL_VA = 64'h0000_1234_0000_0000;
localparam logic [63:0] LAM_MODEL_MASK = 64'h7e00_0000_0000_0000;

function automatic logic [51:0] lam_model_hpa(input int channel, line_index);
  logic [63:0] offset_bytes, pointer_bits, untagged_va, translated_pa;
  offset_bytes = (64'(line_index) << MCTOP_CXLIP_CHAN_ADDR_LSB) | (64'(channel) << 6);
  pointer_bits = (LAM_MODEL_VA + offset_bytes) | (64'(lam_model_tag) << 57);
  untagged_va = pointer_bits & ~LAM_MODEL_MASK;
  // Ordinary translation consumes the masked address. No key is reattached.
  translated_pa = 64'(TEST_HPA) + (untagged_va - LAM_MODEL_VA);
`ifdef CAPCXL_LAM_BAD_REATTACH
  // Negative control: invent a physical key channel absent from stock LAM.
  translated_pa = translated_pa | (64'(lam_model_tag) << 46);
`endif
  assert (untagged_va == LAM_MODEL_VA + offset_bytes &&
          translated_pa == 64'(TEST_HPA) + offset_bytes && translated_pa[63:52] == 0)
    else $fatal(1,"LAM_BOUNDARY_WRONG_PA: tag=%0d pa=%h",lam_model_tag,translated_pa);
  return translated_pa[51:0];
endfunction

function automatic logic [51:0] backend_request_hpa(input int channel, line_index);
  if (lam_model_active) return lam_model_hpa(channel,line_index);
  return TEST_HPA + (52'(line_index) << MCTOP_CXLIP_CHAN_ADDR_LSB) + (52'(channel) << 6);
endfunction

task automatic lam_boundary_matrix;
  logic [255:0] saved_cap, changed_cap;
  logic [511:0] line_data;
  int aliases, denied_before, writes_before;
  aliases=0; saved_cap=memory_cap; denied_before=denied_transactions;
  writes_before=backend_writes;
  lam_model_active=1;
  // Every writer tag aliases every reader tag on each real memory stripe.
  // The real checker sees the same trusted context throughout this sweep.
  for(int channel=0;channel<2;channel++) begin
    for(int writer=0;writer<64;writer++) begin
      lam_model_tag=6'(writer);
      for(int word_index=0;word_index<16;word_index++)
        line_data[word_index*32+:32]=32'hb6120000 ^ (32'(channel)<<20) ^
                                     (32'(writer)<<8) ^ 32'(word_index);
      write_line(channel,1,line_data,'1,8'h61);
      for(int reader=0;reader<64;reader++) begin
        lam_model_tag=6'(reader);
        read_line(channel,1,8'h62);
        aliases++;
        assert(memory_cap===saved_cap) else $fatal(1,"LAM_BOUNDARY_CONTEXT_CHANGED");
      end
    end
  end
  assert(backend_writes-writes_before==128) else $fatal(1,"LAM_BOUNDARY_WRITE_COUNT");
  // Invalid context tag, revoked epoch, and an invalid SAT entry each deny
  // reads and writes for ALL pointer tags. denied_line also checks no DDR
  // traffic, zero read data, and the original response ID under backpressure.
  for(int reason=0;reason<3;reason++) begin
    changed_cap=saved_cap;
    if(reason==0) begin changed_cap[196]=0; program_cap(changed_cap); end
    if(reason==1) begin changed_cap[192:161]=2; program_cap(changed_cap); end
    if(reason==2) configure_sat(SAT_TEST_ENTRY,0);
    for(int channel=0;channel<2;channel++) for(int tag=0;tag<64;tag++) begin
      lam_model_tag=6'(tag);
      denied_line(0,channel); denied_line(1,channel);
    end
    if(reason==2)
      configure_sat(SAT_TEST_ENTRY,(64'd1<<48)|(64'd3<<29)|(64'd1<<28));
    else program_cap(saved_cap);
    read_line(0,1,8'h63); read_line(1,1,8'h64);
  end
  // Read-only is not an all-deny false positive: every tag still reads the
  // existing data, while every tagged write is rejected without DDR traffic.
  changed_cap=saved_cap; changed_cap[195:193]=1; program_cap(changed_cap);
  for(int channel=0;channel<2;channel++) for(int tag=0;tag<64;tag++) begin
    lam_model_tag=6'(tag);
    read_line(channel,1,8'h65); denied_line(1,channel);
  end
  program_cap(saved_cap);
  assert(aliases==8192 && denied_transactions-denied_before==896)
    else $fatal(1,"LAM_BOUNDARY_COVERAGE");
  lam_model_active=0; lam_model_tag=0;
  $display("LAM_BOUNDARY_PASS: tags=64 stripes=2 alias_checks=%0d denied=%0d host_translation=behavioral_model native_per_pointer_key_transport=0",aliases,denied_transactions-denied_before);
endtask
