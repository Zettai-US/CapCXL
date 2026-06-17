#!/usr/bin/env python3
"""Generate experimental Type2/Type3 CXL endpoint IP candidates.

This is an unsupported Quartus generator hack. Quartus 25.1 ships the lower
R-tile CXL topology value "PIPE Directx8 + CXLx8", but the public top-level CXL
IP clamps CXL_LANE_WIDTH to CXLx16. This script backs up and patches that
top-level range, then regenerates two standalone IP variants:

  * Type2 SRAM/no-DDR candidate: IP-cxltyp2, PIPE Directx8 + CXLx8
  * Type3 memory candidate:     IP-cxltyp3ddr, PIPE Directx8 + CXLx8

The second x8 half of each generated IP is still a PIPE-direct half, not an
official second CXL endpoint.  The point of this script is to make the hard-IP
resource conflict visible to qsys/quartus instead of hiding it in comments.

Use --mode forged-dual to make a stronger unsupported attempt:

  * Add a fake "CXLx8 + CXLx8" GUI value.
  * Map it in the lower CXL common generator to pcie_x8x8 HSSI topology.
  * Generate Type2 and Type3 candidates from that forged dual-x8 request.

That mode is expected to expose whether the CXL wrapper can survive a lower
x8x8 HSSI topology. It is not a vendor-supported configuration.

Observed Quartus 25.1 result: pipe-direct generation completes but is not a
second CXL endpoint. forged-dual reaches pcie_x8x8 in the lower HSSI parameter
space, then qsys-generate rejects the CXL AST/full-TLP-bypass combination with
RNR topology/functional-mode rules. Treat any residual generated files from a
failed run as diagnostic artifacts only.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path


REPO = Path(__file__).resolve().parents[1]
SOURCE_IP = REPO / "intel_rtile_cxl_top_cxltyp2_ed.ip"
DEFAULT_OUT = REPO / "ip_hack" / "cxl_dual_endpoint"
PART = "AGIB023R18A1E1V"
FAMILY = "Agilex 7"

PIPE_LANE = "PIPE Directx8 + CXLx8"
FORGED_DUAL_LANE = "CXLx8 + CXLx8"
TOP_OLD_RANGE = '{"CXLx16" }'
TOP_PIPE_RANGE = '{"CXLx16" "PIPE Directx8 + CXLx8" }'
TOP_DUAL_RANGE = '{"CXLx16" "PIPE Directx8 + CXLx8" "CXLx8 + CXLx8" }'
TOP_TAG_OLD = ' set_instance_parameter_value  $rtile_inst cxlio_tag_support_user_hwtcl "2"'
TOP_TAG_DUAL = ''' if {[regexp {CXLx8[[:space:]]*\\+[[:space:]]*CXLx8} $cxl_lane_width]} {
   set_instance_parameter_value  $rtile_inst cxlio_tag_support_user_hwtcl "0"
 } else {
   set_instance_parameter_value  $rtile_inst cxlio_tag_support_user_hwtcl "2"
 }'''
COMMON_OLD_RANGE = '{"CXLx16" "PIPE Directx8 + CXLx8"}'
COMMON_DUAL_RANGE = '{"CXLx16" "PIPE Directx8 + CXLx8" "CXLx8 + CXLx8"}'
COMMON_CXL_TOPOLOGY_OLD = '''        { hssi_ctr_topology_hwtcl                   true        true                    false               STRING         "cxl_x16_up"                                    {"cxl_x16_up" \\
                                                                                                                                                                           "disabled_system" \\
                                                                                                                                                                           "pipe_direct_cxl_x8" \\
                                                                                                                                                                           "pipe_direct_full" }'''
COMMON_CXL_TOPOLOGY_DUAL = '''        { hssi_ctr_topology_hwtcl                   true        true                    false               STRING         "cxl_x16_up"                                    {"cxl_x16_up" \\
                                                                                                                                                                           "disabled_system" \\
                                                                                                                                                                           "pcie_x8x8" \\
                                                                                                                                                                           "pipe_direct_cxl_x8" \\
                                                                                                                                                                           "pipe_direct_full" }'''
COMMON_VALIDATE_OLD = '''    if {$is_rnrb && [regexp "PIPE" $PROP_VALUE] } {
        ip_set_param "parameter.hssi_ctr_topology_hwtcl.value" "pipe_direct_cxl_x8"'''
COMMON_VALIDATE_DUAL = '''    if {[regexp {CXLx8[[:space:]]*\\+[[:space:]]*CXLx8} $PROP_VALUE]} {
        ip_set_param "parameter.hssi_ctr_topology_hwtcl.value" "pcie_x8x8"
        ip_set_param "parameter.pipe_direct_mode_hwtcl.value"   0
        ip_set_param "parameter.hssi_avmm1_if_pldadapt_uc_blocking_hwtcl.value" "enable"
        ip_set_param "parameter.cxlio_num_of_pf_hwtcl.value" 1
        ip_set_param "parameter.cxlio_pf0_enable_hwtcl.value" 1
        catch { ip_set_param "parameter.hssi_ctr_u_ial_top_rnr_ialup_icm_inst_rnr_pialup_inst_virtual_num_of_pf.value" "num_1" }
    } elseif {$is_rnrb && [regexp "PIPE" $PROP_VALUE] } {
        ip_set_param "parameter.hssi_ctr_topology_hwtcl.value" "pipe_direct_cxl_x8"'''
BAD_NON_DERIVED_WRITE = '        ip_set_param "parameter.true_independent_support_mode.value" 1\n'
EXPORT_BLOCK_RE = re.compile(
    r"\n\t# add the exports\n.*?\n\t# set values for exposed HDL parameters",
    re.DOTALL,
)


def die(message):
    print("error: %s" % message, file=sys.stderr)
    return 1


def run(cmd, cwd, env, log_path=None):
    print("+ %s" % " ".join(str(part) for part in cmd))
    proc = subprocess.Popen(
        [str(part) for part in cmd],
        cwd=str(cwd),
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        errors="replace",
    )
    lines = []
    assert proc.stdout is not None
    for line in proc.stdout:
        print(line, end="")
        lines.append(line)
    rc = proc.wait()
    if log_path is not None:
        log_path.write_text("".join(lines), encoding="utf-8")
    if rc:
        raise subprocess.CalledProcessError(rc, cmd)


def quartus_root_from_args(value):
    if value:
        return Path(value).resolve()
    env_root = os.environ.get("QUARTUS_ROOTDIR")
    if env_root:
        path = Path(env_root).resolve()
        if path.name == "quartus":
            return path.parent
        return path
    return Path("/opt/altera_pro/25.1")


def qsys_tool(quartus_root, name):
    candidates = [
        quartus_root / "qsys" / "bin" / name,
        quartus_root / "quartus" / "sopc_builder" / "bin" / name,
    ]
    for candidate in candidates:
        if candidate.exists():
            return candidate
    raise FileNotFoundError("could not find %s under %s" % (name, quartus_root))


def make_env(quartus_root):
    env = os.environ.copy()
    env["QUARTUS_ROOTDIR"] = str(quartus_root / "quartus")
    return env


def cxl_top_tcl(quartus_root):
    return quartus_root / "ip" / "altera" / "intel_rtile_cxl_top" / "top" / "intel_rtile_cxl_top_hw.tcl"


def cxl_common_tcl(quartus_root):
    return quartus_root / "ip" / "altera" / "intel_rtile" / "cxl" / "io" / "common" / "tcl" / "intel_rtile_cxl_common_parameters.tcl"


def backup_file(path):
    backup = path.with_suffix(path.suffix + ".capcxl.bak")
    if not backup.exists():
        shutil.copy2(path, backup)
        print("backup written: %s" % backup)
    return backup


def patch_top_generator(quartus_root):
    top_tcl = cxl_top_tcl(quartus_root)
    if not top_tcl.exists():
        raise FileNotFoundError(top_tcl)

    text = top_tcl.read_text(encoding="utf-8", errors="replace")
    lines = text.splitlines()
    active_idx = None
    for idx, line in enumerate(lines):
        if re.match(r"\s*\{\s*CXL_LANE_WIDTH\b", line):
            active_idx = idx
            break
    if active_idx is None:
        raise RuntimeError("could not find active CXL_LANE_WIDTH parameter in %s" % top_tcl)
    if TOP_DUAL_RANGE in lines[active_idx]:
        old_range = None
    elif TOP_PIPE_RANGE in lines[active_idx]:
        old_range = TOP_PIPE_RANGE
    elif TOP_OLD_RANGE in lines[active_idx]:
        old_range = TOP_OLD_RANGE
    else:
        raise RuntimeError("could not find expected CXL_LANE_WIDTH range in active line of %s" % top_tcl)

    backup_file(top_tcl)
    if old_range is not None:
        lines[active_idx] = lines[active_idx].replace(old_range, TOP_DUAL_RANGE, 1)
    text = "\n".join(lines) + "\n"
    if TOP_TAG_OLD in text:
        text = text.replace(TOP_TAG_OLD, TOP_TAG_DUAL, 1)
    elif TOP_TAG_DUAL not in text:
        tag_lines = text.splitlines()
        for idx, line in enumerate(tag_lines):
            if (
                "regexp {CXLx8" in line
                and "$cxl_lane_width" in line
            ):
                end_idx = None
                saw_default_tag = False
                for scan_idx in range(idx + 1, min(len(tag_lines), idx + 20)):
                    if 'cxlio_tag_support_user_hwtcl "2"' in tag_lines[scan_idx]:
                        saw_default_tag = True
                    if saw_default_tag and tag_lines[scan_idx].strip() == "}":
                        end_idx = scan_idx + 1
                        break
                if end_idx is None:
                    raise RuntimeError("could not find end of cxlio_tag_support_user_hwtcl block in %s" % top_tcl)
                tag_lines[idx:end_idx] = TOP_TAG_DUAL.splitlines()
                text = "\n".join(tag_lines) + "\n"
                break
        else:
            raise RuntimeError("could not patch cxlio_tag_support_user_hwtcl in %s" % top_tcl)
    elif old_range is None:
        print("generator already patched: %s" % top_tcl)
        return top_tcl
    top_tcl.write_text(text, encoding="utf-8")
    print("patched generator: %s" % top_tcl)
    return top_tcl


def patch_common_generator(quartus_root):
    common_tcl = cxl_common_tcl(quartus_root)
    if not common_tcl.exists():
        raise FileNotFoundError(common_tcl)

    text = common_tcl.read_text(encoding="utf-8", errors="replace")
    original = text
    if BAD_NON_DERIVED_WRITE in text:
        text = text.replace(BAD_NON_DERIVED_WRITE, "")

    if COMMON_OLD_RANGE in text:
        text = text.replace(COMMON_OLD_RANGE, COMMON_DUAL_RANGE, 1)
    elif COMMON_DUAL_RANGE not in text:
        raise RuntimeError("could not find expected top_topology_hwtcl range in %s" % common_tcl)

    if COMMON_CXL_TOPOLOGY_OLD in text:
        text = text.replace(COMMON_CXL_TOPOLOGY_OLD, COMMON_CXL_TOPOLOGY_DUAL, 1)
    elif COMMON_CXL_TOPOLOGY_DUAL not in text:
        raise RuntimeError("could not patch hssi_ctr_topology_hwtcl range in %s" % common_tcl)

    if COMMON_VALIDATE_OLD in text:
        text = text.replace(COMMON_VALIDATE_OLD, COMMON_VALIDATE_DUAL, 1)
    elif COMMON_VALIDATE_DUAL not in text:
        validate_lines = text.splitlines()
        for idx, line in enumerate(validate_lines):
            if "regexp {CXLx8" not in line or "$PROP_VALUE" not in line:
                continue
            end_idx = None
            for scan_idx in range(idx + 1, min(len(validate_lines), idx + 20)):
                if '} elseif {$is_rnrb && [regexp "PIPE" $PROP_VALUE] } {' in validate_lines[scan_idx]:
                    end_idx = scan_idx + 1
                    break
            if end_idx is None:
                raise RuntimeError("could not find end of validate_top_topology_hwtcl dual branch in %s" % common_tcl)
            validate_lines[idx:end_idx] = COMMON_VALIDATE_DUAL.splitlines()
            text = "\n".join(validate_lines) + "\n"
            break
        else:
            raise RuntimeError("could not patch validate_top_topology_hwtcl in %s" % common_tcl)

    if text == original:
        print("common generator already patched: %s" % common_tcl)
        return common_tcl

    backup_file(common_tcl)
    common_tcl.write_text(text, encoding="utf-8")
    print("patched common generator: %s" % common_tcl)
    return common_tcl


def patch_generator(quartus_root):
    patch_top_generator(quartus_root)
    patch_common_generator(quartus_root)


def restore_generator(quartus_root):
    restored = 0
    for path in (cxl_top_tcl(quartus_root), cxl_common_tcl(quartus_root)):
        backup = path.with_suffix(path.suffix + ".capcxl.bak")
        if not backup.exists():
            print("missing backup, leaving unchanged: %s" % backup)
            continue
        shutil.copy2(backup, path)
        restored += 1
        print("restored generator from %s" % backup)
    if restored == 0:
        raise FileNotFoundError("no CapCXL generator backups found under %s" % quartus_root)


def export_template(qsys_generate, source_ip, template_dir, env):
    template_dir.mkdir(parents=True, exist_ok=True)
    run(
        [
            qsys_generate,
            source_ip,
            "--export-qsys-script",
            "--omit-ip-version",
            "--bypass-quartus-project",
        ],
        cwd=template_dir,
        env=env,
        log_path=template_dir / "export_template.log",
    )
    exported = template_dir / (source_ip.stem + ".tcl")
    source_side_exported = source_ip.parent / (source_ip.stem + ".tcl")
    if not exported.exists() and source_side_exported.exists():
        shutil.move(source_side_exported, exported)
    if not exported.exists():
        raise FileNotFoundError("qsys export did not create %s" % exported)
    return exported


def rewrite_template(template, source_base, variant, design_type, lane_width, uniq_id):
    text = template.read_text(encoding="utf-8", errors="replace")
    text = text.replace(source_base, variant)
    text = re.sub(
        r"set_instance_parameter_value intel_rtile_cxl_top_0 \{DESIGN_TYPE\} \{[^}]+\}",
        "set_instance_parameter_value intel_rtile_cxl_top_0 {DESIGN_TYPE} {%s}" % design_type,
        text,
    )
    text = re.sub(
        r"set_instance_parameter_value intel_rtile_cxl_top_0 \{CXL_LANE_WIDTH\} \{[^}]+\}",
        "set_instance_parameter_value intel_rtile_cxl_top_0 {CXL_LANE_WIDTH} {%s}" % lane_width,
        text,
    )
    text = re.sub(
        r"set_instance_parameter_value intel_rtile_cxl_top_0 \{CXLIPUNIQID\} \{[^}]+\}",
        "set_instance_parameter_value intel_rtile_cxl_top_0 {CXLIPUNIQID} {%d}" % uniq_id,
        text,
    )
    text = EXPORT_BLOCK_RE.sub(
        "\n\t# Exports are auto-derived from AUTO_EXPORT for the selected DESIGN_TYPE.\n\n\t# set values for exposed HDL parameters",
        text,
    )
    return text


def create_variant(qsys_script, qsys_generate, template, source_base, out_dir, env, variant, design_type, lane_width, uniq_id):
    variant_dir = out_dir / variant
    variant_dir.mkdir(parents=True, exist_ok=True)
    create_tcl = variant_dir / ("create_%s.tcl" % variant)
    create_tcl.write_text(
        rewrite_template(template, source_base, variant, design_type, lane_width, uniq_id),
        encoding="utf-8",
    )
    run(
        [qsys_script, "--new-quartus-project=qproj", "--script=%s" % create_tcl.name],
        cwd=variant_dir,
        env=env,
        log_path=variant_dir / "qsys_script.log",
    )
    ip_file = variant_dir / ("%s.ip" % variant)
    if not ip_file.exists():
        raise FileNotFoundError("qsys-script did not create %s" % ip_file)
    run(
        [
            qsys_generate,
            ip_file,
            "--synthesis=VERILOG",
            "--bypass-quartus-project",
            "--part=%s" % PART,
            "--clear-output-directory",
        ],
        cwd=variant_dir,
        env=env,
        log_path=variant_dir / "qsys_generate_synth.log",
    )
    return ip_file


def main(argv):
    parser = argparse.ArgumentParser(description="Hack Quartus CXL generator and build Type2/Type3 x8 endpoint candidates.")
    parser.add_argument("--quartus-root", default=None, help="Quartus Pro root, default /opt/altera_pro/25.1")
    parser.add_argument("--source-ip", default=str(SOURCE_IP), help="Existing Type2 IP used as qsys template source")
    parser.add_argument("--out-dir", default=str(DEFAULT_OUT), help="Output directory for generated hack IPs")
    parser.add_argument(
        "--mode",
        choices=("pipe-direct", "forged-dual"),
        default="pipe-direct",
        help="pipe-direct uses the hidden PIPE Directx8 + CXLx8 value; forged-dual asks for fake CXLx8 + CXLx8 and maps it to pcie_x8x8 HSSI.",
    )
    parser.add_argument("--restore", action="store_true", help="Restore the Quartus generator backup and exit")
    parser.add_argument("--skip-patch", action="store_true", help="Do not patch the installed Quartus generator")
    args = parser.parse_args(argv)

    quartus_root = quartus_root_from_args(args.quartus_root)
    source_ip = Path(args.source_ip).resolve()
    out_dir = Path(args.out_dir).resolve()

    if args.restore:
        restore_generator(quartus_root)
        return 0
    if not source_ip.exists():
        return die("missing source IP %s" % source_ip)

    qsys_script = qsys_tool(quartus_root, "qsys-script")
    qsys_generate = qsys_tool(quartus_root, "qsys-generate")
    env = make_env(quartus_root)

    if not args.skip_patch:
        patch_generator(quartus_root)

    if out_dir.exists():
        shutil.rmtree(out_dir)
    template = export_template(qsys_generate, source_ip, out_dir / "_template", env)
    source_base = source_ip.stem

    if args.mode == "pipe-direct":
        lane = PIPE_LANE
        suffix = "x8hack"
    else:
        lane = FORGED_DUAL_LANE
        suffix = "x8x8forgehack"
    created = [
        create_variant(
            qsys_script,
            qsys_generate,
            template,
            source_base,
            out_dir,
            env,
            "intel_rtile_cxl_top_cxltyp2_%s" % suffix,
            "IP-cxltyp2",
            lane,
            0,
        ),
        create_variant(
            qsys_script,
            qsys_generate,
            template,
            source_base,
            out_dir,
            env,
            "intel_rtile_cxl_top_cxltyp3_%s" % suffix,
            "IP-cxltyp3ddr",
            lane,
            1,
        ),
    ]

    print("")
    print("Generated experimental CXL endpoint candidates:")
    for ip_file in created:
        print("  %s" % ip_file)
    print("")
    if args.mode == "forged-dual":
        print("Requested fake CXLx8 + CXLx8. Verify whether qsys kept pcie_x8x8 HSSI or derived back to cxl_x16_up before attempting fitter.")
    print("Next gate: instantiate both candidates in an RTL wrapper and run quartus_fit to expose any HSSI_Z1578A/R-tile ownership conflict.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
