Native two-process PID-grant acceptance, 2026-10-21
=================================================

Four real-CXL runs passed on 6787p, kernel 7.0.0-38-generic, same boot and S21
ABI-4 image. No reboot or reflash. Shared 64 KiB backing, two recipient-specific
hardware windows, same logical object key, ten recipient grants and nine
withdrawals per run. SAT/CEU stayed enabled; no native AER deltas or new matching
hardware/kernel errors. This is the trusted-kernel PID prototype, not deployment
of the separately simulated protected-ingress context-grants RTL.

native/: initial activation, exact command/result journals, image/module/test
hashes, initial/final AER and raw kernel logs. repeats/: three repeat runs with
their own checks. image/: preactivation current-boot flash SHA256 and card
identity verification. final-host.json and final-*.stdout: post-model native
state, zero PID-driver users, unchanged image and normally configured card.

model/: initial real-Linux RAM/MMIO positive test. model-mutations/: positive
and seven semantic failures; no CXL access, no compiler-failure substitutions.
The modeled RO/revocation faults are not measurements of FPGA rejection.

build/: exact kernel-source/module hashes and logs. pid-driver-build.log retains
an initial Makefile conditional-placement error; pid-driver-build-v2.log is the
corrected successful build used for activation. No failed build was deployed.
Compiled binaries/modules remain on 6787p under /root/capcxl-pid-20261021;
hashes are archived, binaries are not committed. Base build's source manifest
also lists unused historical source files; it does not imply they ran.

source-used/: actual PID driver, test, and orchestration sources. The deployed
activation script's result.scope contained the inherited wording "LAM is
masked". No LAM instruction/tag test was performed in this cohort and the
result's lam_key_transport flag is false. Current tools/activate_capcxl_pid_windows.py
only corrects that scope text to state private MMIO keys and trusted-kernel
PID authorization. The exact executed version and original result are retained.

The kernel logs include unrelated AppArmor user-namespace denials. They are
not treated as CXL errors and are not silently removed. SHA256SUMS pins all
archived files other than itself and audit.json; audit.json is recomputed.
Source-used hashes pin the files used for tests, and the audit compares them
with current sources (allowing only the documented activation scope edit).

Reproduce offline: python3 tools/audit_capcxl_pid_windows.py
Usage and limitations: docs/CAPCXL_PID_WINDOWS.txt.
64 KiB lifecycle acceptance is not a 31 GiB payload sweep or performance result.
