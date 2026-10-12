CapCXL Ubuntu 7.0.0-38 driver acceptance — 2026-10-12
==================================================

PASS on 6787p (gpu01), current boot aee60d96-9e1a-4ecf-8215-a755e0c00ef7.
No reboot or FPGA reprogramming was performed. The active SPD-corrected
image, serial 9100125 and flash SHA256 were checked through the card BMC.
Native SAT/context CEU remain enabled. PF0 binds capcxl_memory and exposes
4 GiB /dev/dax0.0 through device_dax, with no System RAM/kmem onlining.
Installed distro module files and boot configuration were not changed.

Evidence
--------
final-state.json       Final kernel, boot, CEU, DAX and loaded module identity.
build.json             Independent source-pinned rebuild and symbol CRC audit.
build-source-sha256.json / build-commands.json
                       Rebuild input hashes and commands.
image-evidence.json / bmc/
                       Current image and flash observations, bound to this boot.
activation.json       Successful corrected activation and first-cacheline pass.
activation-modules.json
                       Hashes/source versions of the modules actually loaded.
memory.json           Full-capacity correctness and paired-kernel acceptance.
allocator.json        Twelve upstream/C++ backend tests and hot/scan comparisons.
pgas-update/          Independently audited six-job, 84-sample changing PUT matrix.
ready-recheck.json     Repeated activation was read-only and returned ALREADY_READY.
stale-boot-negative.json
                       Old 6.18 acceptance rejected before payload execution.
legacy-build.log       Compile regression against the original 6.18 repository stack.
raw-evidence.tar.gz    Native correctness/benchmark journals, allocator outputs,
                       PGAS job guards/outputs and AER records. Broad system dmesg
                       snapshots are retained at the private evidence paths below;
                       their hashes are recorded in raw-log-sha256.json. The
                       focused corrected-activation kernel log is published here.
SHA256SUMS            Checksums of the published artifacts.

Results and scope
-----------------
Full exposed capacity: 2 MiB, 256 MiB, 1 GiB and 4 GiB, four patterns each,
with subword/neighbour preservation checks. All passed.
Paired 1 GiB, CPU 2 / NUMA 0, one-thread, five-repeat medians:
                                  CapCXL          DRAM
cold scalar read                  1.045307 GB/s    7.308965 GB/s
cached stores plus writeback       0.418314 GB/s    1.022243 GB/s
dependent loads including bounds   512.981 ns       194.828 ns
These are software-kernel rates/run means, not link peaks or tail latency.
CPU frequency was not fixed. All 195 AER files remained unchanged during
the accepted runs, with no new kernel hardware errors or warnings.

Allocator basic/bounds/cap/C++/multihost/resize pass on DAX and POSIX DRAM.
The multihost test uses local fork; physical multi-host operation is not
claimed. The changing-value libpgas PUT supplement passes on DAX/DRAM and
both application-check modes. The previous 98-configuration application
report is a separate 6.18 experiment and was not fully repeated on 7.0.

The first activation attempt exposed a stock CDAT helper warning: it cast
an ACPI grandparent before checking the RCD early-return condition. The
published patch moves that conversion after the check. DAX binding also
stopped on the new memmap_on_memory=1 default, before payload access.
The unused device was disarmed/removed, the corrected core was loaded,
and activation plus full tests then passed. Earlier failed attempts remain
in private evidence; the existing kernel W/O/E taint is not cleared. This
is successful current-boot laboratory validation, not a clean coldboot
claim or full vendor signoff. No bypass policy or synthetic HPA window is used.

Reproduction
------------
See docs/CAPCXL_KERNEL7.txt for source-pinned build, activation and tests.
Active host staging: /root/capcxl-kernel7-20261012/
Complete host evidence: /root/capcxl-kernel7-20261012/evidence/
Local working evidence: build/kernel7-20261012/
Original Ubuntu source archive is not republished; its pinned SHA256 and
the package version are recorded in build.json. The public build helper
recreates the patched CXL stack and the CapCXL module from that archive.
