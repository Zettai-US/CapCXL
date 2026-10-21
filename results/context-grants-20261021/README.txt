Context-bound grants: accepted RTL evidence, 2026-10-21
======================================================
Two trusted ingress contexts, two independent CEUs, one 64-byte/record protected
directory. SAME key is denied on ingress 1 until its owner explicitly grants it.
This is a new context-bound profile; it does not preserve pure-bearer semantics.

VCS and Verilator each pass eight identical seed streams: 6048 data requests,
184 control requests and 4800 randomized interval/permission cases per simulator.
These are repeated cross-simulator tests, not 12096 independent scenarios.
The held-response retirement test includes one additional manually driven data
request per seed outside the 756-per-seed send() counter.
13 VCS semantic mutations are all detected by the intended assertions.
Malformed VCS runs may return exit code 0 after $fatal; the audit requires the
failure marker and absence of CONTEXT_GRANTS_PASS, not just the process status.

Layout:
  vcs/        Final positive VCS reports, compile log and eight run logs.
  verilator/  Equivalent final positive Verilator evidence.
  mutations/  Thirteen modified sources, reports and semantic failure logs.
  synthesis/  Quartus project, source hashes, reports and Yosys structural log.
  summary.json / artifacts.json  Machine-readable acceptance and file hashes.

Run from repository root:
  python3 tools/audit_capcxl_context_grants.py
Replay (fresh output directory required):
  python3 tools/check_capcxl_context_grants.py --simulator vcs \
    --build-dir build/grants-vcs-fresh \
    --seeds 1 23 1987 3137 0x12a75c01 0xf123abcd 0xdeadbeef 0x7fffffff
  python3 tools/check_capcxl_context_grants.py --simulator verilator \
    --build-dir build/grants-verilator-fresh \
    --seeds 1 23 1987 3137 0x12a75c01 0xf123abcd 0xdeadbeef 0x7fffffff
  python3 tools/check_capcxl_context_grants.py --simulator vcs \
    --build-dir build/grants-negative-fresh --mutation ignore-context
Repeat the last command for each name in the runner's MUTATIONS with fresh
directories. Structural check: sv2v --top=capcxl_context_grants on the four RTL
sources in synthesis/source_sha256.json; then Yosys read_verilog, hierarchy
-check -top capcxl_context_grants, proc, check -assert and stat.

Quartus 25.1 AGIB023R18A1E2VR0 synthesis: 11189 estimated ALMs and 9527 registers;
both CEU state machines and checkers retained. No inferred-latch finding.
Standalone virtual pins, no board Reset Release IP: RES-10204 and RES-30134
remain, including a truncated 5000+ reset reachability table. Status high bits
are constant zero by design. No fitter, clock-frequency, physical CDC, SOF,
native CXL framing, attestation, or untrusted-OS hardware acceptance is claimed.

The testbench supplies trusted identities/provisioning/fence ACKs and shared RAM.
It does not run two real protected Linux processes or encrypt their key exchange.
No host reboot, driver reload or card programming was performed for this profile.
The old native S21 timing/flash evidence remains separate.

Iteration note: the first early-fence mutation was correctly rejected during
drain but reached the access oracle before the intended early-fence assertion.
The test was strengthened to detect premature control responses as well as
READY. Review also added sticky backend-fault closure and rejection of unsolicited
backend responses. Only the final source-matched cohort is archived here; scratch
iterations remain under build/context-grants-20261021 and are not acceptance data.
