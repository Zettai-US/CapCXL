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

Application performance matrices are still running; their planned sample counts
are not completed results. No mixed-memory slowdown target is claimed yet.
The standalone authorization-batch RTL is not in this deployed image.
