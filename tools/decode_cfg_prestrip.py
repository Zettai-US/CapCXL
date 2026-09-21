"""Extract raw pre-strip AIB-to-EHP beats with explicit known-bit masks."""
import argparse
import json
from pathlib import Path

from decode_cfg_native import read_samples, vector_columns


PREFIX = "|u_rnr_full_aib2ehp|pend_sopeop_ff."
VECTORS = {
    "st_data": 512, "st_bar": 3, "st_eop_dwposition": 2,
    "st_eop_p_dwposition": 2, "st_eop_p_position": 2,
    "st_eop_position": 2, "st_passthrough": 1, "st_pfnum": 3,
    "st_prefix": 32, "st_prefix_valid": 1, "st_pt_parity": 1,
    "st_sop_position": 2,
}
SCALARS = ("st_begin", "st_end", "st_eop", "st_eop_p", "st_sop")


def extract(values, suffix, width):
    cols = vector_columns(tuple(values), PREFIX + suffix)
    if set(cols) != set(range(width)):
        raise ValueError(f"incomplete {suffix} coverage: {len(cols)}/{width}")
    known = sum(1 << bit for bit, name in cols.items() if values[name] in {"0", "1"})
    value = sum(int(values[name]) << bit for bit, name in cols.items()
                if values[name] in {"0", "1"})
    digits = (width + 3) // 4
    return {"value": f"{value:0{digits}x}", "known": f"{known:0{digits}x}"}


def extract_scalars(values):
    result = {}
    for name in SCALARS:
        hits = [value for node, value in values.items() if node.endswith(PREFIX + name)]
        if len(hits) != 1:
            raise ValueError(f"missing or ambiguous pre-strip {name}")
        result[name] = hits[0]
    return result


def decode(path, before=3, after=6):
    samples = list(read_samples(path))
    if not samples:
        raise ValueError("empty acquisition")
    # Validate complete column topology before looking at event values.
    for name, width in VECTORS.items():
        extract(samples[0][1], name, width)
    events = [index for index, (_, row) in enumerate(samples)
              if extract_scalars(row)["st_sop"] == "1"
              or extract_scalars(row)["st_eop"] == "1"]
    native = [index for index, (_, row) in enumerate(samples)
              if any(node.endswith("|u_rnr_cxl_ehp_wrapper|rx_st0_hvalid") and value == "1"
                     for node, value in row.items())]
    selected = sorted({idx for event in set(events + native) for idx in range(
        max(0, event - before), min(len(samples), event + after + 1))})
    records = []
    for index in selected:
        sample, values = samples[index]
        scalars = extract_scalars(values)
        vectors = {name: extract(values, name, width) for name, width in VECTORS.items()}
        raw = vectors["st_data"]
        data, mask = int(raw["value"], 16), int(raw["known"], 16)
        dwords = [{"lane": lane, "raw": f"{(data >> (32 * lane)) & 0xffffffff:08x}",
                   "known": f"{(mask >> (32 * lane)) & 0xffffffff:08x}"}
                  for lane in range(16)]
        records.append({"index": index, "time": sample, "scalars": scalars,
                        "vectors": vectors, "dwords_lsb_first": dwords})
    return {"file": str(path), "samples": len(samples), "event_indices": events,
            "native_rx0_indices": native,
            "rows": records,
            "limits": ["Only raw fitted register values are reported; TLP alignment and byte order are not assumed.",
                       "No DWORD is labeled ECRC without independent per-request validation.",
                       "No matched TX completion or host receipt is inferred from RX capture."]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError("refusing to overwrite decoded evidence")
    args.output.write_text(json.dumps(decode(args.csv), indent=2) + "\n")
