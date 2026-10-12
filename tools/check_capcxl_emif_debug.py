#!/usr/bin/env python3
"""Check the exported vendor DDR debug reset contract against its actual wiring.

The generated calibration wrapper calls its *active-high* outer port
cal_debug_reset_n_reset. Derive polarity from SOPC metadata, not the name.
This is a source integration check, not a timing or calibration result.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET


def check(root):
    ip = root/'rtl/mc_top/emif_ip/emif_cal_two_ch.ip'
    meta = root/'rtl/mc_top/emif_ip/emif_cal_two_ch/emif_cal_two_ch.sopcinfo'
    rtl = root/'rtl/mc_top/mc_emif_avmm.sv'
    ns = {'x': 'http://www.accellera.org/XMLSchema/IPXACT/1685-2014'}
    setting = ET.parse(ip).findall(".//x:parameter[@parameterId='DIAG_EXPORT_SEQ_AVALON_SLAVE']/x:value", ns)
    assert len(setting) == 1, 'Calibration debug parameter missing or ambiguous'
    enabled = setting[0].text == 'CAL_DEBUG_EXPORT_MODE_JTAG'
    report = dict(debug_enabled=enabled, passed=True,
                  source_sha256={str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
                                 for p in (ip, meta, rtl)},
                  scope='Source wiring and generated interface polarity only; no hardware or timing claim')
    if not enabled:
        return report
    ports = [p for p in ET.parse(meta).findall('.//port')
             if p.findtext('name') == 'cal_debug_reset_n_reset']
    roles = {p.findtext('role') for p in ports}
    assert len(roles) == 1 and roles <= {'reset', 'reset_n'}, roles
    role = roles.pop()
    source = re.sub(r'//[^\n]*|/\*.*?\*/', '', rtl.read_text(), flags=re.S)
    matches = re.findall(r'\.cal_debug_reset_n_reset\s*\(([^()]*)\)', source)
    assert len(matches) == 1, 'Expected exactly one two-channel debug reset connection'
    actual = re.sub(r'\s+', '', matches[0])
    expected = ('~' if role == 'reset' else '') + 'emif_usr_reset_n[0]'
    clock = re.findall(r'\.cal_debug_clk_clk\s*\(([^()]*)\)', source)
    clock_ok = len(clock) == 1 and re.sub(r'\s+', '', clock[0]) == 'emif_usr_clk[0]'
    report.update(exported_reset_role=role, reset_expression=actual,
                  required_reset_expression=expected, first_channel_user_clock=clock_ok,
                  passed=actual == expected and clock_ok)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-root', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    result = check(args.source_root.resolve())
    args.output.write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps({k: v for k, v in result.items() if k != 'source_sha256'}, indent=2))
    raise SystemExit(0 if result['passed'] else 1)


if __name__ == '__main__':
    main()
