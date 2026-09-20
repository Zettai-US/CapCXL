"""Correlate same-CAM-clock predicate samples with an exact native RX header."""
import argparse
import json
from pathlib import Path
import re

from decode_cfg_native import decode_header, read_samples
from decode_cfg_receive import masked_vector, scalar

CAM = "|rx_core_fifos_logic[0].rx_core_fifos|cmb_rx_"
PREDICATES = ("rx_payload_len_err", "rcv_malf_data_phase",
              "gtihdrchk1|encoded_error_type[0]", "gtihdrchk1|local_tlp_prefix_unsptd")


def decode_rows(rows, native_header, before=4, after=12):
    if not re.fullmatch(r"[0-9a-fA-F]{32}", native_header):
        raise ValueError("native header must contain exactly 128 known bits")
    if not 0 <= before <= 128 or not 0 <= after <= 128:
        raise ValueError("capture window must be between 0 and 128 samples")
    native_header = native_header.lower()
    observations = []
    for sample, values in rows:
        header = masked_vector(values, CAM + "hdr", 128)
        decoded_native = (bytes.fromhex(header["masked_value"])[::-1].hex()
                          if header["fully_known"] else None)
        observations.append({
            "sample": sample, "sop": scalar(values, CAM + "sop"),
            "eop": scalar(values, CAM + "eop"), "native_header": decoded_native,
            "cam_header": header, "data_dw_valid": masked_vector(values, CAM + "data_dw_valid", 16),
            "checks": {name: scalar(values, "|gti1|" + name) for name in PREDICATES},
            "pp_qc_hdr_135": scalar(values, "|gti1|pp_qc_hdr[135]"),
            "tlp_length_cnt_q": masked_vector(values, "|gti1|tlp_length_cnt_q", 11),
            "cmb_rx_hdr_q": masked_vector(values, "|gti1|cmb_rx_hdr_q", 128),
            "receive_reset_b": scalar(values, "|ckunit|devreset1|LUreset_b_i")})
    windows = []
    for index, row in enumerate(observations):
        if row["sop"] != "1" or row["native_header"] != native_header:
            continue
        start, end = max(0, index - before), min(len(observations), index + after + 1)
        window = [{"relative_sample": i - index, **observations[i]} for i in range(start, end)]
        other_sops = [r["relative_sample"] for r in window if r["relative_sample"] != 0 and r["sop"] == "1"]
        unknown_sops = [r["relative_sample"] for r in window if r["sop"] not in {"0", "1"}]
        windows.append({"request_sample": row["sample"], "samples": window,
                        "other_sop_relative_samples": other_sops,
                        "unknown_sop_relative_samples": unknown_sops,
                        "window_request_isolation_proven": not other_sops and not unknown_sops,
                        "pre_window_truncated": index < before,
                        "post_window_truncated": index + after >= len(observations)})
    return {"request": decode_header(int(native_header, 16)), "windows": windows,
            "status": "matched_raw_observations" if windows else "no_matching_request",
            "error_predicate_proven": False, "dpc_fixed": False,
            "limits": ["Relative samples are within one CAM capture, not HIP latency.",
                       "Predicate values and counter state are raw; no Boolean function or digest contract is inferred.",
                       "Masked values must be read with sampled/known masks; absent and unknown are not zero.",
                       "Request isolation covers only the selected window, not preceding in-flight state."]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path)
    parser.add_argument("--native-header", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = decode_rows(read_samples(args.csv), args.native_header)
    with args.output.open("x") as stream:
        json.dump(result, stream, indent=2)
        stream.write("\n")
    print(json.dumps({"status": result["status"], "request_windows": len(result["windows"])}))
