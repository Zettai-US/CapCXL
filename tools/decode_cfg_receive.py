"""Preserve receive FIFO/error observations without inventing vendor encodings."""
import argparse
import json
from pathlib import Path

from decode_cfg_native import read_samples, vector, vector_columns


def masked_vector(values, suffix, width):
    columns = vector_columns(tuple(values), suffix)
    if any(bit >= width for bit in columns):
        raise ValueError("observed vector exceeds declared width: " + suffix)
    sampled, known, value = 0, 0, 0
    for bit, node in columns.items():
        sampled |= 1 << bit
        if values[node] in {"0", "1"}:
            known |= 1 << bit
            value |= int(values[node]) << bit
    digits = (width + 3) // 4
    return {"width": width, "masked_value": f"{value:0{digits}x}",
            "known_mask": f"{known:0{digits}x}", "sampled_mask": f"{sampled:0{digits}x}",
            "fully_known": known == (1 << width) - 1}


def scalar(values, suffix):
    matches = [v for n, v in values.items() if n.endswith(suffix)]
    if len(matches) > 1:
        raise ValueError("ambiguous scalar suffix: " + suffix)
    return matches[0] if matches else None


def decode(path):
    out = {"file": str(path), "hip_fifo_events": [], "cam_fifo_events": [],
           "queue_observations": [], "error_events": [], "decode_events": [],
           "limit": "CAM and HIP sample indices are not a common time axis. Queue headers are vendor encodings, not decoded PCIe packets. Unobserved/unknown bits require the explicit masks."}
    trailing = {0: 0, 1: 0}
    for sample, values in read_samples(path):
        time = {"sample": sample, "hip_cycle": vector(values, "|u_native_tx_observer|cycles", 64)}
        hip = "|rx_hdr_data_fifos_inst|pld_if_i_ff.rx_st_"
        hv, dv = scalar(values, hip + "hvalid_s0_o"), scalar(values, hip + "dvalid_s0_o")
        if hv == "1" or dv == "1":
            out["hip_fifo_events"].append({**time, "hvalid": hv, "dvalid": dv,
                "sop": scalar(values, hip + "sop_s0_o"), "eop": scalar(values, hip + "eop_s0_o"),
                "header": masked_vector(values, hip + "hdr_s0_o", 128),
                "data": masked_vector(values, hip + "data_s0_o", 256) if dv == "1" else None,
                "empty": masked_vector(values, hip + "empty_s0_o", 3)})
        cam = "|rx_core_fifos_logic[0].rx_core_fifos|cmb_rx_"
        sop = scalar(values, cam + "sop")
        dvalid = vector(values, cam + "data_dw_valid", 16)
        if sop == "1" or dvalid is not None and dvalid != 0:
            out["cam_fifo_events"].append({**time, "sop": sop,
                "eop": scalar(values, cam + "eop"), "data_dw_valid": dvalid,
                "header": masked_vector(values, cam + "hdr", 128),
                "data": masked_vector(values, cam + "data", 512) if dvalid else None})
        for index in (0, 1):
            prefetch = scalar(values, f"|gtihq1|load_prefetch{index}")
            if prefetch == "1":
                trailing[index] = 3
            if trailing[index]:
                out["queue_observations"].append({**time, "queue": index, "prefetch": prefetch,
                    "observation": "prefetch asserted" if prefetch == "1" else "following sample; validity unspecified",
                    "raw_header": masked_vector(values, f"|gtihq1|hq_hdrout{index}_i", 195)})
                trailing[index] -= 1
        error = "|error_intf_arbiter_inst|"
        if scalar(values, error + "err_valid") == "1":
            out["error_events"].append({**time, "raw_header": masked_vector(values, error + "err_hdr", 160),
                "raw_info": masked_vector(values, error + "err_info", 14)})
        read = scalar(values, "|pdecode1|p_slcfgrd1")
        write = scalar(values, "|pdecode1|p_slcfgwr1")
        if read == "1" or write == "1":
            out["decode_events"].append({**time, "read": read, "write": write,
                "tag": masked_vector(values, "|pdecode1|p_tag1", 10),
                "requester": masked_vector(values, "|pdecode1|p_reqid1", 16)})
    return out


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError("refusing to overwrite decoded evidence")
    result = decode(args.csv)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({k: len(v) for k, v in result.items() if isinstance(v, list)}))
