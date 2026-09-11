# CapCXL SOF Audit — ia780i_golden_top_bbrev1

**Date:** 2026-09-11
**Status:** Signed off. Image is current (no tracked RTL/QSF source newer than
the image) and passes all structural, RTL, and elaboration gates.
**The FPGA was NOT programmed**, per plan.

## Image

| Field | Value |
| --- | --- |
| Path | `output_files/ia780i_golden_top_bbrev1.sof` |
| Generated | 2026-08-05 01:08:30 UTC |
| Size | 9,837,471 bytes |
| SHA-256 | `fa69a5e13f588e16a6a1c711ee8e3abd0b37713020ebb80b0076c3ba2c126be5` |
| Revision | `ia780i_golden_top_bbrev1` |
| Top-level entity | `ia780i_golden_top` |
| Embedded target | Intel Agilex 7, device `AGIB023R18A1E2VR0` (IA-780I) |
| Toolchain | Quartus Prime Pro 25.1.0 Build 129 |

Byte-identical (same SHA-256) to `output_files/capcxl_dualpf_ia780i_seed5_timing_clean_20260805.sof`
— the seed-5 timing-clean compile run.

## Timing sign-off (output_files/ia780i_golden_top_bbrev1.sta.rpt)

All four gates pass with **0 failing endpoints** at worst-case conditions:

| Gate | Worst slack | Condition | Failing EPs |
| --- | --- | --- | --- |
| Setup | 0.000 ns | Slow vid2 100C (`coreclkout_hip`) | 0 |
| Hold | 0.000 ns | Fast vid2a 100C (`coreclkout_hip`) | 0 |
| Recovery | 0.613 ns | Slow vid2b 100C (`coreclkout_hip`) | 0 |
| Removal | 0.155 ns | Fast vid2 100C (`coreclkout_hip`) | 0 |
| Min pulse width | Pass | — | — |

The critical `coreclkout_hip` domain lands exactly at 0.000 setup/hold slack —
met, with zero margin (hard-IP transceiver domain, not user-tunable).

## Verification gates run on the sources this image was built from

| Gate | Result |
| --- | --- |
| `tools/test_capcxl_bar_path.py` (QSF selection, lane/read/byte-enable/write-completion, Verilator `tb_capcxl_avmm_256to64`) | 6/6 OK |
| `tools/test_capcxl_reset_contract.py` | 5/5 OK |
| `tools/test_verify_cxl_x8x8.py` (connectivity, BAM aperture, empty-RAM rejection) | 6/6 OK |
| `tools/test_capcxl_timing_contract.py` | 7/7 OK |
| Quartus `--analysis_and_elaboration` (2026-09-11, quartus_syn Tcl flow) | Successful, 0 errors |
| Driver identity unit test (`test_capcxl_identity.c`) | All checks pass |
| Driver build vs kernel `6.18.0-rc5`, vermagic `6.18.0-rc5 SMP preempt mod_unload modversions` | OK (module **not loaded**) |
| `git diff --check` | Clean |

## Notes

- Quartus 25.1 removed the `quartus_map` executable and rejects
  `--analysis_and_elaborate` on the command line; use
  `quartus_sh -t` with `execute_flow -analysis_and_elaboration`.
- License: `LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat`.
