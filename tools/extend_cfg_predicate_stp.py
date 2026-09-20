"""Add raw receive predicates and their state to the existing CAM collector."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET

from extend_cfg_receive_stp import add_nodes

HEADER_BITS = (6, 7, 16, 17, 23, *range(24, 32))
CHECKS = ("rx_payload_len_err", "rcv_malf_data_phase",
          "gtihdrchk1|encoded_error_type[0]", "gtihdrchk1|local_tlp_prefix_unsptd")


def extend(stp, manifest_path, inventory, register_clocks, output):
    targets = [output, output.with_suffix(".manifest.json"),
               output.with_suffix(".parser-clocks.tsv"), output.with_suffix(".predicate-nodes.tsv")]
    if any(p.exists() for p in targets):
        raise ValueError("refusing to overwrite diagnostic evidence")
    tree = ET.parse(stp)
    manifest = json.loads(manifest_path.read_text())
    entries = {e["name"]: e for e in manifest["instances"]}
    if len(entries) != 9 or set(entries) != {f"cfg_path_{i}" for i in range(9)}:
        raise ValueError("expected nine unique native collectors")
    entry = entries["cfg_path_0"]
    candidates = {}
    for line in inventory.read_text().splitlines():
        fields = line.split("\t")
        if len(fields) == 4 and fields[:2] == ["CANDIDATE", "stp_pre_synthesis"]:
            candidates[fields[3]] = fields[2]
    bases = {name.rsplit("|", 1)[0] for name in candidates
             if name.endswith("|gti1|rx_payload_len_err")}
    if len(bases) != 1:
        raise ValueError("ambiguous or missing receive predicate hierarchy")
    base = bases.pop()
    selected = {base + "|" + name: "comb" for name in CHECKS}
    selected.update({f"{base}|tlp_length_cnt_q[{i}]": "reg" for i in range(11)})
    selected.update({f"{base}|cmb_rx_hdr_q[{i}]": "reg" for i in HEADER_BITS})
    selected[f"{base}|pp_qc_hdr[135]"] = "reg"
    resets = [n for n in candidates if n.endswith("|ckunit|devreset1|LUreset_b_i")]
    if len(resets) != 1:
        raise ValueError("ambiguous or missing receive reset")
    selected[resets[0]] = "reg"
    for name, kind in selected.items():
        if candidates.get(name) != kind:
            raise ValueError("missing or unexpected candidate type: " + name)
    # Preserve all v10 samples, clocks, triggers, pipeline depth and TX alignment.
    sigset = tree.getroot().find("instance[@name='cfg_path_0']/signal_set")
    added = add_nodes(sigset, entry, selected)
    manifest.update(status="generated_not_fitted", hardware_positive_control_passed=False,
                    wire_completion_proven=False)
    manifest["predicate_capture"] = {
        "collector": "cfg_path_0", "nodes": selected, "added_bits": len(added),
        "source_kind": "pre_synthesis_raw_signals_not_v10_optimized_lut_polarities",
        "clock_qualified": False, "fitted_connections_verified": False,
        "predicate_semantics_proven": False}
    manifest["limits"].extend([
        "Raw RTL predicate names do not identify the polarity of previously observed synthesized LUT branches.",
        "Each new tap requires fitted connectivity, acquisition timing, and register-fanin clock qualification.",
        "CAM SOP is not request-filtered: correlate the full captured header before interpreting predicates."])
    for path in (stp, manifest_path, inventory, register_clocks):
        manifest["source_sha256"][str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
    with register_clocks.open(newline="") as stream:
        reader = csv.DictReader(stream, delimiter="\t")
        if reader.fieldnames != ["rtl_alias", "clock_domain", "period_ns"]:
            raise ValueError("invalid inherited register clocks")
        clock_rows = list(reader)
    old = {row["rtl_alias"] for row in clock_rows}
    for node, kind in selected.items():
        if kind == "reg" and node not in old:
            clock_rows.append(dict(rtl_alias=node, clock_domain=entry["clock_domain"],
                                   period_ns=entry["constraint_period_ns"]))
    ET.indent(tree, space="  ")
    tree.write(output, encoding="utf-8", xml_declaration=True)
    targets[1].write_text(json.dumps(manifest, indent=2) + "\n")
    with targets[2].open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=["rtl_alias", "clock_domain", "period_ns"], delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(clock_rows)
    with targets[3].open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(["rtl_alias", "kind", "clock_domain", "period_ns"])
        for node, kind in sorted(selected.items()):
            writer.writerow([node, kind, entry["clock_domain"], entry["constraint_period_ns"]])
    return {"added_bits": len(added), "collector_bits": entry["sample_bits"],
            "fitted_or_board_qualified": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("stp", "manifest", "inventory", "register-clocks", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    print(json.dumps(extend(args.stp, args.manifest, args.inventory, args.register_clocks, args.output)))
