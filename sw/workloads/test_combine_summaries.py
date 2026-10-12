"""Synthetic evidence only: verify joins cannot detach results from raw inputs."""
import contextlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from summarize_suite import summarize
import test_summarize_suite


class CombinedEvidenceTest(unittest.TestCase):
    def setUp(self):
        self.output = tempfile.TemporaryDirectory()
        self.addCleanup(self.output.cleanup)
        self.fixtures = []
        for size in (64, 128):
            fixture = test_summarize_suite.EvidenceAuditTest()
            fixture.setUp()
            self.addCleanup(fixture.tearDown)
            self.fixtures.append(fixture)
            for row in fixture.rows:
                row['bytes'] = size
            for backend in ('dax', 'dram'):
                fixture.write(fixture.root/(backend+'-fixture')/'rows.json',
                              [r for r in fixture.rows if r['backend'] == backend])
            fixture.flush_rows()
            with contextlib.redirect_stdout(io.StringIO()):
                summarize(fixture.root, fixture.root.parent/'report')

    def combine(self, fixtures=None):
        fixtures = fixtures or self.fixtures
        return subprocess.run([sys.executable, str(Path(__file__).with_name('combine_summaries.py')),
            '--summaries', *[str(f.root.parent/'report/summary.json') for f in fixtures],
            '--measurements', *[str(f.root/'measurements.jsonl') for f in fixtures],
            '--output', str(Path(self.output.name)/'combined')], capture_output=True, text=True)

    def test_disjoint_audited_configurations(self):
        result = self.combine()
        self.assertEqual(result.returncode, 0, result.stderr)
        summary = json.loads((Path(self.output.name)/'combined/summary.json').read_text())
        self.assertEqual((summary['cases'], summary['samples'], summary['configurations']), (4, 56, 2))
        self.assertEqual(len(summary['source_reports']), 2)

    def test_changed_raw_measurements_rejected(self):
        fixture = self.fixtures[1]
        fixture.rows[0]['ns'] += 1
        fixture.flush_rows()
        result = self.combine()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Raw evidence does not match audited summary', result.stderr)

    def test_duplicate_configuration_rejected(self):
        result = self.combine([self.fixtures[0], self.fixtures[0]])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Overlapping configurations', result.stderr)


if __name__ == '__main__':
    unittest.main()
