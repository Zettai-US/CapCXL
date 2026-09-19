"""Require every full-width TX snapshot bit as an actual native-clock register."""
import argparse
import csv
import json
from pathlib import Path


def review(manifest, rows):
    profiles = [p for p in manifest["instances"]
                if p["trigger_scope"].startswith("native_tx_snapshot_segment")]
    errors = []
    if len(profiles) != 2 or profiles[0]["nodes"] != profiles[1]["nodes"]:
        return {"passed": False, "errors": ["require two identical full TX snapshot vectors"]}
    expected = set(profiles[0]["nodes"])
    actual = {r["rtl_alias"] for r in rows if r["candidate_group"] == "native_tx_snapshot"}
    missing = sorted(expected - actual)
    extra = sorted(actual - expected)
    if missing or extra:
        errors.append({"missing_register_bits": missing, "unexpected_register_bits": extra})
    for row in rows:
        if row["candidate_group"] != "native_tx_snapshot":
            continue
        if row["qualification"] != "single_clock_candidate_only" or \
                row["clock_domains"] != profiles[0]["clock_domain"] or \
                float(row["periods_ns"]) != float(profiles[0]["constraint_period_ns"]):
            errors.append({"wrong_snapshot_clock": row})
    return {"passed": not errors, "errors": errors, "expected_bits": len(expected),
            "physical_alias_bits": len(actual), "wire_transmission_proven": False,
            "semantics": "Constant header bits must exist as port-driven preserved registers; no zero reconstruction."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("manifest", "inventory", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    with args.inventory.open() as stream:
        result = review(json.loads(args.manifest.read_text()), list(csv.DictReader(stream, delimiter="\t")))
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result, indent=2))
    raise SystemExit(0 if result["passed"] else 1)
