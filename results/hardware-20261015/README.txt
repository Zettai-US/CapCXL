CapCXL hardware revalidation, 2026-10-15

The retained SPD flash image was restored with user-authorized cold boot.
Native 4 GiB acceptance passed on boot b9556ab4-3a0e-413c-b2fb-9d34546f9a2e.
See docs/CAPCXL_HARDWARE_REVALIDATION.txt for scope and commands.

startup-regression.json preserves the initial failed activation boundary and
the evidence for an early-DAX-probing race. activation-v2 includes the corrected
ordering's actual pre-grant kmem/dax_cxl autoload observation. Full unrelated
kernel logs remain in the host/local build archive; original hashes are kept.

full-acceptance contains measured full-capacity correctness and paired native
memory benchmarks. These are a separate cohort from October 12 measurements.
No FPGA RTL or module binary changed between the failed and corrected attempts.

Completed: 112 Tigon jobs, 756 placement jobs, 12 allocator API cases, 84
allocator performance samples and six DAX application contracts. The independent
workload-audit.json reconciles raw evidence, source/binary hashes, deterministic
traces, budgets and paired ratios. Postflight confirms CEU ready and idle DAX;
postflight-bmc verifies the same current image and flash hash.

At 50% DRAM, shared hot placement meets the <1.2 median target in 6/9 skewed
scenarios (5/9 have all seven observations below it). Uniform medians are
3.16–9.83; private caching does not meet the target. Do not generalize selected
scenarios to every workload. Seven paired observations are exploratory.
CPU frequency was not locked; background NVIDIA initialization failures remain
in raw logs and are outside the CXL/AER/MCE/EDAC failure classification.
The standalone authorization-batch RTL is not in this deployed image.

Reproduce offline: python3 tools/audit_shared_hardware.py, then
python3 papereval/export_shared_hardware.py from the repository root.
SHA256SUMS covers this public evidence package. Full unrelated boot logs are
kept in the host/local archive; omitted allocator logs have hashes in provenance.json.
