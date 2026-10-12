"""Reject misleading performance/accounting records before comparison."""

import unittest
import hashlib
import json
from pathlib import Path
import tempfile
from unittest.mock import patch

from bench_capcxl_stream import validate_row
from compare_capcxl_streams import compare


class StreamAccountingTests(unittest.TestCase):
    def setUp(self):
        self.row = dict(direction="read", count_per_direction=2, offered_qd=4,
                        mc_frontend=1, backend_delay_cycles=4, read_bytes=128, write_bytes=0,
                        duration_ns=86.0, aggregate_gb_s=128 / 86, clock_ns=4.0,
                        max_accepted_total=1, measured_cycles=22, idle_cycles=2,
                        authorization_cycles=8, forward_cycles=2, backend_wait_cycles=8,
                        response_stall_cycles=0, completion_cycles=2, retire_admit_cycles=1)

    def check(self, row):
        validate_row(row, "read", 2, 4, True, 4)

    def test_valid_accounting(self):
        self.check(self.row)

    def test_corrupt_accounting_is_rejected(self):
        for key, value in (("duration_ns", 0), ("duration_ns", float("nan")),
                           ("aggregate_gb_s", float("nan")), ("aggregate_gb_s", 42),
                           ("read_bytes", 64), ("backend_delay_cycles", 0),
                           ("max_accepted_total", 2), ("backend_wait_cycles", 7),
                           ("retire_admit_cycles", 3), ("clock_ns", 8),
                           ("completion_cycles", 1), ("idle_cycles", -1)):
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                self.check(dict(self.row, **{key: value}))

    def test_saved_evidence_detects_log_and_source_tampering(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "rtl/capcxl_sat_interceptor.sv"
            source.parent.mkdir()
            source.write_text("optimized test fixture")
            sha = hashlib.sha256(source.read_bytes()).hexdigest()
            row = dict(self.row, variant="board_frontend", mode=1, backpressure=0, log="run.log")
            for direction in ("read", "write"):
                for suffix in ("_latency_mean_ns", "_latency_p99_ns", "_present_to_response_max_ns"):
                    row[direction + suffix] = 40 if direction == "read" else 0
            for name in ("before", "after"):
                directory = root / name
                directory.mkdir()
                measured = dict(row)
                if name == "before":
                    measured.update(measured_cycles=23, idle_cycles=3, retire_admit_cycles=0,
                                    duration_ns=90.0, aggregate_gb_s=128 / 90)
                observed = {k: v for k, v in measured.items() if k not in ("variant", "log")}
                (directory / "run.log").write_text("STREAM_RESULT " + json.dumps(observed) +
                    "\nSTREAM_WAIT {}\nSTREAM_CYCLES {}\nSTREAM_PASS: checked\n")
                (directory / "streams.json").write_text(json.dumps({
                    "configurations": [{"name": "board_frontend", "source_sha256": {
                        "rtl/capcxl_sat_interceptor.sv": sha if name == "after" else "old"}}],
                    "measurements": [measured]}))
            with patch("compare_capcxl_streams.ROOT", root):
                result = compare(root / "before", root / "after")
                self.assertEqual(result["matched_profiles"], 1)
                self.assertEqual(result["throughput_regressions"], 0)
                log = root / "after/run.log"
                saved = log.read_text()
                log.write_text(saved + "STREAM_PASS: duplicated\n")
                with self.assertRaisesRegex(ValueError, "data check"):
                    compare(root / "before", root / "after")
                log.write_text(saved.replace('"read_latency_mean_ns": 40', '"read_latency_mean_ns": 41'))
                with self.assertRaisesRegex(ValueError, "disagrees"):
                    compare(root / "before", root / "after")
                log.write_text(saved)
                source.write_text("new untested source")
                with self.assertRaisesRegex(ValueError, "stale source"):
                    compare(root / "before", root / "after")


if __name__ == "__main__":
    unittest.main()
