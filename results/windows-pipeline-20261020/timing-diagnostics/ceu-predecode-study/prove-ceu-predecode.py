from pathlib import Path
import re,json,subprocess,hashlib,time
root=Path(__file__).resolve().parents[2];base=Path(__file__).resolve().parent
old_path=root/'rtl/capability_extension_unit.sv';new_path=base/'ceu-predecode-source/rtl/capability_extension_unit.sv'
old,new=old_path.read_text(),new_path.read_text();pkg=root/'rtl/capcxl_pkg.sv'
constants='\n'.join(re.findall(r'  localparam int MMIO_\w+\s*=\s*[^;]+;',pkg.read_text()))
start=old.index('    for (int idx = 0; idx < SHADOW_REG_COUNT; idx++) begin\n',old.index('// Decode the dedicated CSRs'))
ref_loop=old[start:old.index("    shadow_read_data = '0;",start)]
csrs=['CEU_CMD','CEU_STATUS','CEU_TOKEN_IN','CEU_TOKEN_OUT','CEU_ADDR_IN','CEU_ADDR_OUT','FAULT_ADDR','FAULT_INFO','REVOKE_BITMAP','META_CFG','META_PAGE','META_BASE','META_BOUND']
out=base/'ceu-predecode-proof';out.mkdir(exist_ok=True)
report=dict(passed=False,scope='All binary CSR addresses; exact source-extracted read selectors and their existing input-stage alignment in direct/pipelined modes. Does not prove payload/write logic or physical timing.',source_sha256={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in [old_path,new_path,pkg]},experiments=[])
for mode,mutation in [(0,None),(1,None),(1,'shadow-overlap'),(1,'extra-select-stage')]:
 src=new
 if mutation=='shadow-overlap':
  a='shadow_read_hit &= a != MMIO_META_PAGE[15:0];';assert src.count(a)==1;src=src.replace(a,"shadow_read_hit &= 1'b1;")
 if mutation=='extra-select-stage':
  a='dedicated_select <= dedicated_read_decode(avmm_address);';assert src.count(a)==1;src=src.replace(a,'dedicated_select <= dedicated_read_decode(csr_address);')
 extracted=src[src.index('  function automatic logic shadow_read_hit'):src.index('  localparam int READ_BANK_SIZE')]
 text='''module miter(input clk,input [15:0] avmm_address,output equal);
 parameter PIPELINE_MMIO='''+str(mode)+''';
 localparam SHADOW_REG_COUNT=64;
'''+constants+'''
 logic [15:0] csr_address;
 logic started=0;
 always @(posedge clk) started<=1;
 generate if (PIPELINE_MMIO) begin
  always @(posedge clk) csr_address<=avmm_address;
 end else begin
  assign csr_address=avmm_address;
 end endgenerate
'''+extracted+'''
 logic [SHADOW_REG_COUNT-1:0] shadow_read_select;
 always @* begin
'''+ref_loop+''' end
 wire [12:0] expected_dedicated;
'''+''.join(f' assign expected_dedicated[{i}] = csr_address==MMIO_{n}[15:0];\n' for i,n in enumerate(csrs))+'''
 assign equal = (PIPELINE_MMIO && !started) || (
 shadow_base_select == (shadow_read_select & {64{csr_address[4:3]==2'd0}}) &&
 shadow_bound_select == (shadow_read_select & {64{csr_address[4:3]==2'd1}}) &&
 shadow_meta_select == (shadow_read_select & {64{csr_address[4:3]==2'd2}}) &&
 dedicated_select == expected_dedicated);
endmodule
'''
 name=mutation or ('pipeline' if mode else 'direct');(out/(name+'.sv')).write_text(text)
 commands=f'read_verilog -formal -sv {name}.sv\nprep -top miter\nflatten\nopt_clean\nsat -seq 3 '+('' if mutation else '-tempinduct -verify ')+'-prove equal 1 -show avmm_address -show csr_address -show equal\n'
 (out/(name+'.ys')).write_text(commands)
 start=time.monotonic();r=subprocess.run(['yosys','-Q','-T','-s',name+'.ys'],cwd=out,capture_output=True,text=True,timeout=180)
 log=r.stdout+r.stderr;(out/(name+'.log')).write_text(log)
 marker='SAT proof finished - model found: FAIL!' if mutation else 'Induction step proven: SUCCESS!'
 passed=r.returncode==0 and marker in log
 report['experiments'].append(dict(name=name,mode=mode,negative_control=bool(mutation),passed=passed,exit_code=r.returncode,seconds=time.monotonic()-start,oracle=marker,log=name+'.log'))
 (out/'formal.json').write_text(json.dumps(report,indent=2)+'\n')
 print(name,passed,flush=True)
 if not passed:raise SystemExit(1)
report['passed']=True;(out/'formal.json').write_text(json.dumps(report,indent=2)+'\n')
