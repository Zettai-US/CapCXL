CapCXL functional VCS regression, 2026-10-19

21 suites / 105 report items: 96 positive passes, nine detected negative controls.
All simulation Fatal diagnostics belong to the intended negative controls.
No synthesizable RTL change, hardware flash or host reboot in this phase.

Summary, scope, warning review and reproduction:
  ../../docs/CAPCXL_VCS_VALIDATION.txt
Matrix and per-suite report pointers:
  regression.json
Offline audit, runnable from a clean checkout with Python 3:
  python3 results/vcs-20261019/audit.py
Audit result:
  audit.json

artifact-sha256.json verifies 416 portable compiler/runtime logs, generated
model/mutation sources and JSON reports. VCS binaries, databases and generated
compiler internals are intentionally omitted. The audit verifies 100 source
and generated dependencies; source-before/after.json also retain the broader
766-file workspace inventory, including unrelated LAM kernel work in progress.
Those unrelated hashes do not assert that that work has passed hardware tests.

Build host: IC_EDA, VCS W-2024.09-SP1_Full64, Python 3.6.8.
Remote work directory: /tmp/capcxl-vcs-20261019/build/final.
Initial base commit: fa3e11b45b7ca285517f9843712128060b0d387a.
Final results archive SHA256:
  968c6b4a982faa932808be1c7534e71f3a9f68a4eeaeaf27961f928d687d5cb1

The first complete run also passed and remains in the local build directory.
This final run follows portable-manifest cleanup and a negative-control parser
fix to accept Verilator's fatal diagnostic as well as VCS's. The separately
archived verilator-negative/ run detects the same invented PA tag at tag 1;
it is not included in the 105 VCS items. Its sha256.json covers its own files.

LAM boundary success means ordinary masking aliases tags to the same address
and unchanged context; it does NOT demonstrate transparent bearer authority.
FIFO/RAM behavior is modeled, DDR initialization is shortened, high-capacity
geometry is sampled. Existing S14 timing and physical memory acceptance limits
remain; these tests do not approve a new SOF or native CPU/driver deployment.
