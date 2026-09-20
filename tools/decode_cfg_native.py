"""Decode native SignalTap RX/TX headers; absent captures never prove no TX."""
import argparse
import csv
from functools import lru_cache
import json
from pathlib import Path
import re


def decode_header(header):
    dw0, dw1, dw2 = [(header >> shift) & 0xffffffff for shift in (96, 64, 32)]
    fmt_type = dw0 >> 24
    ext_tag = ((dw0 >> 23) & 1) << 9 | ((dw0 >> 19) & 1) << 8
    out = {"raw": f"{header:032x}", "fmt_type": f"{fmt_type:02x}", "length_dw": dw0 & 0x3ff,
           "td": (dw0 >> 15) & 1, "ep": (dw0 >> 14) & 1}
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


@lru_cache(maxsize=128)
def vector_columns(names, suffix):
    columns = {}
    for node in names:
        match = re.search(re.escape(suffix) + r"\[(\d+)\]$", node)
        if match:
            bit = int(match[1])
            if bit in columns:
                raise ValueError("ambiguous vector suffix")
            columns[bit] = node
    return columns


def vector(values, suffix, width):
    columns = vector_columns(tuple(values), suffix)
    bits = {bit: values[node] for bit, node in columns.items()}
    if set(bits) != set(range(width)) or any(v not in ("0", "1") for v in bits.values()):
        return None
    return sum(int(v) << b for b, v in bits.items())


def masked_vector(values, suffix, width):
    """Return value and known mask without treating absent/X bits as zero."""
    columns = vector_columns(tuple(values), suffix)
    value = 0
    known = 0
    for bit, node in columns.items():
        if bit >= width:
            raise ValueError("vector bit outside declared width")
        sample = values[node]
        if sample in ("0", "1"):
            known |= 1 << bit
            value |= int(sample) << bit
    return value, known, sorted(columns)


def masked_hex(value, known, width):
    if width % 4:
        raise ValueError("masked hex width must be nibble aligned")
    return "".join(
        f"{(value >> bit) & 15:x}" if ((known >> bit) & 15) == 15 else "x"
        for bit in range(width - 4, -1, -4)
    )


def parser_layout(names):
    stages = []
    for node in names:
        match = re.search(r"\|cxl_io_rx_avst_parser_inst([0-3])\|rx_st_hvalid_(d|p|o|mrrip_o)$", node)
        multi = re.search(r"\|cxl_io_rx_multi_segment\|dup_rx_st_([0-3])_hvalid$", node)
        if not (match or multi):
            continue
        parent = node.rsplit("|", 1)[0] + "|"
        if match:
            segment, stage = match.groups()
            control = {field: parent + f"rx_st_{field}_{stage}" for field in
                       ("hvalid", "dvalid", "sop", "eop", "passthrough")}
            control.update({field: parent + field for field in ("parse_trg", "pass_through_trg", "rcrb_detected_o")})
            header = parent + f"rx_st_hdr_{stage}"
            data = parent + f"rx_st_data_{stage}"
            label = f"parser{segment}/{stage}"
        else:
            segment = multi[1]
            control = {field: parent + f"rx_st_{segment}_{field}_d" for field in
                       ("dvalid", "sop", "eop", "passthrough")}
            control["hvalid"] = node
            control.update({field: parent + field for field in ("next_cc_en", "temp_hvalid")})
            header = parent + f"dup_rx_st_{segment}_hdr"
            data = parent + f"rx_st_{segment}_data_d"
            label = f"multi{segment}"
        stages.append((label, node, header, data, control))
    return stages


def decode_capture(path):
    events, cycles_seen, unknown_headers = [], [], 0
    directions = set()
    stages, parser_events, rx_data_beats, ehp_boundary_events = None, [], [], []
    for sample, values in read_samples(path):
        if stages is None:
            stages = parser_layout(values)
        if not directions:
            if any(n.endswith("|u_native_tx_observer|control[0]") for n in values):
                directions.add("tx")
            if any(re.search(r"\|u_rnr_cxl_ehp_wrapper\|rx_st[0-3]_hvalid$", n) for n in values):
                directions.add("rx")
        cycle = vector(values, "|u_native_tx_observer|cycles", 64)
        if cycle is not None:
            cycles_seen.append(cycle)
        ehp_prefix = "|u_rnr_cxl_ehp_wrapper|o_rx_st_"
        ehp_valid = [value for name, value in values.items()
                     if name.endswith(ehp_prefix + "valid[0]")]
        if ehp_valid == ["1"]:
            data_value, data_known, data_observed = masked_vector(values, ehp_prefix + "data", 1024)
            boundary = {"sample": sample, "cycle": cycle, "valid": "1",
                        "data_masked_hex": masked_hex(data_value, data_known, 1024),
                        "data_known_mask_hex": f"{data_known:0256x}",
                        "data_observed_count": len(data_observed),
                        "data_unknown_bits": [bit for bit in range(1024)
                                              if not (data_known >> bit) & 1],
                        "full_data_known": data_known == (1 << 1024) - 1,
                        "sideband": {}}
            for name, width in (("sop", 2), ("eop", 2), ("sop_position", 4),
                                ("eop_position", 9), ("eop_DWposition", 6)):
                value, known, observed = masked_vector(values, ehp_prefix + name, width)
                boundary["sideband"][name] = {
                    "value": value, "known_mask": known, "observed_bits": observed,
                    "fully_known": known == (1 << width) - 1}
            ehp_boundary_events.append(boundary)
        for label, valid, header, data, controls in stages:
            data_valid = values.get(controls["dvalid"])
            if values[valid] != "1" and data_valid != "1":
                continue
            hdr = vector(values, header, 128)
            payload = vector(values, data, 256) if data_valid == "1" else None
            parser_events.append({"stage": label, "sample": sample, "cycle": cycle,
                "header_valid": values[valid], "data_valid": data_valid,
                "header_raw": f"{hdr:032x}" if hdr is not None else None,
                "full_header_known": hdr is not None,
                "data_raw": f"{payload:064x}" if payload is not None else None,
                "full_data_known": payload is not None,
                "controls": {field: values.get(node) for field, node in controls.items()}})
        for segment in range(4):
            prefix = f"|u_rnr_cxl_ehp_wrapper|rx_st{segment}_"
            active = [v for n, v in values.items() if n.endswith(prefix + "hvalid")]
            data_active = [v for n, v in values.items() if n.endswith(prefix + "dvalid")]
            if data_active == ["1"]:
                payload = vector(values, prefix + "data", 256)
                rx_data_beats.append({"segment": segment, "sample": sample, "cycle": cycle,
                    "header_valid": active[0] if len(active) == 1 else None,
                    "empty": vector(values, prefix + "empty", 3),
                    "data_raw": f"{payload:064x}" if payload is not None else None,
                    "full_data_known": payload is not None,
                    "control": {n.rsplit("|", 1)[-1]: v for n, v in values.items()
                                if n.endswith(tuple(prefix + x for x in ("dvalid", "sop", "eop")))}})
            if active == ["1"]:
                hdr = vector(values, prefix + "hdr", 128)
                if hdr is None:
                    unknown_headers += 1
                    continue
                fields = decode_header(hdr)
                fields.update(direction="rx", segment=segment, sample=sample, cycle=cycle)
                fields["control"] = {n.rsplit("|", 1)[-1]: v for n, v in values.items()
                                     if n.endswith(tuple(prefix + x for x in ("hvalid", "dvalid", "sop", "eop", "passthrough")))}
                payload = (vector(values, prefix + "data", 256)
                           if fields["control"].get(f"rx_st{segment}_dvalid") == "1" else None)
                fields["data_raw"] = f"{payload:064x}" if payload is not None else None
                fields["full_data_known"] = payload is not None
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
                    data = vector(values, "|u_native_tx_observer|data", 1024) if fields["dvalid"] else None
                    fields["data_raw"] = (f"{(data >> (segment * 256)) & ((1 << 256) - 1):064x}"
                                          if data is not None else None)
                    fields["full_data_known"] = data is not None
                    history = vector(values, "|u_native_tx_observer|ready_history", 32)
                    fields["ready_history"] = f"{history:08x}" if history is not None else None
                    events.append(fields)
    return {"file": str(path), "events": events, "unknown_active_headers": unknown_headers,
            "parser_events": parser_events, "rx_data_beats": rx_data_beats,
            "ehp_boundary_events": ehp_boundary_events,
            "directions_observable": sorted(directions),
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
