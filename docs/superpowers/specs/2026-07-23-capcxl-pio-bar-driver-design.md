# CapCXL PIO BAR and Driver Complete Repair

## Goal

Make the current `cxl_t3_2slice` two-PF image boot safely, expose the CapCXL
private BAR contract to the host, and let the matching driver initialize PF0 as
Type 2 and PF1 as Type 3 without weakening identity checks.

## Proven Failure

The hard IP consumes and exposes its CXL component and device register blocks:

- PF0 BAR0 `0x151000` returns a CXL component capability header.
- PF0 BAR0 `0x180000` returns a CXL device capability header.

The user BAR completion path does not reach CapCXL RTL:

- PF0 BAR0 `0x1c0000`, `0x1c0ff0`, and `0x1c0ff8` return zero.
- The active Intel PIO example connects requests to an uninitialized on-chip
  RAM.
- Its aperture check rejects addresses above 32 KiB even though PF0 BAR0 is
  2 MiB.

## Hardware Design

1. Keep the imported CXL hard IP and its component/device register locator
   behavior unchanged.
2. Import a local, renamed copy of the enumerating reference PIO top that
   exports its 256-bit Avalon-MM BAR master instead of terminating requests in
   example RAM.
3. Import the minimum parameterized BAM AVMM source needed to correct the
   aperture test. A 2 MiB BAR accepts byte offsets below `2^21` and rejects bit
   21 or any higher address bit.
4. Add a bounded 256-bit to 64-bit Avalon-MM adapter:
   - Preserve the 32-byte aligned BAR address.
   - Use byte enables to select the addressed 64-bit lane.
   - Support one host BAR beat at a time.
   - Hold requests and response data stable under waitrequest.
   - Return explicit error responses for malformed, multi-lane, or burst
     requests that the private CSR target does not support.
5. Add a host-private instance of the CapCXL CSR router in the CXL.io/HDM clock
   domain. This instance owns the CEU and SAT MMIO connections and exposes:
   - CEU at BAR0 `0x1c0000`.
   - SAT at BAR0 `0x1c1000`.
   - CapCXL ID at BAR0 `0x1c0ff0`.
   - CapCXL capabilities at BAR0 `0x1c0ff8`.
6. Retain the existing hard-IP CAFU AVMM instance only for hard-IP sideband and
   HDM bookkeeping. Its CEU/SAT outputs are unused so no signal has multiple
   drivers and no cross-clock request is introduced.

## Driver Contract

The driver remains fail closed:

- Vendor/device, both functions, class/revision, magic, and required capability
  bits must all match before assigning CapCXL roles.
- PF0 initializes the Type 2 cache/accelerator role.
- PF1 initializes the Type 3 memory role while using PF0's shared component
  register locator.
- Generic DVSEC range decode remains skipped only for a positively identified
  CapCXL pair.
- Memory registration stays disabled by default. No build or smoke test may
  online CXL memory automatically.

The hardware-generated class/revision values must be reconciled with the live
pair. If the hard IP cannot expose PF1 as `050210/rev01`, the explicit CapCXL
identity permits the driver contract to use function number plus the observed
`120000/rev02` value for PF1. No match is accepted without the BAR magic and
capability bits.

## Verification

The repair is complete only after all applicable gates pass:

1. Unit tests cover BAR lane selection, byte enables, backpressure, malformed
   requests, ID/capability reads, and CEU/SAT forwarding.
2. `tools/verify_cxl_x8x8.py` proves that the PIO backend is exported and wired
   to the private router. Merely finding identity constants is not a pass.
3. The CapCXL driver identity test covers the live two-PF class/revision
   contract and all fail-closed cases.
4. `cxl_type2_accel.ko` builds with the running kernel vermagic.
5. Quartus synthesis, fitter, assembler, and timing analysis complete.
6. Setup, hold, recovery, removal, and minimum pulse width requirements pass.
   A generated SOF with failed timing is not deliverable.
7. Flashing, driver loading, and memory online are outside this build step and
   require a separate live-operation decision.

