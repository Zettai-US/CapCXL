#!/usr/bin/env python3
"""Fit matched isolated SAT checker variants; no board files or SOFs are changed."""

import argparse
import csv
from datetime import datetime, timezone
import json
import math
from pathlib import Path
import shutil
import subprocess

from ablate_capcxl_core import digest, materialize
from bench_capcxl_core import ROOT, execute


SOURCES = ["rtl/capcxl_pkg.sv", "rtl/capcxl_reset_sync.sv",
           "rtl/capcxl_access_control.sv", "rtl/synth/capcxl_sat_timing_top.sv"]
SCRIPTS = ["tools/build_capcxl_sat_timing.tcl", "tools/report_capcxl_sat_timing.tcl"]
VARIANTS = ("full_sat", "no_bank_register")
SCOPE = "Isolated 256-entry SAT checker with registered timing shell; not board timing"


def read_timing(path, require_setup=True):
    with path.open() as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    if not rows or (require_setup and not any(row["check"] == "setup" for row in rows)):
        raise ValueError("Missing timing paths")
    keys = [(row["corner"], row["check"]) for row in rows]
    if len(set(keys)) != len(keys):
        raise ValueError("Duplicate corner/check")
    for row in rows:
        row["slack_ns"] = float(row["slack_ns"])
        if not math.isfinite(row["slack_ns"]):
            raise ValueError("Non-finite slack")
        if require_setup:
            if row.get("has_violation") not in ("0", "1"):
                raise ValueError("Missing explicit violation query (slack can round to zero)")
            row["has_violation"] = bool(int(row["has_violation"]))
    return rows


def read_resources(path):
    labels = {
        "Logic utilization (ALMs needed / total ALMs on device)": "alms_needed",
        "[A] ALMs used in final placement [=a+b+c+d]": "alms_placed",
        "Dedicated logic registers": "registers",
        "M20K blocks": "m20k_blocks",
        "Total MLAB memory bits": "mlab_bits",
        "DSP Blocks Needed [=A+B+C-D]": "dsp_blocks",
    }
    panels = {}
    with path.open() as stream:
        for row in csv.reader(stream, delimiter="\t"):
            if len(row) < 3 or not row[0].endswith("Fitter Resource Usage Summary"):
                continue
            key = labels.get(row[1].strip())
            if key:
                value = int(row[2].split("/")[0].strip().replace(",", ""))
                if value < 0:
                    raise ValueError("Negative resource count")
                panels.setdefault(row[0], {})[key] = value
    if not panels or any(not {"alms_needed", "alms_placed", "registers"} <= set(row)
                         for row in panels.values()):
        raise ValueError("Missing fitted resource summary")
    return panels


def read_final_resources(path):
    labels = {"Logic utilization (in ALMs)": "alms_needed",
              "Total dedicated logic registers": "registers",
              "Total block memory bits": "block_memory_bits",
              "Total RAM Blocks": "ram_blocks", "Total DSP Blocks": "dsp_blocks"}
    summary = {}
    with path.open() as stream:
        for row in csv.reader(stream, delimiter="\t"):
            if len(row) >= 3 and row[0] == "Fitter||Fitter Summary" and row[1] in labels:
                summary[labels[row[1]]] = int(row[2].split("/")[0].strip().replace(",", ""))
    if set(summary) != set(labels.values()):
        raise ValueError("Missing final fitter resources (place-stage counts are not final)")
    return summary


def read_checks(path):
    required_checks = {"no_clock", "multiple_clock", "loops", "uncertainty"}
    required_ucp = {"Illegal Clocks", "Unconstrained Clocks", "Unconstrained Input Ports",
                    "Paths from Unconstrained Input Ports (Pairs-Only)",
                    "Unconstrained Output Ports", "Paths to Unconstrained Output Ports (Pairs-Only)"}
    checks, unconstrained, fmax, pulse, pulse_columns = {}, {}, {}, {}, {}
    with path.open() as stream:
        for row in csv.reader(stream, delimiter="\t"):
            if len(row) < 3:
                continue
            if "CapCXL Checks" in row[0] and row[1] in required_checks:
                checks[row[1]] = int(row[2])
            if "CapCXL Unconstrained" in row[0] and row[1] in required_ucp:
                unconstrained[row[1]] = [int(row[2]), int(row[3])]
            if "CapCXL Fmax " in row[0] and len(row) >= 4 and row[3] == "core_clk":
                corner = row[0].split("CapCXL Fmax ", 1)[1]
                fmax[corner] = float(row[2].split()[0])
            if "CapCXL Pulse " in row[0]:
                if "Slack" in row[1:]:
                    pulse_columns[row[0]] = row.index("Slack")
                elif row[0] in pulse_columns:
                    corner = row[0].split("CapCXL Pulse ", 1)[1].split("||", 1)[0]
                    pulse[corner] = float(row[pulse_columns[row[0]]])
    if set(checks) != required_checks or set(unconstrained) != required_ucp or not fmax:
        raise ValueError("Missing clock coverage, unconstrained-path checks, or Fmax reports")
    if any(checks.values()) or any(any(values) for values in unconstrained.values()):
        raise ValueError("Clock/constraint coverage issues exist")
    if any(not math.isfinite(value) or value <= 0 for value in fmax.values()):
        raise ValueError("Invalid Fmax result")
    if not set(fmax) <= set(pulse) or any(not math.isfinite(value) for value in pulse.values()):
        raise ValueError("Missing minimum clock pulse/period coverage")
    return {"checks": checks, "unconstrained": unconstrained, "restricted_fmax_mhz": fmax,
            "minimum_pulse_or_period_slack_ns": pulse}


def read_retained_entries(path):
    with path.open() as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    if len(rows) != 256 or {int(row["index"]) for row in rows} != set(range(256)):
        raise ValueError("Not all 256 distinct SAT entries survived synthesis")
    counts = [int(row["register_copies"]) for row in rows]
    if min(counts) < 1:
        raise ValueError("Missing SAT entry register")
    return {"distinct_entries": len(rows), "valid_registers_including_copies": sum(counts)}


def run_stage(command, directory, name, timeout, marker):
    code, output, elapsed = execute(command, directory, directory / (name + ".log"), timeout)
    if code or marker not in output:
        raise RuntimeError(f"{name} failed: {directory / (name + '.log')}\n{output[-3000:]}")
    return elapsed


def verify_resume(report, args, hashes):
    expected = [(variant, seed) for seed in args.seeds for variant in args.variants]
    requested = report.get("requested_runs")
    if requested is None:
        # Initial pilot manifests recorded only runs already started.
        recorded = [[row["variant"], row["seed"]] for row in report["results"]]
        if recorded != [list(x) for x in expected[:len(recorded)]]:
            raise ValueError("Pilot run list is not a prefix of the requested comparison")
        requested = [list(x) for x in expected]
    if (report["device"] != args.device or report["period_ns"] != args.period_ns or
            report["jobs"] != args.jobs or requested != [list(x) for x in expected]):
        raise ValueError("Resume device, clock, jobs and requested runs must match")
    # Report extraction may be revised without changing the fitted circuit.
    for source in SOURCES + SCRIPTS[:1]:
        if report["source_sha256"].get(source) != hashes[source]:
            raise ValueError("Resume source/configuration changed: " + source)
    for row in report["results"]:
        directory = args.build_dir.resolve() / row["directory"]
        for source, sha in row["source_sha256"].items():
            if digest(directory / "sources" / Path(source).name) != sha:
                raise ValueError("Build-local source changed: " + source)
        if row.get("fit_wall_seconds") is not None:
            if "CAPCXL_FIT_COMPLETE" not in (directory / "fit.log").read_text():
                raise ValueError("Missing completed fitter evidence")
            for name, sha in row.get("fit_input_sha256", {}).items():
                if digest(directory / name) != sha:
                    raise ValueError("Fitted project/constraints changed: " + name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-dir", type=Path, required=True)
    parser.add_argument("--quartus-bin", type=Path,
                        default=Path("/opt/altera_pro/25.1/quartus/bin"))
    parser.add_argument("--device", default="AGIB023R18A1E2VR0")
    parser.add_argument("--seeds", type=int, nargs="+", default=[5])
    parser.add_argument("--variants", choices=VARIANTS, nargs="+", default=list(VARIANTS))
    parser.add_argument("--period-ns", type=float, default=4.0)
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--timeout", type=int, default=3600)
    parser.add_argument("--resume", action="store_true",
                        help="Verify sources/settings, reuse completed fits, rerun timing extraction")
    args = parser.parse_args()
    build = args.build_dir.resolve()
    if build == ROOT or ROOT / "build" not in build.parents:
        parser.error("Use an isolated directory below the repository build/ directory")
    if (not math.isfinite(args.period_ns) or args.period_ns <= 0 or args.jobs < 1 or
            args.timeout < 1 or any(seed < 1 for seed in args.seeds) or
            len(set(args.seeds)) != len(args.seeds) or
            len(set(args.variants)) != len(args.variants)):
        parser.error("Invalid period, jobs, timeout, seeds, or duplicate variants")
    # Never mix a stale database or report with a fresh run.
    if build.exists() and any(build.iterdir()) and not args.resume:
        parser.error("Build directory must be empty; choose a new output directory")
    build.mkdir(parents=True, exist_ok=True)
    hashes = {source: digest(ROOT / source) for source in SOURCES + SCRIPTS}
    report = {"utc": datetime.now(timezone.utc).isoformat(),
              "scope": SCOPE,
              "device": args.device, "period_ns": args.period_ns,
              "jobs": args.jobs, "source_sha256": hashes,
              "requested_runs": [[variant, seed] for seed in args.seeds for variant in args.variants],
              "quartus_version": subprocess.check_output(
                  [str(args.quartus_bin / "quartus_sh"), "--version"], text=True).strip(),
              "results": [], "status": "RUNNING"}
    if args.resume:
        previous = json.loads((build / "characterization.json").read_text())
        verify_resume(previous, args, hashes)
        if previous["quartus_version"] != report["quartus_version"]:
            raise ValueError("Quartus version changed since the fit")
        report["results"] = previous["results"]
        report["previous_status"] = previous["status"]
        report["previous_report_script_sha256"] = previous["source_sha256"][SCRIPTS[1]]

    def save():
        (build / "characterization.json").write_text(json.dumps(report, indent=2) + "\n")

    save()
    try:
        for seed in args.seeds:
            for variant in args.variants:
                directory = build / (variant + "_seed" + str(seed))
                source_dir = directory / "sources"
                row = next((item for item in report["results"]
                            if item["variant"] == variant and item["seed"] == seed), None)
                if row is None:
                    source_dir.mkdir(parents=True)
                    overrides = materialize(variant, directory)
                    for source in SOURCES:
                        shutil.copyfile(overrides.get(source, ROOT / source), source_dir / Path(source).name)
                    row = {"variant": variant, "seed": seed, "directory": directory.name,
                           "status": "RUNNING", "source_sha256": {
                               source: digest(source_dir / Path(source).name) for source in SOURCES}}
                    report["results"].append(row)
                save()
                action = "Re-analyzing fitted" if row.get("fit_wall_seconds") is not None else "Fitting"
                print(f"{action} {variant}, seed {seed}, period {args.period_ns} ns", flush=True)
                if row.get("fit_wall_seconds") is None:
                    row["fit_wall_seconds"] = run_stage(
                        [args.quartus_bin / "quartus_sh", "-t", ROOT / SCRIPTS[0], source_dir,
                         args.device, seed, args.period_ns, args.jobs], directory, "fit",
                        args.timeout, "CAPCXL_FIT_COMPLETE")
                    row["fit_input_sha256"] = {
                        name: digest(directory / name) for name in ("capcxl_sat_timing.qsf", "core.sdc")}
                    save()
                row["sta_wall_seconds"] = run_stage(
                    [args.quartus_bin / "quartus_sta", "-t", ROOT / SCRIPTS[1]],
                    directory, "sta", args.timeout, "CAPCXL_STA_COMPLETE")
                row["timing"] = read_timing(directory / "timing.tsv")
                row["stages"] = read_timing(directory / "stages.tsv", require_setup=False)
                row["resources_by_report_panel"] = read_resources(directory / "resources.tsv")
                row["final_resources"] = read_final_resources(directory / "resources.tsv")
                row["coverage"] = read_checks(directory / "checks.tsv")
                row["retained_entries"] = read_retained_entries(directory / "retained_entries.tsv")
                row["worst_slack_ns"] = {
                    kind: min(item["slack_ns"] for item in row["timing"] if item["check"] == kind)
                    for kind in {item["check"] for item in row["timing"]}}
                if set(row["worst_slack_ns"]) != {"setup", "hold", "recovery", "removal"}:
                    raise ValueError("Incomplete timing coverage for the registered/reset shell")
                row["status"] = "MEASURED"
                row["internal_timing_nonnegative"] = all(value >= 0 for value in row["worst_slack_ns"].values())
                row["internal_timing_nonnegative"] &= not any(item["has_violation"] for item in row["timing"])
                row["internal_timing_nonnegative"] &= all(
                    value >= 0 for value in row["coverage"]["minimum_pulse_or_period_slack_ns"].values())
                row["artifact_sha256"] = {path.name: digest(path) for path in directory.iterdir()
                                          if path.is_file() and path.suffix in
                                          (".qsf", ".qpf", ".sdc", ".tsv", ".rpt", ".log", ".diff")}
                save()
                print(f"{variant}: {row['worst_slack_ns']}", flush=True)
        if hashes != {source: digest(ROOT / source) for source in hashes}:
            raise RuntimeError("Sources changed during the run; results are not a matched comparison")
        report["status"] = "MEASURED"
        save()
    except (RuntimeError, OSError, ValueError, subprocess.SubprocessError) as error:
        report["status"] = "INCOMPLETE"
        report["error"] = str(error)
        save()
        raise


if __name__ == "__main__":
    main()
