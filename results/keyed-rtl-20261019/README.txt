CapCXL keyed host-extension RTL, 2026-10-19

Accepted evidence:
  report.json             Overall result, source hashes and explicit limits.
  audit.py / audit.json    Offline integrity and semantic audit.
  accepted/               VCS backend, endpoint, host and six killed mutants.
  verilator/              Independent integrated-path replay.
  existing-regression/    Existing 21 suites / 105 report items, all as expected.
  synthesis/              Quartus host/endpoint synthesis and generic Yosys tops.
  diagnostics/            Superseded fixture/injection/parser failures.

Full interface, integration, revocation and scope contract:
  ../../docs/CAPCXL_KEYED_TRANSPORT_RTL.txt

Reproduce the archive audit from the repository:
  python3 results/keyed-rtl-20261019/audit.py

New positive VCS evidence: 335 CPU-port operations plus one held completion;
154 endpoint requests; 12 host fault/binding cases. Six deliberate unsafe
variants fail their intended oracles. These are separate levels and are not
summed as independent application samples. Verilator repeats the integrated
assertions. The endpoint refinement explicitly rejects an epoch differing by
2^32; epoch-refinement.json records its positive and mutated reruns. Five
successful memory operations and one timed-out memory operation account for
six endpoint-fixture memory operations; denials do not imply the timeout could
undo an already issued memory operation.

The runtime source directory on IC_EDA was /tmp/capcxl-keyed-rtl-20261019.
Accepted endpoint/ignore-epoch results were refined under build/accepted-refine;
other new VCS results use build/accepted. The final Verilator path is
/root/CapCXL/build/keyed-rtl-20261019/verilator-v3. The offline audit relocates
these paths and verifies both current RTL and preserved generated mutations.
VCS timestamps use the VM's local time; the repository summary records UTC.

Quartus successfully synthesized both host adapters, endpoint and decoded CEU.
Generic sv2v/Yosys synthesis additionally covers the memory adapter. Standalone
reset-release DRCs remain; no fitter, physical timing/CDC or SOF acceptance.
Only the existing license configuration was used; no license material is
archived. Empty simulator license-trace logs in the old regression are retained
as empty files to preserve its original manifest. sha256.json covers the
portable artifacts; simulator executables and proprietary databases are omitted.

This is an uncached, 64-byte, two-logical-host RTL subsystem with a trusted
on-chip CKT1 link. CPU/MMU and RAM/FIFOs are fixtures. It does not implement an
x86 ISA, native CXL flit encoding/authentication, CPU cache gate, persistent
key history, or physical multi-host deployment. It does not change the board
configuration or supply a ready-to-flash SOF. The earlier keyed-transport
Python model remains a distinct, broader architectural contract.
