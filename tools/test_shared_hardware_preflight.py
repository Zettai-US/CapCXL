#!/usr/bin/env python3
"""Device-free checks for identity gating and destructive experiment planning."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from probe_capcxl_hardware import snapshot

ROOT = Path(__file__).resolve().parents[1]


class PreflightTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

    def write(self, name, data):
        p = self.root/name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(data)
        return p

    def identity(self, native):
        for fn in (0, 1):
            base = f'sys/bus/pci/devices/0000:3b:00.{fn}'
            for key, value in dict(vendor='0x8086', device='0x0ddb',
                    revision='0x03' if native else '0x02',
                    **{'class': '0x050210' if native and fn == 0 else '0x120000'}).items():
                self.write(base+'/'+key, value)
            (self.root/base/'driver').symlink_to(self.root/'drivers'/('capcxl_memory' if native else 'ia780i_eth'))

    def test_foreign_image_never_reads_ceu(self):
        self.identity(False)
        original = Path.read_text
        def forbid(p, *args, **kwargs):
            if p.name == 'ceu_check':
                self.fail('CEU attribute accessed on the NIC image')
            return original(p, *args, **kwargs)
        with patch.object(Path, 'read_text', forbid):
            report = snapshot(self.root)
        self.assertFalse(report['identity_ready'])
        self.assertIsNone(report['ceu'])

    def test_ready_identity_is_not_acceptance(self):
        self.identity(True)
        self.write('sys/bus/pci/devices/0000:3b:00.0/ceu_check', json.dumps(dict(
            state='ready', scope='context_range', hpa=0x4080000000, bytes=2**32, sat_live=1)))
        base = 'sys/bus/dax/devices/dax0.0'
        for key, value in dict(size=str(2**32), resource='0x4080000000',
                               align=str(2**21), memmap_on_memory='0').items():
            self.write(base+'/'+key, value)
        (self.root/base/'driver').symlink_to(self.root/'drivers/device_dax')
        report = snapshot(self.root)
        self.assertTrue(report['identity_ready'])
        self.assertFalse(report['hardware_payload_tested'])
        self.assertFalse(report['current_image_attested'])
        self.write(base+'/size', str(2**33))
        self.assertFalse(snapshot(self.root)['identity_ready'])

    def runner(self, script, extra):
        binary = self.write('not-an-executable', 'plan hashing only')
        return subprocess.run([sys.executable, str(ROOT/'sw/workloads'/script),
            '--binary', str(binary), '--output', str(self.root/'output'), *extra],
            capture_output=True, text=True, timeout=10)

    def test_hybrid_plan_has_all_controls_and_no_results(self):
        r = self.runner('run_shared_hardware.py', ['--plan-only'])
        self.assertEqual(r.returncode, 0, r.stderr)
        m = json.loads((self.root/'output/manifest.json').read_text())
        self.assertEqual(len(m['groups'])*len(m['modes']), 756)
        self.assertEqual(m['modes'][0], ['dram', 'cache', 0])
        self.assertFalse((self.root/'output/DONE.json').exists())

    def test_bad_dax_alignment_rejected_before_execution(self):
        r = self.runner('run_shared_hardware.py', ['--objects', '131073', '--plan-only'])
        self.assertNotEqual(r.returncode, 0)
        self.assertIn('alignment', r.stderr)
        self.assertFalse((self.root/'output').exists())

    def test_tigon_plan_is_complete_factorial(self):
        r = self.runner('run_shared_tigon_hardware.py', ['--plan-only'])
        self.assertEqual(r.returncode, 0, r.stderr)
        m = json.loads((self.root/'output/manifest.json').read_text())
        self.assertEqual(len(m['cases']), 112)
        self.assertEqual(len({c['name'] for c in m['cases']}), 112)
        for rep in range(7):
            self.assertEqual(len([c for c in m['cases'] if c['rep'] == rep]), 16)
        self.assertFalse((self.root/'output/DONE.json').exists())

    def test_stale_boot_rejected_without_running_binary(self):
        acceptance = self.write('old.json', json.dumps(dict(passed=True, image=dict(boot_id='stale'))))
        for script in ('run_shared_hardware.py', 'run_shared_tigon_hardware.py'):
            with self.subTest(script=script):
                out = self.root/'output'
                if out.exists():
                    out.rmdir()
                r = self.runner(script, ['--native-acceptance', str(acceptance)])
                self.assertNotEqual(r.returncode, 0)
                self.assertIn('Same-boot native acceptance required', r.stderr)
                self.assertFalse((out/'DONE.json').exists())


if __name__ == '__main__':
    unittest.main()
