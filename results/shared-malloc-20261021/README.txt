Small shared malloc objects with local LAM handles, 2026-10-21
============================================================

The selected interface retains ordinary loads/stores and transfers full keys
only through grant/import control operations. LAM is a local handle. Its bits
are not sent with native CXL requests. See docs/CAPCXL_SHARED_MALLOC.txt.

Accepted evidence is source-consistent across:
  native7/: three native CXL runs, existing kernel 7.0, LAM disabled.
  kvm-lam/: real CPU LAM under a 6.18-rc5 KVM guest, RAM/MMIO model.
  mutant-*/: three KVM-only semantic negative controls, all detected.

Each positive run tests two Linux processes, 16 object sizes from 1 B to 8 KiB,
32 grants and 16 withdrawals, RO/RW data sharing, neighboring-object denial,
realloc, zeroing, alignment, stale maps and handle reuse. The minimum hardware
allocation/authorization granule remains 4 KiB. The malloc API's requested size
is not a hardware byte-bound guarantee. No performance result is claimed.

The native test preserves SAT/CEU and records unchanged AER and no new matching
hardware/kernel errors. KVM exercises 1024 cross-tag aliases, intentionally
demonstrating that tags alone do not change native-load authority. Neither
cohort establishes combined bare-metal LAM+CXL acceptance.

source-used/ pins actual production/test/orchestration sources and the final
Makefile (whose default target remains the legacy all target). deployment/
contains a verified, unexecuted 6.18 deployment manifest and generated scripts;
modules remain on 6787p, not in Git. Preparing them did not reboot or flash.

iterations/ retains harness failures before the accepted cohort: an initramfs
loader path error, and an interleaved negative oracle caused by killing PID 1.
The corrected guest uses a supervising init and a normal test process. These
were model-only failures, not native CXL errors, and are not counted as passing
negative controls. Preliminary positive/model/native runs remain on the host;
the source-consistent final cohort above is the reported result.

SHA256SUMS covers this archive except itself and audit.json. Audit with:
  python3 tools/audit_capcxl_shared_malloc.py

Machine path: 6787p:/root/capcxl-shared-malloc-20261021
Current native profile: /root/capcxl-pid-20261021/native
The pending bare-metal kernel switch must be coordinated with active GPU jobs.
