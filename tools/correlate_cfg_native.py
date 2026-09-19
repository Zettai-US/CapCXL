"""Correlate one selected native request with TX, without claiming host receipt."""
import argparse
import json
from pathlib import Path


def correlate(captures, kind, bdf, offset):
    events = {}
    for capture in captures:
        for event in capture["events"]:
            if event.get("cycle") is None:
                continue
            key = (event["direction"], event["cycle"], event["segment"], event["raw"])
            if key in events and events[key] != event:
                # Sample numbers can differ between collectors with different triggers.
                a = {k: v for k, v in events[key].items() if k != "sample"}
                b = {k: v for k, v in event.items() if k != "sample"}
                if a != b:
                    raise ValueError("inconsistent duplicate native packet")
            events[key] = event
    requests = [e for e in events.values() if e["direction"] == "rx" and
                e["kind"] == kind and e.get("bdf") == bdf and e.get("offset") == offset]
    result = {"selected_requests": requests, "matching_tx": [],
              "unique_request": len(requests) == 1,
              "tx_window_covers_request": False,
              "native_success_completion_observed": False,
              "physical_wire_proven": False, "host_receipt_proven": False,
              "limit": "One capture session only. Missing TX is only absence within the captured windows."}
    if len(requests) != 1:
        return result
    request = requests[0]
    result["tx_window_covers_request"] = any(
        "tx" in c.get("directions_observable", []) and c.get("cycle_min") is not None and
        c.get("cycle_max") is not None and c["cycle_min"] <= request["cycle"] < c["cycle_max"]
        for c in captures)
    if request["length_dw"] != 1:
        result["limit"] = "Selected request is not the supported one-DWORD configuration transaction."
        return result
    expected = "Cpl" if kind == "CfgWr0" else "CplD"
    matches = [e for e in events.values() if e["direction"] == "tx" and
               e["kind"] in ("Cpl", "CplD") and
               e.get("requester") == request["requester"] and e.get("tag") == request["tag"] and
               e["cycle"] >= request["cycle"]]
    for event in sorted(matches, key=lambda e: e["cycle"]):
        result["matching_tx"].append({**event, "observed_hip_cycle_delta": event["cycle"] - request["cycle"]})
    success = [e for e in matches if e["kind"] == expected and e["status"] == 0 and
               e["length_dw"] == (0 if kind == "CfgWr0" else 1) and
               e.get("ready") == 1 and e.get("sop") == 1 and e.get("eop") == 1 and
               e.get("dvalid") == (0 if kind == "CfgWr0" else 1)]
    # Reject ambiguous repeated completion candidates rather than selecting one.
    result["native_success_completion_observed"] = len(success) == 1 and len(matches) == 1
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("captures", nargs="+", type=Path)
    parser.add_argument("--kind", choices=("CfgRd0", "CfgWr0"), required=True)
    parser.add_argument("--bdf", default="01:00.0")
    parser.add_argument("--offset", type=lambda x: int(x, 0), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError("refusing to overwrite correlation evidence")
    result = correlate([json.loads(p.read_text()) for p in args.captures], args.kind, args.bdf, args.offset)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({key: result[key] for key in ("unique_request", "native_success_completion_observed")}))
