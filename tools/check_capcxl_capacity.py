#!/usr/bin/env python3
"""Bind the native capacity advertisement to the actual SPD/EMIF address port.

Source integration check only. Sparse alias simulations, complete init, routed
timing/CDC and physical full-capacity data tests remain separate requirements.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
from check_capcxl_ddr_spd import decode, parameters, compare


def check(root, spd_dir):
    paths = ['rtl/mc_top/ddr_mc_top_common_pkg.sv','rtl/mc_top/mc_emif_avmm.sv',
        'rtl/capcxl_g5x8x2_top.sv','rtl/capcxl_csr_fabric.sv',
        'rtl/capcxl_cafu_avmm_router.sv',
        'rtl/mc_top/emif_ddr4_gen/emif_ddr4.ip',
        'rtl/mc_top/emif_ddr4_gen/emif_ddr4/synth/emif_ddr4.v']
    text = {p:re.sub(r'//[^\n]*|/\*.*?\*/','',(root/p).read_text(),flags=re.S) for p in paths}
    pkg = text[paths[0]]
    ia = pkg.split('`ifdef IA780I')
    widths = re.findall(r'MCTOP_EMIF_AMM_ADDR_WIDTH\s*=\s*(\d+)',ia[-1].split('`else')[0])
    assert widths == ['28'], 'Full 16 GiB channel needs 28 Avalon line-address bits'
    assert re.search(r'input\s+wire\s*\[27:0\]\s+amm_address_0',text[paths[-1]])
    wrapper = text[paths[1]].split('GEN_CHAN_COUNT_EMIF_IA780I')[1].split('`else')[0]
    assert re.search(r'\.amm_address_0\s*\(emif_amm_address\[chanCount\]\)',wrapper), 'Physical port must not zero-fill high address bits'
    top = re.sub(r'\s+','',text[paths[2]])
    assert 'assignemif_amm_address[ch]=hdm2emif_address[ch][ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_ADDR_WIDTH-1:0];' in top
    assert "NATIVE_MEMORY_BYTES=(64'd1<<(ddr_mc_top_common_pkg::MCTOP_EMIF_AMM_ADDR_WIDTH+6))*ddr_mc_top_common_pkg::MCTOP_MC_CHANNEL;" in top
    assert '.MEMORY_BYTES(NATIVE_MEMORY_BYTES))u_csr_fabric' in top
    assert '.MEMORY_BYTES(MEMORY_BYTES))u_router' in re.sub(r'\s+','',text[paths[3]])
    assert 'ip_readdata = MEMORY_BYTES;' in text[paths[4]]
    assert "assignmc2ip_memsize=64'b0;" in top, 'Legacy early-DVSEC input must stay tied off'
    assert re.search(r'MCTOP_MC_CHANNEL\s*=\s*2',pkg), 'This profile requires two channels'
    params = parameters(root/paths[-2])
    channels = []
    source_hashes = {p:hashlib.sha256((root/p).read_bytes()).hexdigest() for p in paths}
    for c in range(2):
        files = [spd_dir/f'dimm{c}-spd-page{i}.bin' for i in range(2)]
        spd = decode(b''.join(p.read_bytes() for p in files))
        checks = compare(spd,params)
        assert all(x['passed'] for x in checks), 'SPD timing/geometry mismatch'
        assert spd['capacity_bytes'] == 2**28*64, 'SPD capacity differs from addressable capacity'
        channels.append(dict(channel=c,bytes=spd['capacity_bytes'],part=spd['part_number']))
        source_hashes.update({str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in files})
    return dict(passed=True,physical_capacity_bytes=sum(c['bytes'] for c in channels),
        avalon_address_bits=28,cacheline_bytes=64,stripe_bit=6,channels=channels,
        source_sha256=source_hashes,hardware_validated=False,
        scope='Source geometry and retained physical SPD; no timing or hardware acceptance claim')


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source-root',type=Path,required=True)
    p.add_argument('--spd-dir',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args()
    result=check(a.source_root.resolve(),a.spd_dir.resolve())
    a.output.write_text(json.dumps(result,indent=2)+'\n')
    print('CAPCXL_GEOMETRY_PASS',result['physical_capacity_bytes'])


if __name__=='__main__':
    main()
