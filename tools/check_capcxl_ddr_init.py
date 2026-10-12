#!/usr/bin/env python3
"""Validate the real mc_top initialization, including the full address count."""
import argparse
import hashlib
import json
from pathlib import Path
from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top
from check_capcxl_mc_backend import generate_models


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-dir', required=True, type=Path)
    p.add_argument('--partial', action='store_true')
    p.add_argument('--simulator', choices=['verilator', 'vcs'], default='verilator')
    args = p.parse_args()
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    generate_models(build)
    modules = ['ddr_mc_top_common_pkg', 'hdm_axi_if_pkg', 'mc_ecc_pkg', 'mc_top',
               'mc_single_chan_ip2hdm_axi_req_chans', 'mc_single_chan_hdm2ip_axi_resp_chans',
               'mc_single_chan_cdc_reqfifo_ver2', 'mc_single_chan_ram_init_ver2',
               'mc_single_chan_rmw_block_ver2', 'mc_single_chan_ecc_req', 'mc_single_chan_ecc_rsp',
               'mc_single_chan_avmm_fsm', 'mc_single_chan_avmm_rsp', 'mc_single_chan_hdm_axi_fsm',
               'mc_single_chan_devmem_errors', 'mc_devmem_top']
    sources = ['rtl/mc_top/' + name + '.sv' for name in modules]
    sources += ['rtl/mc_top/emif_ip/emif/altera_emif_arch_fm_191/synth/altera_std_synchronizer_nocut.v',
                str(build/'fifo_models.sv'), 'rtl/tb/tb_capcxl_ddr_init.sv']
    defines = ['+define+IA780I=1', '+incdir+' + str(build)]
    if args.partial:
        defines += ['+define+SIM_MC_RAM_INIT_W_ZERO_PARTIAL_ONLY=1']
    binary = compile_top(args.simulator, build, 'tb_capcxl_ddr_init', sources, defines)
    rc, output, elapsed = execute([binary], build, build/'run.log', 7200)
    passed = rc == 0 and 'DDR_INIT_PASS:' in output and 'Fatal:' not in output
    paths = [ROOT/s for s in sources] + [build/n for n in
             ['mc_backend_ports.svh', 'mc_backend_init.svh', 'mc_backend_dut.svh']]
    report = dict(passed=passed, full_initialization=not args.partial,
                  simulator=args.simulator, exit_code=rc, seconds=elapsed,
                  scope='Actual mc_top initialization writes with Avalon backpressure; no PHY, ECC, or physical DDR data-retention proof',
                  source_sha256={str(f):hashlib.sha256(f.read_bytes()).hexdigest() for f in paths},
                  evidence=[line for line in output.splitlines() if 'DDR_INIT_' in line])
    (build/'ddr-init.json').write_text(json.dumps(report,indent=2)+'\n')
    print(output, flush=True)
    return int(not passed)


if __name__ == '__main__':
    raise SystemExit(main())
