"""Decode native SignalTap RX/TX headers; absent captures never prove no TX."""
import argparse
import csv
import json
from pathlib import Path
import re


def decode_header(header):
    dw0, dw1, dw2 = [(header >> shift) & 0xffffffff for shift in (96, 64, 32)]
    fmt_type = dw0 >> 24
    ext_tag = ((dw0 >> 23) & 1) << 9 | ((dw0 >> 19) & 1) << 8
    out = {"raw": f"{header:032x}", "fmt_type": f"{fmt_type:02x}", "length_dw": dw0 & 0x3ff}
    if fmt_type in (0x04, 0x44):
        bus, dev, fn = dw2 >> 24, (dw2 >> 19) & 31, (dw2 >> 16) & 7
        out.update(kind="CfgWr0" if fmt_type == 0x44 else "CfgRd0",
                   bdf=f"{bus:02x}:{dev:02x}.{fn}", offset=dw2 & 0xffc,
                   requester=dw1 >> 16, tag=ext_tag | ((dw1 >> 8) & 0xff),
                   first_be=dw1 & 15, last_be=(dw1 >> 4) & 15)
    elif fmt_type in (0x0a, 0x4a):
        out.update(kind="CplD" if fmt_type == 0x4a else "Cpl",
                   completer=dw1 >> 16, status=(dw1 >> 13) & 7,
                   byte_count=dw1 & 0xfff, requester=dw2 >> 16,
                   tag=ext_tag | ((dw2 >> 8) & 0xff), lower_address=dw2 & 127)
    else:
        out["kind"] = "other"
    return out


def read_samples(path):
    with path.open(newline="") as stream:
        rows = csv.reader(stream)
        for header in rows:
            if header and header[0].strip().startswith("time unit:"):
                break
        else:
            raise ValueError("missing SignalTap CSV header")
        names = [n.strip() for n in header]
        if len(set(n for n in names if n)) != len([n for n in names if n]):
            raise ValueError("duplicate CSV columns")
        for row in rows:
            if not row:
                continue
            if len(row) != len(names):
                raise ValueError("truncated SignalTap row")
            yield row[0].strip(), {n: v.strip() for n, v in zip(names[1:], row[1:]) if n}


def vector(values, suffix, width):
    bits = {}
    for node, val in values.items():
        match = re.search(re.escape(suffix) + r"\[(\d+)\]$", node)
        if match:
            bit = int(match[1])
            if bit in bits:
                raise ValueError("ambiguous vector suffix")
            bits[bit] = val
    if set(bits) != set(range(width)) or any(v not in ("0", "1") for v in bits.values()):
        return None
    return sum(int(v) << b for b, v in bits.items())


def decode_capture(path):
    events, cycles_seen, unknown_headers = [], [], 0
    for sample, values in read_samples(path):
        cycle = vector(values, "|u_native_tx_observer|cycles", 64)
        if cycle is not None:
            cycles_seen.append(cycle)
        for segment in range(4):
            prefix = f"|u_rnr_cxl_ehp_wrapper|rx_st{segment}_"
            active = [v for n, v in values.items() if n.endswith(prefix + "hvalid")]
            if active == ["1"]:
                hdr = vector(values, prefix + "hdr", 128)
                if hdr is None:
                    unknown_headers += 1
                    continue
                fields = decode_header(hdr)
                fields.update(direction="rx", segment=segment, sample=sample, cycle=cycle)
                fields["control"] = {n.rsplit("|", 1)[-1]: v for n, v in values.items()
                                     if n.endswith(tuple(prefix + x for x in ("hvalid", "dvalid", "sop", "eop", "passthrough")))}
                events.append(fields)
        control = vector(values, "|u_native_tx_observer|control", 32)
        if control is not None and control & 15:
            headers = vector(values, "|u_native_tx_observer|hdr", 512)
            if headers is None:
                unknown_headers += 1
                continue
            for segment in range(4):
                if (control >> segment) & 1:
                    fields = decode_header((headers >> (128 * segment)) & ((1 << 128) - 1))
                    fields.update(direction="tx", segment=segment, sample=sample, cycle=cycle,
                                  ready=(control >> 28) & 1, sop=(control >> (8 + segment)) & 1,
                                  eop=(control >> (12 + segment)) & 1, dvalid=(control >> (4 + segment)) & 1)
                    events.append(fields)
    return {"file": str(path), "events": events, "unknown_active_headers": unknown_headers,
            "cycle_min": min(cycles_seen) if cycles_seen else None,
            "cycle_max": max(cycles_seen) if cycles_seen else None,
            "limit": "Capture-window observation only; TX ready is not physical-wire or host-receipt proof."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError("refusing to overwrite decoded evidence")
    result = decode_capture(args.csv)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"events": len(result["events"]), "unknown_active_headers": result["unknown_active_headers"]}))
