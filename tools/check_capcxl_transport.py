#!/usr/bin/env python3
"""Replay host-extension contract tests and targeted security mutations offline."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / "sw/model/capcxl_transport.py"
TESTS = ROOT / "sw/model/test_capcxl_transport.py"
MUTATIONS = [
    ("ignore_full_key_on_cache_collision",
     " or entry[1].key != request.key", "",
     "test_endpoint_cache_collision_compares_complete_key"),
    ("bypass_permission_on_warm_data_hit",
     "def load(self, reference, size=8):\n        address = self.permission(reference, size, R)",
     "def load(self, reference, size=8):\n        address = self.translate(reference, size)",
     "test_unknown_key_cannot_read_warm_data"),
    ("complete_without_all_host_acks",
     'if self.phase != "FREEZE" or self.acks != set(self.members):',
     'if self.phase != "FREEZE":',
     "test_missing_ack_and_early_resume_do_not_complete_revocation"),
    ("reuse_retired_key", "if not 0 < key < 1 << 128 or key in self.issued:",
     "if not 0 < key < 1 << 128:", "test_revoked_key_never_reused"),
    ("install_stale_coherence_fill",
     " and reply.version == self.fabric.versions.get(request.address, 0)", "",
     "test_late_fill_after_coherent_store_cannot_install_stale_line"),
    ("refill_after_host_freeze", "if not self.frozen and reply.version ==",
     "if reply.version ==",
     "test_pending_read_prevents_ack_and_does_not_refill_frozen_cache"),
    ("skip_dirty_drain_before_ack",
     "for address in list(host.cache):\n            host.flush_line(address)",
     "for address in list(host.cache):\n            pass",
     "test_revoke_flushes_data_that_never_reached_device"),
    ("accept_old_epoch_for_live_key", " or request.epoch != self.epoch", "",
     "test_old_epoch_rejected_even_for_a_still_live_key"),
]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(directory, name=None):
    target = "test_capcxl_transport"
    if name:
        target += ".TransportContract." + name
    result = subprocess.run([sys.executable, "-B", "-m", "unittest", "-v", target],
                            cwd=directory, capture_output=True, text=True, timeout=60)
    return result.returncode, result.stdout + result.stderr


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--verify-archive", type=Path,
                        help="Also compare this replay to a hash-pinned archived report")
    args = parser.parse_args()
    if args.verify_archive and args.output.resolve() == args.verify_archive.resolve():
        parser.error("replay output must not overwrite the archive being verified")
    args.output.mkdir(parents=True, exist_ok=True)
    code, output = run(MODEL.parent)
    (args.output / "tests.log").write_text(output)
    cases = re.findall(r"^(test_\w+) \([^\n]+\) \.\.\. ok$", output, re.M)
    count = re.search(r"Ran (\d+) tests?", output)
    passed = code == 0 and count is not None and len(cases) == int(count[1]) and len(cases) >= 37
    controls = []
    source = MODEL.read_text()
    for label, old, new, test in MUTATIONS:
        if source.count(old) != 1:
            raise RuntimeError(f"mutation anchor changed: {label}")
        mutated = source.replace(old, new)
        with tempfile.TemporaryDirectory(prefix="capcxl-transport-mutation-") as directory:
            directory = Path(directory)
            (directory / MODEL.name).write_text(mutated)
            (directory / TESTS.name).write_text(TESTS.read_text())
            status, log = run(directory, test)
        (args.output / (label + ".log")).write_text(log)
        # A detected bad behavior must fail the selected assertion, not import
        # or crash before the test.
        detected = (status != 0 and "Ran 1 test" in log and
                    "AssertionError" in log and "FAILED (failures=1)" in log)
        controls.append(dict(name=label, test=test, detected=detected,
                             mutated_source_sha256=hashlib.sha256(mutated.encode()).hexdigest()))
    result = dict(
        passed=passed and all(c["detected"] for c in controls),
        utc=datetime.now(timezone.utc).isoformat(),
        scope="Executable architectural host-extension contract; not RTL, native CPU, CXL wire, or performance evidence",
        native_hardware_measured=False, rtl_simulated=False,
        transport_authentication_assumed=True, tests=len(cases), cases=cases,
        randomized_bounds_cases=10000, randomized_coherence_operations=1200,
        random_seeds=[1, 17, 20261017], negative_controls=controls,
        source_sha256={str(p.relative_to(ROOT)): digest(p) for p in (MODEL, TESTS, Path(__file__).resolve())},
        artifacts_sha256={p.name: digest(p) for p in sorted(args.output.glob("*.log"))})
    if args.verify_archive:
        archive = json.loads((args.verify_archive / "report.json").read_text())
        fields = [k for k in result if k not in ("utc", "artifacts_sha256")]
        matched = all(archive.get(k) == result[k] for k in fields)
        matched &= set(archive["artifacts_sha256"]) == set(result["artifacts_sha256"])
        matched &= all(digest(args.verify_archive / name) == sha
                       for name, sha in archive["artifacts_sha256"].items())
        result["archive_verified"] = matched
        result["passed"] &= matched
    (args.output / "report.json").write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({k: result[k] for k in ("passed", "scope", "tests", "negative_controls")}, indent=2))
    return int(not result["passed"])


if __name__ == "__main__":
    raise SystemExit(main())
