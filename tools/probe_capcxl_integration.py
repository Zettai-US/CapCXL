#!/usr/bin/env python3
"""Audit the real CXL IP dependencies and optionally attempt vendor VCS elaboration.

This is a prerequisite probe, not a link or end-to-end traffic test. It never
substitutes black boxes or VIP endpoints for missing Intel DUT models.
"""

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import shlex
import subprocess
import sys

from bench_capcxl_core import ROOT, execute


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--qsys-simdir", type=Path, required=True)
    parser.add_argument("--quartus-root", type=Path, required=True)
    parser.add_argument("--devices-sim-lib-dir", type=Path, required=True)
    parser.add_argument("--build-dir", type=Path, required=True)
    parser.add_argument("--compile", action="store_true")
    args = parser.parse_args()
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    simdir = args.qsys_simdir.resolve()
    script = simdir / "synopsys/vcs/vcs_setup.sh"
    manifest = simdir / "common/vcs_files.tcl"
    report = {"utc": datetime.now(timezone.utc).isoformat(), "scope": "real Intel CXL IP prerequisite probe",
              "end_to_end_passed": False, "link_training_tested": False, "dut_payload_bytes": None,
              "vendor_script_sha256": hashlib.sha256(script.read_bytes()).hexdigest(),
              "vendor_manifest_sha256": hashlib.sha256(manifest.read_bytes()).hexdigest()}
    # Evaluate the generated Tcl with Tcl, preserving its ordered file-list API.
    tcl = """
set simdir [lindex $argv 0]
source $simdir/common/vcs_files.tcl
foreach group {get_common_design_files get_design_files} {
    dict for {key value} [cxl_t3_2slice::$group $simdir] {puts $value}
}
"""
    result = subprocess.run(["tclsh", "/dev/stdin", str(simdir)], input=tcl,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True)
    if result.returncode:
        raise RuntimeError(result.stderr)
    (build / "ip_files.f").write_text(result.stdout)
    inputs = [Path(token) for line in result.stdout.splitlines() for token in shlex.split(line)
              if not token.startswith("+")]
    report["generated_design_files"] = len(inputs)
    report["missing_generated_files"] = [str(path) for path in inputs if not path.is_file()]
    substitutions = {"QUARTUS_SIM_LIB_DIR": str(args.quartus_root / "eda/sim_lib"),
                     "QUARTUS_INSTALL_DIR": str(args.quartus_root),
                     "DEVICES_SIM_LIB_DIR": str(args.devices_sim_lib_dir)}
    libraries = set()
    for variable, suffix in re.findall(r"\$(QUARTUS_SIM_LIB_DIR|DEVICES_SIM_LIB_DIR|QUARTUS_INSTALL_DIR)(/[^\s\"\\]+)",
                                      script.read_text()):
        path = Path(substitutions[variable] + suffix)
        if path.suffix in (".sv", ".v", ".cpp"):
            libraries.add(path)
    report["missing_vendor_libraries"] = [str(path) for path in sorted(libraries) if not path.is_file()]
    report["project_missing_absolute_inputs"] = []
    for line in (ROOT / "ia780i_golden_top_bbrev1.qsf").read_text().splitlines():
        if line.lstrip().startswith("#"):
            continue
        for token in shlex.split(line):
            if token.startswith("/root/") and not Path(token).exists():
                report["project_missing_absolute_inputs"].append(token)
    report["existing_vip_tops_target_legacy_pcie8x8x"] = all(
        "pcie8x8x pcie_ed_sim" in (ROOT / path).read_text()
        for path in ("sim/svt_capcxl_top.sv", "sim/svt_pcie_capcxl_top.sv"))
    report["legacy_ctr_tile_is_black_box"] = "(* black_box *)" in (ROOT / "sim/ctr_tile_bb.sv").read_text()
    report["current_cxl_ip_instance"] = "rtl/capcxl_g5x8x2_top.sv: cxl_t3_2slice u_cxl_ip"
    report["compile_attempted"] = args.compile
    if args.compile:
        command = ["bash", script, "QSYS_SIMDIR=" + str(simdir),
                   "QUARTUS_INSTALL_DIR=" + str(args.quartus_root),
                   "QUARTUS_SIM_LIB_DIR=" + str(args.quartus_root / "eda/sim_lib"),
                   "DEVICES_SIM_LIB_DIR=" + str(args.devices_sim_lib_dir),
                   "SKIP_SIM=1", "USER_DEFINED_ELAB_OPTIONS=-full64"]
        code, output, _ = execute(command, build, build / "vendor_compile.log", 600)
        report["compile_exit_code"] = code
        report["compile_diagnostics"] = [line for line in output.splitlines()
                                         if "Error" in line or "cannot" in line or "could not" in line]
        report["ip_elaborated"] = code == 0 and (build / "simv").exists() and "Error-" not in output
    report["status"] = "BLOCKED" if (report["missing_generated_files"] or
                       report["missing_vendor_libraries"] or not report.get("ip_elaborated")) else "IP_ONLY_ELABORATED"
    (build / "integration.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    # Even a successful IP-only elaboration is not a full integration pass.
    return 2


if __name__ == "__main__":
    sys.exit(main())
