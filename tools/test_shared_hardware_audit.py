#!/usr/bin/env python3
"""Reject damaged evidence; these tests never access hardware or emit measurements."""
import copy
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch

import audit_shared_hardware as audit

ROOT = Path(__file__).resolve().parents[1]/'results/hardware-20261015'
ACCEPTANCE = ROOT/'full-acceptance/result.json'


class EvidenceAudit(unittest.TestCase):
    def test_complete_hybrid_matrix_and_budget(self):
        result = audit.audit_hybrid(ROOT/'workloads/hybrid', ACCEPTANCE)
        self.assertEqual(result['cases'], 756)
        self.assertEqual(result['configurations'], 90)

    def test_hybrid_missing_dram_control_is_rejected(self):
        path = ROOT/'workloads/hybrid/measurements.json'
        read = audit.read
        rows = copy.deepcopy(read(path))
        victim = next(i for i, r in enumerate(rows) if not r['hardware'])
        rows.pop(victim)
        with patch.object(audit, 'read', side_effect=lambda p: rows if p == path else read(p)):
            with self.assertRaisesRegex(ValueError, 'Missing/duplicate hybrid'):
                audit.audit_hybrid(path.parent, ACCEPTANCE)

    def test_hybrid_mispaired_ratio_is_rejected(self):
        path = ROOT/'workloads/hybrid/measurements.json'
        read = audit.read
        rows = copy.deepcopy(read(path))
        rows[0]['slowdown_vs_matched_dram'] *= .5
        with patch.object(audit, 'read', side_effect=lambda p: rows if p == path else read(p)):
            with self.assertRaisesRegex(ValueError, 'Wrong paired slowdown'):
                audit.audit_hybrid(path.parent, ACCEPTANCE)

    def test_complete_tigon_matrix(self):
        self.assertEqual(audit.audit_tigon(ROOT/'workloads/tigon', ACCEPTANCE)['cases'], 112)

    def tamper_tigon(self, mutation, message):
        path = ROOT/'workloads/tigon/measurements.json'
        read = audit.read
        rows = copy.deepcopy(read(path))
        mutation(rows)
        with patch.object(audit, 'read', side_effect=lambda p: rows if p == path else read(p)):
            with self.assertRaisesRegex(ValueError, message):
                audit.audit_tigon(path.parent, ACCEPTANCE)

    def test_duplicate_run_does_not_fill_missing_cell(self):
        self.tamper_tigon(lambda r: r.__setitem__(1, copy.deepcopy(r[0])), 'Unmatched Tigon')

    def test_performance_row_must_match_raw_observation(self):
        self.tamper_tigon(lambda r: r[0].__setitem__('throughput', r[0]['throughput']*2), 'Wrong throughput')

    def test_metadata_row_must_match_raw_observation(self):
        self.tamper_tigon(lambda r: r[0]['storage'].__setitem__('heap_used_bytes', 0), 'raw accounting')

    def test_changed_raw_output_is_rejected(self):
        row = audit.read(ROOT/'workloads/tigon/measurements.json')[0]
        original = ROOT/'workloads/tigon'/row['name']
        before = audit.read(original/'before.json')
        with tempfile.TemporaryDirectory() as tmp:
            dest = Path(tmp)
            for name in audit.RAW:
                shutil.copy2(original/name, dest/name)
            (dest/'stdout').write_text((dest/'stdout').read_text()+'tampered\n')
            with self.assertRaisesRegex(ValueError, 'Changed raw evidence'):
                audit.guard(dest, row, row['backend'], audit.read(ACCEPTANCE), before['executable_sha256'])

    def test_wrong_ceu_scope_is_rejected(self):
        row = audit.read(ROOT/'workloads/tigon/measurements.json')[0]
        folder = ROOT/'workloads/tigon'/row['name']
        read = audit.read
        before = copy.deepcopy(read(folder/'before.json'))
        before['ceu']['scope'] = 'invalid'
        with patch.object(audit, 'read', side_effect=lambda p: before if p == folder/'before.json' else read(p)):
            with self.assertRaisesRegex(ValueError, 'Wrong CEU state'):
                audit.guard(folder, row, row['backend'], read(ACCEPTANCE), before['executable_sha256'])


if __name__ == '__main__':
    unittest.main()
