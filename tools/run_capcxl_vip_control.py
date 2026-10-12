#!/usr/bin/env python3
"""Rerun the existing precompiled VIP-to-VIP binary as an environment control only."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import sys

from bench_capcxl_core import ROOT, execute


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-dir", type=Path, required=True)
    parser.add_argument("--vip-common-lib", type=Path,
                        help="Directory containing the installed libVipCommonNtb.so")
    args = parser.parse_args()
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    binary = ROOT / "simv"
    command = [binary, "+vcs+initreg+0", "+UVM_TESTNAME=capcxl_two_x8_vip_smoke_test",
               "+UVM_VERBOSITY=UVM_LOW", "-ucli", "-do", ROOT / "sim/vip_smoke_control.ucli"]
    for link in range(2):
        for side in ("rc", "ep"):
            command.append(f"+{side}_cfg[{link}]=pcie_cfg.pl_cfg.link_width:8,pcie_cfg.pl_cfg.expected_link_width:8")
    if args.vip_common_lib:
        command = ["env", "LD_LIBRARY_PATH=" + str(args.vip_common_lib) + ":" +
                   os.environ.get("LD_LIBRARY_PATH", ""), *command]
    code, output, elapsed = execute(command, build, build / "vip_control.log", 300)
    counts = {key: int(value) for key, value in re.findall(r"^UVM_(WARNING|ERROR|FATAL)\s*:\s*(\d+)", output, re.M)}
    enumerated = re.findall(r"@ ([0-9.]+) ns: uvm_test_top\.env\[(\d)\].*Enumeration of EP Device Done", output)
    up = re.findall(r"@ ([0-9.]+) ns: uvm_test_top\.env\[(\d)\].*\[link_up\] DL Link is UP", output)
    passed = (code == 0 and all(counts.get(key) == 0 for key in ("ERROR", "FATAL"))
              and {link for _, link in enumerated} == {"0", "1"}
              and {link for _, link in up} == {"0", "1"})
    report = {"utc": datetime.now(timezone.utc).isoformat(), "scope": "VIP-to-VIP environment control ONLY",
              "binary_sha256": hashlib.sha256(binary.read_bytes()).hexdigest(),
              "precompiled_binary": True, "contains_capcxl_dut": False,
              "end_to_end_passed": False, "control_passed": passed, "exit_code": code,
              "wall_seconds": elapsed, "uvm_counts": counts,
              "link_up_time_ns_and_link": up, "enumeration_time_ns_and_link": enumerated}
    (build / "vip_control.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
