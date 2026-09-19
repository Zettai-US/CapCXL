#!/usr/bin/env python3
"""Decode recorder framing; preserve native headers without guessing byte order."""
import argparse
import json
from pathlib import Path

EVENTS = ["rx_header", "tx_header_ready_high", "tx_header_ready_low", "reset_change",
          "app_error_offered", "ip_aer_or_serr", "credit_update", "bridge_stage"]
TRIGGERS = ["app_error", "ip_uncorrectable_or_serr", "reset_falling",
            "tx_stall_1024_cycles", "manual_freeze", "capture_clock_lost",
            "cxl_reset_error", "native_rx_header"]
LEVELS = ["perst_n", "hdm_reset_n", "cxl_warm_rst_n", "cxl_cold_rst_n",
          "pll_lock", "sip_warm_rst_n", "reserved6", "reserved7"]


def names(value, labels):
    return [name for bit, name in enumerate(labels) if value & (1 << bit)]


def decode_application_header(dwords):
    """The bridge explicitly supplies low-DWORD-first application headers."""
    first, second, third, _ = dwords
    opcode = first >> 24
    result = {"opcode": f"{opcode:02x}", "length_dw": first & 0x3ff}
    tag_high = ((first >> 23) & 1) << 9 | ((first >> 19) & 1) << 8
    if opcode in (0x04, 0x05, 0x44, 0x45):
        result.update({"type": {4: "CfgRd0", 5: "CfgRd1", 0x44: "CfgWr0", 0x45: "CfgWr1"}[opcode],
                       "requester_id": f"{second >> 16:04x}",
                       "tag": tag_high | ((second >> 8) & 0xff),
                       "target_bus": third >> 24, "target_device": (third >> 19) & 31,
                       "target_function": (third >> 16) & 7,
                       "register_offset": f"{third & 0xffc:03x}"})
    elif opcode in (0x0a, 0x4a):
        result.update({"type": "CplD" if opcode == 0x4a else "Cpl",
                       "completer_id": f"{second >> 16:04x}",
                       "requester_id": f"{third >> 16:04x}",
                       "tag": tag_high | ((third >> 8) & 0xff),
                       "completion_status": (second >> 13) & 7,
                       "byte_count": second & 0xfff})
    else:
        result["type"] = "other"
    return result


def decode_record(slot, words):
    if len(words) != 64:
        raise ValueError("Each record must contain exactly 64 words")
    result = {"slot": slot, "capture_cycle": words[0] | (words[1] << 32),
              "events": names(words[2] & 255, EVENTS),
              "triggers": names((words[2] >> 8) & 255, TRIGGERS),
              "reset_levels_high": names(words[3] & words[53], LEVELS),
              "reset_levels_observable": names(words[53], LEVELS),
              "tx_ready": bool(words[4] & (1 << 24)),
              "rx": [], "tx": [], "raw_words": [f"{word:08x}" for word in words]}
    for direction, start, control in [("rx", 6, words[4]), ("tx", 22, words[5])]:
        for lane in range(4):
            if control & (1 << lane):
                header = words[start + lane*4:start + lane*4 + 4]
                item = {"lane": lane, "header_native_hex": "".join(f"{w:08x}" for w in reversed(header)),
                        "sop": bool(control & (1 << (lane+4))),
                        "eop": bool(control & (1 << (lane+8))),
                        "data_valid": bool(control & (1 << (lane+12)))}
                if direction == "tx":
                    item["ready_high_at_offer"] = result["tx_ready"]
                    # Both completion inputs explicitly reverse DWORDs before the TX FIFO.
                    completion = decode_application_header(list(reversed(header)))
                    if completion["type"] in ("Cpl", "CplD"):
                        item["application_completion"] = completion
                        item["header_layout_source"] = "capcxl_cxl_io_bridge completion DWORD reversal"
                else:
                    item["bar"] = (words[38] >> (lane*3)) & 7
                    item["pf"] = (words[38] >> (12+lane*3)) & 7
                result[direction].append(item)
    result["app_error"] = {"offered": bool(words[5] & (1 << 20)),
                           "ready": bool(words[5] & (1 << 21)),
                           "header": f"{words[39]:08x}", "info": words[40] & 0x3fff,
                           "function": (words[40] >> 14) & 7}
    result["ip_aer"] = {"flags": f"{words[41]:08x}", "metadata": f"{words[42]:08x}",
                        "header_native_hex": "".join(f"{w:08x}" for w in reversed(words[43:46]))}
    result["credits_raw"] = {"tx_header": f"{words[46]:08x}", "tx_data": f"{words[47]:08x}",
                             "rx_header": f"{words[48]:08x}", "rx_data": f"{words[49]:08x}"}
    result["tx_stall_cycles"] = (words[51] >> 4) & 0xffff
    flags = words[54]
    bridge_names = ["merged_rx_header", "merged_rx_data", "rx_passthrough",
                    "ur_request_valid", "ur_request_ready", "ur_generated",
                    "pio_credit_ready", "pio_request_valid", "pio_request_ready",
                    "pio_generated", "posted_fifo_empty", "posted_fifo_almost_full",
                    "nonposted_fifo_almost_full", "bridge_reset_released",
                    "ur_header_credit_threshold", "pio_data_credit_threshold"]
    result["bridge"] = {"flags_high": names(flags & 0xffff, bridge_names),
                        "completion_header_credits": (flags >> 16) & 0x1fff,
                        "ur_and_pio_simultaneous": bool(flags & (1 << 29)),
                        "ca_request_valid": bool(flags & (1 << 30)),
                        "tx_ready": bool(flags & (1 << 31)),
                        "merged_rx_header_low_dword_first": [f"{w:08x}" for w in words[55:59]],
                        "generated_header_low_dword_first": [f"{w:08x}" for w in words[59:63]],
                        "merged_rx_count_mod65536": words[63] & 0xffff,
                        "generated_completion_cycles_mod65536": words[63] >> 16}
    if flags & 1:
        result["bridge"]["merged_request"] = decode_application_header(words[55:59])
    if flags & ((1 << 5) | (1 << 9)):
        result["bridge"]["generated_completion"] = decode_application_header(words[59:63])
    return result


def decode(text):
    metadata, records = {}, []
    for line in text.splitlines():
        fields = line.split()
        if not fields or fields[0].startswith("#"):
            continue
        if fields[0] == "M" and len(fields) == 3:
            metadata[int(fields[1], 16)] = int(fields[2], 16)
        elif fields[0] == "R":
            records.append(decode_record(int(fields[1]), [int(w, 16) for w in fields[2:]]))
        else:
            raise ValueError(f"Malformed trace line: {line}")
    layout_version = metadata.get(0x10001)
    if metadata.get(0x10000) != 0x43545243 or layout_version not in (1, 2):
        raise ValueError("Signature or version mismatch")
    snapshot_status = metadata.get(0x10019, 0)
    if layout_version >= 2 and not snapshot_status & 8:
        raise ValueError("Configuration AVMM snapshot is not coherent")
    status = metadata.get(0x10004, 0)
    if not status & 5:
        raise ValueError("Neither frozen nor clock-lost: live dump is not coherent")
    if metadata.get(0x10002) != 64 or metadata.get(0x10003) != 256:
        raise ValueError("Unsupported geometry")
    count = metadata.get(0x10006)
    pointer = metadata.get(0x10005)
    if count is None or not 0 <= count <= 256 or pointer is None or not 0 <= pointer < 256:
        raise ValueError("Invalid ring metadata")
    if len(records) != count:
        raise ValueError("Record count does not match metadata")
    expected = [((pointer-count+i) % 256) for i in range(count)]
    if [r["slot"] for r in records] != expected:
        raise ValueError("Records are not in ring chronological order")
    if any(b["capture_cycle"] <= a["capture_cycle"] for a, b in zip(records, records[1:])):
        raise ValueError("Capture timestamps are not increasing")
    config_avmm = {}
    for pf, base in (("pf0", 0x10011), ("pf1", 0x10015)):
        if all(base + i in metadata for i in range(4)):
            last_read, reads, responses, last_write = [metadata[base + i] for i in range(4)]
            config_avmm[pf] = {"accepted_reads_mod2_32": reads,
                               "read_response_beats_mod2_32": responses,
                               "origin": "configuration POR; independent of recorder arm/interface reset"}
            for name, value in (("last_read", last_read), ("last_write", last_write)):
                config_avmm[pf][name] = {"seen": bool(value >> 31),
                                        "address": f"{value & 0x3fffff:06x}",
                                        "byteenable": f"{(value >> 22) & 255:02x}"}
    return {"layout_version": layout_version, "frozen": bool(status & 1),
            "config_avmm": config_avmm,
            "config_avmm_snapshot": {
                "coherent": layout_version == 1 or bool(snapshot_status & 8),
                "status_raw": f"{snapshot_status:08x}",
            },
            "capture_clock_lost": bool(status & 4),
            "first_reset_fall_ref_cycle": metadata.get(0x10008, 0) | (metadata.get(0x10009, 0) << 32),
            "reset_falling_seen": names(metadata.get(0x1000a, 0), LEVELS),
            "clock_lost_ref_cycle": metadata.get(0x1000c, 0) | (metadata.get(0x1000d, 0) << 32),
            "visibility": "application CXL.io only; hard-IP-internal packets may not be visible",
            "metadata_raw": {f"{k:08x}": f"{v:08x}" for k, v in metadata.items()}, "records": records}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("input", type=Path)
    parser.add_argument("-o", "--output", type=Path)
    args = parser.parse_args()
    rendered = json.dumps(decode(args.input.read_text()), indent=2) + "\n"
    if args.output:
        args.output.write_text(rendered)
    else:
        print(rendered, end="")


if __name__ == "__main__":
    main()
