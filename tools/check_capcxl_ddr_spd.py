#!/usr/bin/env python3
"""Compare an IA-780i EMIF configuration with captured physical DDR4 SPD.

Reads files only. A pass covers SPD geometry and minimum timings; it does not
establish board signal integrity, calibration quality, timing closure, or data
correctness. Capture the two 256-byte pages before invoking this checker.
DDR4 field interpretation is cross-checked with upstream i2c-tools decode-dimms.
"""
import argparse
import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET


def crc16(data):
    crc = 0
    for byte in data:
        crc ^= byte << 8
        for _ in range(8):
            crc = ((crc << 1) ^ (0x1021 if crc & 0x8000 else 0)) & 0xffff
    return crc


def decode(data):
    if len(data) != 512:
        raise ValueError('DDR4 SPD requires exactly two 256-byte pages')
    if data[2] != 0x0c or data[3] & 15 != 3:
        raise ValueError('Expected DDR4 SO-DIMM SPD')
    if data[6] & 0x83 or data[12] & 0x40 or data[17] != 0:
        raise ValueError('Unsupported stacked/asymmetric package or time base')
    crcs = []
    for start in (0, 128):
        computed = crc16(data[start:start + 126])
        stored = int.from_bytes(data[start + 126:start + 128], 'little')
        if computed != stored:
            raise ValueError(f'SPD CRC mismatch for bytes {start}..{start + 125}')
        crcs.append(dict(start=start, computed=computed, stored=stored))

    def fine(index):
        return data[index] - (256 if data[index] & 128 else 0)

    def timing(coarse, offset=None):
        return (coarse * 125 + (fine(offset) if offset is not None else 0)) / 1000

    def word(index):
        return int.from_bytes(data[index:index + 2], 'little')

    width = 4 << (data[12] & 7)
    bus_width = 8 << (data[13] & 7)
    ranks = ((data[12] >> 3) & 7) + 1
    density_mbit = 256 << (data[4] & 15)
    base_cl = 23 if data[23] & 128 else 7
    cl_mask = int.from_bytes(data[20:24], 'little')
    return dict(
        sha256=hashlib.sha256(data).hexdigest(), crc=crcs,
        part_number=data[329:349].decode('ascii').strip(),
        module_manufacturer_hex=data[320:322].hex(),
        serial_hex=data[325:329].hex(),
        density_mbit=density_mbit, device_width=width, bus_width=bus_width,
        bus_extension_bits=data[13] & 0x18, ranks=ranks,
        capacity_bytes=density_mbit * 1024 * 1024 // 8 * (bus_width // width) * ranks,
        row_bits=((data[5] >> 3) & 7) + 12,
        column_bits=(data[5] & 7) + 9,
        bank_bits=((data[4] >> 4) & 3) + 2, bank_group_bits=data[4] >> 6,
        cas_latencies=[base_cl + i for i in range(30) if cl_mask & (1 << i)],
        timing_ns=dict(
            tCKmin=timing(data[18], 125), tCKmax=timing(data[19], 124),
            tAA=timing(data[24], 123), tRCD=timing(data[25], 122),
            tRP=timing(data[26], 121),
            tRAS=timing(((data[27] & 15) << 8) + data[28]),
            tRC=timing(((data[27] & 240) << 4) + data[29], 120),
            tRFC1=timing(word(30)), tRFC2=timing(word(32)), tRFC4=timing(word(34)),
            tFAW=timing(((data[36] & 15) << 8) + data[37]),
            tRRD_S=timing(data[38], 119), tRRD_L=timing(data[39], 118),
            tCCD_L=timing(data[40], 117),
            tWR=timing(((data[41] & 15) << 8) + data[42]),
            tWTR_S=timing(((data[43] & 15) << 8) + data[44]),
            tWTR_L=timing(((data[43] & 240) << 4) + data[45])))


def parameters(path):
    result = {}
    for node in ET.parse(path).iter():
        key = node.attrib.get('parameterId')
        if key:
            values = [c.text for c in node if c.tag.endswith('}value')]
            if len(values) == 1:
                result[key] = values[0]
    return result


def compare(spd, p):
    checks = []

    def check(name, actual, required, passed):
        checks.append(dict(name=name, actual=actual, required=required, passed=bool(passed)))

    for suffix, required in (
            ('FORMAT_ENUM', 'MEM_FORMAT_SODIMM'), ('ROW_ADDR_WIDTH', spd['row_bits']),
            ('COL_ADDR_WIDTH', spd['column_bits']), ('BANK_ADDR_WIDTH', spd['bank_bits']),
            ('BANK_GROUP_WIDTH', spd['bank_group_bits']), ('DQ_WIDTH', spd['bus_width']),
            ('DQ_PER_DQS', spd['device_width']), ('RANKS_PER_DIMM', spd['ranks']),
            ('NUM_OF_DIMMS', 1), ('CHIP_ID_WIDTH', 0),
            ('FINE_GRANULARITY_REFRESH', 'DDR4_FINE_REFRESH_FIXED_1X'),
            ('READ_DBI', 'false'), ('WRITE_DBI', 'false')):
        key = 'MEM_DDR4_' + suffix
        check(key, p[key], required, p[key] == str(required))
    check('non-ECC physical module', spd['bus_extension_bits'], 0, spd['bus_extension_bits'] == 0)
    check('ECC mode', p['CTRL_DDR4_ECC_EN'], 'false', p['CTRL_DDR4_ECC_EN'] == 'false')
    tck = 1000 / float(p['PHY_DDR4_MEM_CLK_FREQ_MHZ'])
    t = spd['timing_ns']
    check('tCK', tck, [t['tCKmin'], t['tCKmax']], t['tCKmin'] <= tck <= t['tCKmax'])
    cl = int(p['MEM_DDR4_TCL'])
    check('supported CL without DBI', cl, spd['cas_latencies'], cl in spd['cas_latencies'])
    check('CL time >= tAA', cl * tck, t['tAA'], cl * tck >= t['tAA'])
    for suffix, field in (('TRAS_NS', 'tRAS'), ('TRCD_NS', 'tRCD'), ('TRP_NS', 'tRP'),
                          ('TRFC_NS', 'tRFC1'), ('TFAW_NS', 'tFAW'), ('TWR_NS', 'tWR')):
        actual = float(p['MEM_DDR4_' + suffix])
        check(suffix, actual, t[field], actual >= t[field])
    trc = float(p['MEM_DDR4_TRAS_NS']) + float(p['MEM_DDR4_TRP_NS'])
    check('tRAS+tRP >= tRC', trc, t['tRC'], trc >= t['tRC'])
    for suffix, field, minimum_cycles in (
            ('TRRD_S_CYC', 'tRRD_S', 4), ('TRRD_L_CYC', 'tRRD_L', 4),
            ('TCCD_L_CYC', 'tCCD_L', 4), ('TWTR_S_CYC', 'tWTR_S', 2),
            ('TWTR_L_CYC', 'tWTR_L', 4)):
        cycles = int(p['MEM_DDR4_' + suffix])
        minimum = max(t[field], minimum_cycles * tck)
        check(suffix, cycles * tck, minimum, cycles * tck >= minimum - 1e-9)
    check('normal-temperature tREFI', float(p['MEM_DDR4_TREFI_US']), '<= 7.8 us',
          float(p['MEM_DDR4_TREFI_US']) <= 7.8)
    return checks


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--spd-dir', type=Path, required=True)
    parser.add_argument('--ip', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    p = parameters(args.ip)
    report = dict(scope='Physical SPD geometry and minimum timing parameters, DBI disabled',
                  ip=str(args.ip), ip_sha256=hashlib.sha256(args.ip.read_bytes()).hexdigest(),
                  channels=[], hardware_correctness_verified=False,
                  limitations=['Does not verify PCB signal integrity, calibration margins or post-fit timing.',
                               'Mode-register choices not encoded in SPD require separate vendor/device review.',
                               'Normal-temperature refresh assumes DRAM case temperature at most 85 C.'])
    for ch in range(2):
        data = b''.join((args.spd_dir / f'dimm{ch}-spd-page{page}.bin').read_bytes() for page in range(2))
        spd = decode(data)
        checks = compare(spd, p)
        report['channels'].append(dict(channel=ch, spd=spd, checks=checks,
                                       passed=all(c['passed'] for c in checks)))
    report['passed'] = all(c['passed'] for c in report['channels'])
    args.output.write_text(json.dumps(report, indent=2) + '\n')
    for ch in report['channels']:
        print('channel', ch['channel'], ch['spd']['part_number'], 'passed=', ch['passed'],
              'failures=', [c['name'] for c in ch['checks'] if not c['passed']])
    raise SystemExit(0 if report['passed'] else 1)


if __name__ == '__main__':
    main()
