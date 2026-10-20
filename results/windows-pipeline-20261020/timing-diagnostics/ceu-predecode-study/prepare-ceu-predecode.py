from pathlib import Path
import re,shutil,hashlib,json
root=Path('.').resolve();base=root/'build/board-20261020'
original=(root/'rtl/capability_extension_unit.sv').read_text()
source=original
start=source.index('    for (int idx = 0; idx < SHADOW_REG_COUNT; idx++) begin\n',source.index('// Decode the dedicated CSRs'))
end=source.index("    shadow_read_data = '0;",start)
oldloop=source[start:end]
assert oldloop.endswith('    end\n')
body=oldloop.split('\n',1)[1][:-len('    end\n')].replace('shadow_read_select[idx]','shadow_read_hit').replace('csr_address','a')
csrs=['CEU_CMD','CEU_STATUS','CEU_TOKEN_IN','CEU_TOKEN_OUT','CEU_ADDR_IN','CEU_ADDR_OUT','FAULT_ADDR','FAULT_INFO','REVOKE_BITMAP','META_CFG','META_PAGE','META_BASE','META_BOUND']
logic='''  // Decode in parallel with csr_address's existing input register. The
  // bank snapshot still occurs on the same edge as the old implementation,
  // before simultaneous CSR writes commit. No CSR latency is added.
  function automatic logic shadow_read_hit(input logic [15:0] a, input int idx);
'''+body+'''  endfunction
  function automatic logic [12:0] dedicated_read_decode(input logic [15:0] a);
'''+''.join(f'    dedicated_read_decode[{i}] = a == MMIO_{n}[15:0];\n' for i,n in enumerate(csrs))+'''  endfunction
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON; -name MAX_FANOUT 64" *)
  logic [SHADOW_REG_COUNT-1:0] shadow_base_select, shadow_bound_select, shadow_meta_select;
  (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON; -name MAX_FANOUT 64" *)
  logic [12:0] dedicated_select;
  if (PIPELINE_MMIO) begin : g_read_predecode
    always_ff @(posedge clk) begin
      for (int idx=0; idx<SHADOW_REG_COUNT; idx++) begin
        shadow_base_select[idx] <= shadow_read_hit(avmm_address,idx) && avmm_address[4:3]==2'd0;
        shadow_bound_select[idx] <= shadow_read_hit(avmm_address,idx) && avmm_address[4:3]==2'd1;
        shadow_meta_select[idx] <= shadow_read_hit(avmm_address,idx) && avmm_address[4:3]==2'd2;
      end
      dedicated_select <= dedicated_read_decode(avmm_address);
    end
  end else begin : g_read_decode_direct
    always_comb begin
      for (int idx=0; idx<SHADOW_REG_COUNT; idx++) begin
        shadow_base_select[idx] = shadow_read_hit(csr_address,idx) && csr_address[4:3]==2'd0;
        shadow_bound_select[idx] = shadow_read_hit(csr_address,idx) && csr_address[4:3]==2'd1;
        shadow_meta_select[idx] = shadow_read_hit(csr_address,idx) && csr_address[4:3]==2'd2;
      end
      dedicated_select = dedicated_read_decode(csr_address);
    end
  end
'''
source=source[:start]+source[end:]
old='  logic [SHADOW_REG_COUNT-1:0] shadow_read_select;'
assert source.count(old)==1
source=source.replace(old,logic.rstrip())
for field,name in enumerate(['base','bound','meta']):
 old=f"shadow_read_select[bank*READ_BANK_SIZE+slot] && csr_address[4:3] == 2'd{field}"
 assert source.count(old)==1
 source=source.replace(old,f'shadow_{name}_select[bank*READ_BANK_SIZE+slot]')
for i,n in enumerate(csrs):
 old=f'{{64{{csr_address == MMIO_{n}[15:0]}}}}'
 assert source.count(old)==1
 source=source.replace(old,f'{{64{{dedicated_select[{i}]}}}}')
# Preserve a sandbox source tree for simulation without changing the board's
# frozen implementation or the current-source evidence cohort.
sandbox=base/'ceu-predecode-source';(sandbox/'rtl').mkdir(parents=True)
for p in (root/'rtl').iterdir():
 if p.name!='capability_extension_unit.sv':(sandbox/'rtl'/p.name).symlink_to(p,target_is_directory=p.is_dir())
(sandbox/'rtl/capability_extension_unit.sv').write_text(source)
# Include the actual upstream address-register boundary: the new decoder must
# meet a timed input-register -> decoder-register path, not a cut virtual I/O.
ref=base/'ceu-read-timing-s21';top=(ref/'ceu_read_timing.sv').read_text()
insert=''' logic [15:0] address_q;
 logic read_q,write_q,key_valid_q;
 logic [63:0] writedata_q;
 logic [7:0] byteenable_q;
 logic [5:0] key_data_q;
 (* altera_attribute = "-name ALLOW_REGISTER_RETIMING OFF; -name PRESERVE_REGISTER ON" *)
 logic [15:0] address_boundary_q;
 always_ff @(posedge clk) begin
  address_boundary_q<=address;
  read_q<=read; write_q<=write; writedata_q<=writedata;
  byteenable_q<=byteenable; key_data_q<=key_data; key_valid_q<=key_valid;
 end
'''
insert=insert.replace(' logic [15:0] address_q;\n','')
top=top.replace(' capability_extension_unit',insert+' capability_extension_unit')
for name in ['read','write','writedata','byteenable']:
 top=top.replace('.avmm_'+name+'('+name+')','.avmm_'+name+'('+name+'_q)')
top=top.replace('.avmm_address(address)','.avmm_address(address_boundary_q)').replace('.spdm_derived_key(key_data)','.spdm_derived_key(key_data_q)').replace('.spdm_key_valid(key_valid)','.spdm_key_valid(key_valid_q)')
for variant,rtl in [('registered-base',original),('predecode',source)]:
 d=base/('ceu-read-timing-'+variant);d.mkdir()
 for n in ['capcxl_pkg.sv','core.sdc','build.tcl','report.tcl','run.py']:shutil.copy2(ref/n,d/n)
 (d/'capability_extension_unit.sv').write_text(rtl)
 (d/'ceu_read_timing.sv').write_text(top)
 meta=dict(scope='Native legacy CEU diagnostic including registered upstream CSR inputs; external I/O/reset excluded; no board acceptance',variant=variant,reference_ceu_sha256=hashlib.sha256(original.encode()).hexdigest(),frequency_mhz=450,seed=16,source_sha256={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in d.glob('*.sv')})
 (d/'source.json').write_text(json.dumps(meta,indent=2)+'\n')
 print(d)
