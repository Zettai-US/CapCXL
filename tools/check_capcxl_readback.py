#!/usr/bin/env python3
"""Verify pipelined SAT readback and the board BAR adapter/router integration."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--simulator", choices=("verilator", "vcs"), default="verilator")
    parser.add_argument("--build-dir", type=Path, required=True)
    parser.add_argument("--pipeline-config-read", action="store_true")
    args = parser.parse_args()
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=False)
    common = ["rtl/capcxl_pkg.sv", "rtl/capcxl_access_control.sv"]
    tests = {
        "tb_capcxl_avmm_256to64": (["rtl/capcxl_avmm_256to64.sv",
            "rtl/tb/tb_capcxl_avmm_256to64.sv"], "PASS: capcxl_avmm_256to64"),
        "tb_capcxl_sat_readback": (common + ["rtl/tb/tb_capcxl_sat_readback.sv"], "READBACK_PASS:"),
        "tb_capcxl_sat_bar_readback": (common + ["rtl/capcxl_avmm_256to64.sv",
            "rtl/capcxl_cafu_avmm_router.sv", "rtl/tb/tb_capcxl_sat_bar_readback.sv"], "BAR_READBACK_PASS:")}
    sources = sorted({p for paths, _ in tests.values() for p in paths})
    hashes = {p: hashlib.sha256((ROOT / p).read_bytes()).hexdigest() for p in sources}
    report = {"simulator": args.simulator, "pipeline_config_read": args.pipeline_config_read, "source_sha256": hashes, "tests": []}
    for top, (paths, marker) in tests.items():
        directory = build / top
        binary = compile_top(args.simulator, directory, top, paths,
            ["+define+CAPCXL_PIPELINE_CFG_READ=1"] if args.pipeline_config_read else [])
        code, output, _ = execute([binary], directory, directory / "run.log", 60)
        evidence = [line for line in output.splitlines() if line.startswith(marker)]
        passed = code == 0 and len(evidence) == 1 and "Fatal:" not in output
        report["tests"].append({"top": top, "passed": passed, "exit_code": code,
                                "evidence": evidence, "log": f"{top}/run.log"})
        print(output, flush=True)
    if hashes != {p: hashlib.sha256((ROOT / p).read_bytes()).hexdigest() for p in sources}:
        raise RuntimeError("Sources changed during readback checks")
    report["passed"] = all(row["passed"] for row in report["tests"])
    (build / "readback.json").write_text(json.dumps(report, indent=2) + "\n")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
