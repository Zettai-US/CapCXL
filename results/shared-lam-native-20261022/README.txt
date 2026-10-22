Combined bare-metal LAM and CXL shared malloc, 2026-10-22
=======================================================

The user authorized rebooting 6787p. A graceful reboot selected the prepared
6.18.0-rc5-capcxl-lam-20261017 kernel. Boot files and all 15 staged files were
hash-verified first. No FPGA reflash or server power cycle was needed.

New boot: cb124592-663a-4aac-a5e0-4d979e83f1db.
Image: capcxl_windows_20261020_s21_agib023_450mhz.rbf, serial 9100125.
RBF SHA256: c11425abe52f28d808f5cd8d47c8b054e282f093d12310b291358e228674825e.
Current-boot BMC image/hash and native PCI identities were checked before
loading the prepared matching modules. activation/ passes the original
64 KiB two-process PID lifecycle test. native/ passes three LAM-required
malloc runs against actual CXL DDR, not a RAM/MMIO model or KVM guest.

Each malloc run: 16 requested sizes (1 B through 8 KiB), 115 allocations,
32 grants, 16 withdrawals, 1024 cross-tag aliases; owner and unprivileged
recipient exercise RO/RW sharing, key/grant checks, neighboring object denial,
withdrawal/destruction, stale pointers, alignment, calloc and realloc.
Raw counters are instrumentation, not counts of independent test cases.

Full keys travel in grant/import control operations. LAM tags remain local
handles and are removed before paging. Ordinary accesses through different
tags alias the same authorized mapping. This verifies the selected trusted
kernel PID contract, not per-load key transport or untrusted-OS enforcement.
Hardware allocation/authorization remains 4 KiB per independent object.
This is functional acceptance, not a throughput benchmark, full-capacity
sweep, byte-bound hardware proof or new vendor timing signoff.

Both activation and malloc cohorts retain unchanged AER counters and no new
matching kernel/hardware errors. final-state.json records CEU ready, SAT live,
unbound raw DAX and zero window references after all tests. Drivers remain
loaded; automatic activation across future reboots is not installed.

The October 21 native7, KVM and mutant cohorts are preserved unchanged.
The deployment manifest in results/shared-malloc-20261021/deployment pins
the exact modules, boot files and generated activation/capture scripts.
native/source holds tested production/test sources; source-used holds the
runner and verification scripts. Binary hashes are recorded; binaries remain
on 6787p:/root/capcxl-shared-lam-native-20261022, outside Git.

Replay: python3 tools/audit_capcxl_native_shared_lam.py
SHA256SUMS covers this archive except itself and audit.json.
Current usage/retest commands: docs/CAPCXL_SHARED_MALLOC.txt.
