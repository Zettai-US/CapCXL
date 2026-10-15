#!/usr/bin/env python3
"""Run compact/reserved layouts, rights oracles and independent byte accounting."""
import json
import os
from pathlib import Path
import resource
import signal
import subprocess
import tempfile
import unittest
from plan_shared_capacity import layout, maximum

SOURCE = Path(__file__).with_name('hybrid_shared.cpp')


def no_core():
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))


class CapacityTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory(prefix='capcxl-capacity-')
        cls.bins = {}
        for payload in (1024, 4096, 16384):
            binary = Path(cls.tmp.name)/str(payload)
            subprocess.run(['g++','-std=c++14','-O2','-Wall','-Wextra','-Werror','-pthread',
                f'-DCAPCXL_PAYLOAD_BYTES={payload}',str(SOURCE),'-o',str(binary)],check=True)
            cls.bins[payload] = binary

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_actual_mappings_match_accounting(self):
        for payload in self.bins:
            for percent in (0, 7, 50):
                for compact in (False, True):
                    for processes in (2, 4):
                        with self.subTest(payload=payload,percent=percent,compact=compact,processes=processes):
                            # Large enough for even a 7% budget to fit scratch.
                            objects = 8192
                            args = [str(self.bins[payload]),'--objects',str(objects),
                                '--operations','2000','--processes',str(processes),
                                '--placement','tier','--dram-percent',str(percent),
                                '--canonical-layout','compact' if compact else 'reserved',
                                '--hot-percent','90','--read-percent','50']
                            row = json.loads(subprocess.check_output(args,text=True,timeout=30))
                            expected = layout(objects,payload,percent,processes,compact,4096)
                            for key,value in expected.items():
                                if key in row:
                                    self.assertEqual(value,row[key],key)
                            self.assertTrue(row['passed'] and row['cross_process_oracle'] and row['independent_mappings'])
                            self.assertEqual(row['version_sum'],row['writes'])

    def test_maximum_and_next_object(self):
        for payload in self.bins:
            for percent in (0, 7, 12, 25, 50):
                for compact in (False, True):
                    row = maximum(2**32,payload,percent,4,compact)
                    self.assertLessEqual(row['canonical_mapped_bytes'],2**32)
                    next_row = layout(row['objects']+1,payload,percent,4,compact)
                    self.assertGreater(next_row['canonical_mapped_bytes'],2**32)
                    self.assertEqual(row['total_reserved_bytes']-row['logical_payload_bytes'],row['capacity_overhead_bytes'])
                    if percent:
                        self.assertLessEqual(row['aggregate_dram_bytes'],row['dram_budget_bytes'])

    def test_compact_private_copies_rejected(self):
        result = subprocess.run([str(self.bins[1024]),'--canonical-layout','compact',
            '--placement','cache'],capture_output=True,preexec_fn=no_core)
        self.assertEqual(result.returncode,-signal.SIGABRT)
        self.assertIn(b'compact layout requires authoritative shared tier',result.stderr)

    def test_stale_copy_mutation_detected(self):
        binary = Path(self.tmp.name)/'stale-mutant'
        subprocess.run(['g++','-std=c++14','-O2','-pthread','-DCAPCXL_TEST_STALE_VERSION',
            str(SOURCE),'-o',str(binary)],check=True)
        proc = subprocess.Popen([str(binary),'--objects','8192','--operations','1',
            '--dram-percent','50'],stdout=subprocess.PIPE,stderr=subprocess.PIPE,
            start_new_session=True,preexec_fn=no_core)
        # A rejected child leaves peers at a barrier. Kill the process group
        # after capturing the diagnostic; timeout itself is not a passing oracle.
        try:
            _,stderr = proc.communicate(timeout=3)
        except subprocess.TimeoutExpired:
            os.killpg(proc.pid,signal.SIGKILL)
            _,stderr = proc.communicate()
        self.assertIn(b'stale or torn payload',stderr)
        self.assertNotEqual(proc.returncode,0)


if __name__ == '__main__':
    unittest.main()
