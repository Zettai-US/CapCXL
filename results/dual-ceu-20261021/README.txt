Two CEUs and explicit object sharing, 2026-10-21
================================================

Current evidence: accepted/report.json (36 tests, 12 semantic mutations).
The model uses one serialized 64-byte record per allocation and two independent
CEU caches. Sharing exercises two and four protected-context fixtures over
actual in-memory mutual TLS 1.3, including SHARE/OFFER/IMPORT and revocation.

This is not RTL, native hardware, attestation or an OS-isolation implementation.
Python state and private test files represent trusted hardware. See
docs/CAPCXL_MULTIHOST_SHARING.txt and paper/challenges-20261013/dual-ceu-note.pdf.

original-regression preserves the unchanged original host-extension model
replay: 37 tests and eight semantic mutations; no native hardware evidence.

Reproduce: python3 tools/check_capcxl_dual_ceu.py --output build/dual-ceu-fresh
Source, dependency and log hashes are pinned in accepted/report.json.
