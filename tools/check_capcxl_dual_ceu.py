#!/usr/bin/env python3
"""Verify fixed allocation records and two-CEU semantics; architectural model only."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import ssl
import cryptography

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ['capcxl_transport.py', 'capcxl_dual_ceu.py', 'test_capcxl_dual_ceu.py',
           'capcxl_sharing.py', 'test_capcxl_sharing.py']
MUTATIONS = [
    ('accept_colliding_key', 'capcxl_dual_ceu.py',
     ' and entry[1].key == request.key', '',
     'test_full_key_collision_does_not_authorize_other_host'),
    ('skip_second_hardware_ack', 'capcxl_dual_ceu.py',
     "if self.phase != 'FREEZE' or self.acks != set(self.members):",
     "if self.phase != 'FREEZE':", 'test_missing_hardware_ack_blocks_revoke'),
    ('skip_metadata_drain', 'capcxl_dual_ceu.py',
     "if any(c.pending is not None for c in self.endpoint.ceus):\n            raise Busy('CEU metadata lookup not drained')",
     "if False:\n            raise Busy('CEU metadata lookup not drained')",
     'test_both_pending_metadata_fills_block_commit'),
    ('skip_allocation_bounds', 'capcxl_dual_ceu.py',
     'if not row.allows(request.address, LINE, right):', 'if False:',
     'test_both_ceu_bounds_and_permissions'),
    ('reuse_retired_key', 'capcxl_dual_ceu.py', 'self.serial += 1', 'self.serial = 1',
     'test_revoked_storage_reused_without_reusing_key'),
    ('bypass_warm_cpu_authorization', 'capcxl_transport.py',
     'def load(self, reference, size=8):\n        address = self.permission(reference, size, R)',
     'def load(self, reference, size=8):\n        address = self.translate(reference, size)',
     'test_warm_host_cache_does_not_bypass_full_key'),
    ('exhaustion_leaves_warm_cpu_active', 'capcxl_dual_ceu.py',
     'self.fail_closed()  # also stop warm CPU-cache authorization', 'pass',
     'test_counter_exhaustion_never_wraps'),
    ('substitute_recipient_channel', 'capcxl_sharing.py',
     'if ch.peer_pin(ch.server) != self.lab.pins[recipient]:', 'if False:',
     'sharing:test_recipient_identity_substitution_is_rejected'),
    ('ignore_offer_recipient', 'capcxl_sharing.py',
     " or offer.get('recipient') != recipient", '',
     'sharing:test_offer_is_bound_to_recipient_and_metadata'),
    ('ignore_offer_geometry', 'capcxl_sharing.py',
     ' or any(offer[k] != v for k, v in current.items())', '',
     'sharing:test_offer_is_bound_to_recipient_and_metadata'),
    ('import_without_device_recheck', 'capcxl_sharing.py',
     "current = self._record(req['key'])",
     "current = {k: offer[k] for k in ('key','base','extent','rights','domain','epoch')}",
     'sharing:test_revoke_between_share_and_import_rejected'),
    ('share_during_fence', 'capcxl_sharing.py',
     "if self.fabric.phase != 'RUN' or self.fabric.endpoint.closed:", 'if False:',
     'sharing:test_sharing_during_freeze_rejected'),
]


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def run(directory, test=None):
    if test and test.startswith('sharing:'):
        names = ['test_capcxl_sharing.ObjectSharing.' + test.removeprefix('sharing:')]
    elif test:
        names = ['test_capcxl_dual_ceu.DualCEUContract.' + test]
    else:
        names = ['test_capcxl_dual_ceu', 'test_capcxl_sharing']
    r = subprocess.run([sys.executable, '-B', '-m', 'unittest', '-v', *names],
                       cwd=directory, capture_output=True, text=True, timeout=60)
    return r.returncode, r.stdout + r.stderr


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args()
    a.output.mkdir(parents=True, exist_ok=False)
    source = ROOT/'sw/model'
    rc, log = run(source)
    (a.output/'positive.log').write_text(log)
    cases = re.findall(r'^(test_\w+) \([^\n]+\) \.\.\. ok$', log, re.M)
    assert rc == 0 and len(cases) == 36 and 'Ran 36 tests' in log, log
    controls = []
    for label, file, old, new, test in MUTATIONS:
        with tempfile.TemporaryDirectory(prefix='capcxl-dual-ceu-') as temporary:
            directory = Path(temporary)
            for name in SOURCES:
                text = (source/name).read_text()
                if name == file:
                    assert text.count(old) == 1, label
                    text = text.replace(old, new)
                (directory/name).write_text(text)
            rc, log = run(directory, test)
            digest = sha(directory/file)
        (a.output/(label+'.log')).write_text(log)
        detected = rc != 0 and 'Ran 1 test' in log and 'AssertionError' in log and 'FAILED (failures=1)' in log
        controls.append(dict(name=label, test=test, detected=detected, mutated_sha256=digest))
    report = dict(passed=all(c['detected'] for c in controls),
        utc=datetime.now(timezone.utc).isoformat(), tests=len(cases), cases=cases,
        scope='Two-CEU architectural model and TLS 1.3 control exchange; no RTL/native hardware, attestation or formal security proof',
        native_hardware_measured=False, rtl_simulated=False, host_os_trusted=False,
        protected_host_execution_assumed=True, authenticated_transport_assumed=True,
        tls_control_exchanged=True, hardware_attestation_performed=False,
        sharing_hosts_tested=[2,4],
        dependencies=dict(python=sys.version, openssl=ssl.OPENSSL_VERSION,
                          cryptography=cryptography.__version__),
        descriptor_bytes_per_allocation=64, ceus=2,
        randomized_bounds_cases=2000, randomized_coherence_operations=1000,
        randomized_directory_lifecycle_operations=500,
        negative_controls=controls,
        source_sha256={str(p.relative_to(ROOT)):sha(p) for p in
                       [*(source/n for n in SOURCES), Path(__file__).resolve()]},
        artifact_sha256={p.name:sha(p) for p in sorted(a.output.glob('*.log'))})
    (a.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
    print(json.dumps({k:report[k] for k in ['passed','tests','scope','negative_controls']}, indent=2))
    return int(not report['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
