"""Synthetic calculation/audit fixtures; these are never hardware measurements."""
import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path
from summarize_suite import summarize


class EvidenceAuditTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)/'synthetic'
        self.root.mkdir()
        self.rows, cases = [], []
        for backend, scale in [('dram', 1), ('dax', 4)]:
            name = backend+'-fixture'
            command = ['/synthetic/pgas-bench', 'fixture.conf']
            cases.append(dict(name=name, family='pgas', backend=backend, cmd=command))
            path = self.root/name
            path.mkdir()
            rows = [dict(family='libpgas', operation='get', bytes=64, operations=1,
                         rep=rep, app_check=mode, ns=100*scale*(mode+1),
                         checksum=17, verified=True, backend=backend, case=name)
                    for rep in range(7) for mode in (0, 1)]
            self.rows.extend(rows)
            self.write(path/'rows.json', rows)
            policy = dict(state='ready', sat_live=1, pointer_tags=False)
            self.write(path/'before.json', dict(ceu=policy, backend=backend,
                command=['numactl', '--physcpubind=2', '--membind=0', *command],
                boot='synthetic-boot', image={'rbf_sha256': 'synthetic-image'},
                executable_sha256='synthetic-binary', aer={'synthetic-aer': '0'}))
            self.write(path/'result.json', dict(passed=True, exit_code=0,
                aer_unchanged=True, boot_unchanged=True, ceu=policy, seconds=1))
        self.write(self.root/'manifest.json', dict(reps=7, cases=cases,
            hardware_switch=False, reboot=False,
            binary_sha256={'/synthetic/pgas-bench': 'synthetic-binary'}))
        self.write(self.root/'DONE.json', dict(passed=True, cases=2, measurements=28))
        self.write(self.root/'runtime-sha256.json', {})
        self.flush_rows()

    def write(self, path, data):
        path.write_text(json.dumps(data)+'\n')

    def flush_rows(self):
        (self.root/'measurements.jsonl').write_text(''.join(json.dumps(r)+'\n' for r in self.rows))

    def tearDown(self):
        self.temp.cleanup()

    def run_summary(self):
        output = self.root.parent/'report'
        with contextlib.redirect_stdout(io.StringIO()): summarize(self.root, output)
        return json.loads((output/'summary.json').read_text())

    def test_known_overhead_and_tier_ratios(self):
        result = self.run_summary()
        self.assertEqual(result['samples'], 28)
        for row in result['overhead']:
            self.assertEqual(row['overhead_pct'], 100)
            self.assertEqual(row['ci95_low_pct'], 100)
            self.assertEqual(row['ci95_high_pct'], 100)
        for row in result['memory_tier']:
            self.assertEqual(row['dax_over_dram'], 4)

    def test_duplicate_replacing_a_missing_mode_is_rejected(self):
        self.rows[1] = dict(self.rows[0])
        self.flush_rows()
        with self.assertRaises(AssertionError): self.run_summary()

    def test_a_changed_boot_is_rejected_even_when_jobs_pass(self):
        path = self.root/'dax-fixture/before.json'
        value = json.loads(path.read_text()); value['boot'] = 'another-boot'
        self.write(path, value)
        with self.assertRaises(AssertionError): self.run_summary()

    def test_different_executable_is_rejected(self):
        path = self.root/'dram-fixture/before.json'
        value = json.loads(path.read_text()); value['executable_sha256'] = 'different'
        self.write(path, value)
        with self.assertRaises(AssertionError): self.run_summary()


if __name__ == '__main__': unittest.main()
