"""Retain DRC failures and compare semantic ignored assignments with baseline."""
import argparse
import csv
import json
from pathlib import Path
import re


def section(text, title_pattern, header):
    titles = 0
    active = False
    seen_header = False
    rows = []
    for raw in csv.reader(text.splitlines(), delimiter=";"):
        fields = [v.strip() for v in raw]
        if fields and fields[0] == "":
            fields.pop(0)
        if fields and fields[-1] == "":
            fields.pop()
        if len(fields) == 1 and re.fullmatch(title_pattern, fields[0]):
            titles += 1
            active, seen_header = True, False
            continue
        if not active:
            continue
        if fields == header:
            seen_header = True
        elif seen_header and len(fields) == len(header):
            rows.append(dict(zip(header, fields)))
        elif seen_header and len(fields) == 1 and fields[0] and not set(fields[0]) <= set("+- "):
            active = False
    if titles != 1 or not seen_header:
        raise ValueError("missing/duplicate report section: " + title_pattern)
    return rows


def review(baseline_fit, current_fit, baseline_sta, current_sta):
    ignored_header = ["Name", "Ignored Entity", "Ignored From", "Ignored To", "Ignored Value", "Ignored Source"]
    old = section(baseline_fit, "Ignored Assignments", ignored_header)
    new = section(current_fit, "Ignored Assignments", ignored_header)
    # Flattening an unchanged QIP into the isolated QSF changes provenance labels.
    # Keep full rows, but compare the actual assignment targets and values.
    key = lambda row: tuple(row[c] for c in ignored_header[:-1])
    old_keys, new_keys = {key(r) for r in old}, {key(r) for r in new}
    rule_header = ["Rule", "Severity", "Violations", "Waived", "Tags"]
    pattern = r"Design Assistant \(Signoff\) Results - \d+ of \d+ Rules Failed"
    old_rules = {r["Rule"]: r for r in section(baseline_sta, pattern, rule_header)}
    new_rules = {r["Rule"]: r for r in section(current_sta, pattern, rule_header)}
    number = lambda s: int(s.replace(",", ""))
    changes = []
    for name in sorted(old_rules.keys() | new_rules.keys()):
        a, b = old_rules.get(name), new_rules.get(name)
        if a != b:
            changes.append({"rule": name, "baseline": a, "current": b})
    return {"ignored_assignments": {"baseline_count": len(old), "current_count": len(new),
            "added": sorted(new_keys - old_keys), "removed": sorted(old_keys - new_keys),
            "current_rows": new, "comparison_ignores_provenance_label_only": True},
            "current_failed_rules": [r for r in new_rules.values() if number(r["Violations"]) > 0],
            "rule_changes": changes,
            "clean_drc": all(number(r["Violations"]) == 0 for r in new_rules.values()),
            "new_waivers_added": any(number(r["Waived"]) > number(old_rules.get(n, {"Waived": "0"})["Waived"])
                                     for n, r in new_rules.items()),
            "board_loading_approved_by_this_report": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("baseline-fit", "current-fit", "baseline-sta", "current-sta", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    result = review(args.baseline_fit.read_text(), args.current_fit.read_text(),
                    args.baseline_sta.read_text(), args.current_sta.read_text())
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"ignored_added": len(result["ignored_assignments"]["added"]),
                      "ignored_removed": len(result["ignored_assignments"]["removed"]),
                      "failed_rules": len(result["current_failed_rules"]),
                      "rule_changes": len(result["rule_changes"]),
                      "clean_drc": result["clean_drc"], "new_waivers_added": result["new_waivers_added"]}))
