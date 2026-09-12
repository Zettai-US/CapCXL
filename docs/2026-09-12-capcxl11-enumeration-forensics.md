# capcxl11 Enumeration Failure — Forensics and Restart

**Date:** 2026-09-12
**Symptom:** `capcxl11.rbf` (programmed from giga) does not enumerate on the
host.

## Evidence chain

1. **capcxl11 is not a new build.** `/root/capcxl11.sof` on giga (copied
   2026-09-11 16:33) has SHA-256 `fa69a5e13f588e16…126be5` — byte-identical
   to the local Aug 5 seed-5 build `output_files/ia780i_golden_top_bbrev1.sof`
   (backup preserved at `backups/aug5-seed5-capcxl11/`).
2. **The Aug 5 image was never hardware-tested before capcxl11.** The
   PIO-BAR plan explicitly prohibited programming; the 2026-09-11 audit
   records "FPGA was NOT programmed".
3. **The last build that ever enumerated is the July series**
   (`capcxl5/8/9.rbf`, Jul 15–16, 13.6 MB rbf format) — built *before* the
   Jul-23 PIO/reset wave. No .rbf named capcxl11 exists on giga; the
   sof→rbf conversion happened on the programming side (unverified).
4. **giga:/root/CapCXL is a stale Jun-10 snapshot** (old wrapper wiring,
   no meta table) — not the source of capcxl11.

## RTL review of the Jul-23 wave (the only delta vs the enumerating July build)

All changes are downstream of PCIe enumeration; the R-tile hard IP owns
link training and config space:

| Change | Assessment |
| --- | --- |
| Wrapper `.nInit_done(1'b0)`, `.resetn(pin_perst_n)` | Unchanged from enumerating capcxl5 |
| QSF: source-path relocation, `SEED 5`, EMIF reset anchor | No pin/polarity changes |
| PIO ED vendor→local top swap (`capcxl_cxl_pio_ed_top`) | CXL.io datapath, post-enumeration |
| BAR width adapter (`capcxl_avmm_256to64`), BAR CSR router | Post-enumeration |
| `capcxl_reset_sync` on `ip2hdm_clk` (datapath reset) | Post-enumeration |
| SAT/access-control changes | HDM path, post-enumeration |
| Sep-11 CEU meta table changes | **Not in this image** (built Aug 5) |

Fit is timing-clean (0 failing endpoints); its one critical warning flags
only `P0/P1_DDR4_RESET_L` (termination) and `BMC_IF_PRESENT_L` — outside
the PCIe domain.

**Conclusion:** no enumeration-blocking RTL change was found. Remaining
suspects are non-RTL: board/host environment (PERST, refclk, slot,
programmer), the sof→rbf conversion, or a fit-placement effect specific
to the never-before-tested Aug-5 build.

## Discriminating test (single variable)

Program July's `capcxl9.rbf` (known-enumerating era):

- **capcxl9 enumerates** → the Aug-5 image is at fault despite clean STA.
  Sub-suspects: rbf conversion corruption (regenerate locally with
  `quartus_cpf`, compare SHA-256) or the SEED-5 re-fit placement.
- **capcxl9 also fails** → environment, not RTL.

## Restart (2026-09-12)

Full compile of the current tree (`main` @ `0cd23a9`, includes Jul-23
wave + CEU meta table) launched on the local machine,
revision `ia780i_golden_top_bbrev1`:

```bash
LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat \
  /opt/altera_pro/25.1/quartus/bin/quartus_sh --flow compile \
  ia780i_golden_top_bbrev1
```

Watch item: the CEU metadata tag table is 3 × 4096 × 64-bit with an
asynchronous read in the stage-2 check — if the Fitter implements it in
ALMs instead of BRAM, resource/congestion blowup is possible; if timing
or fit fails, convert the table to synchronous read (adds one pipeline
stage to the CEU check and needs a TB update).

On success: STA/fit audit, SHA-256, `quartus_cpf` sof→rbf, deliver both.
