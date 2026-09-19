# BAR allocation and dedicated scratch: repair attempt

## Current result

Hardware BAR allocation is **not repaired**. One guarded PF0 BAR2 no-op
configuration write reproduced Completion Timeout and DPC. The test stopped
before sizing, address assignment, decode enabling or MMIO access. One bounded
recovery restored Gen5 x16, zero AER status and DPC `1f00`. No reboot, FPGA
load, persistent flash change or priority change was performed in this scope.

The dedicated scratch backend and guarded C correctness/bandwidth tool are
implemented on giga, with passing simulation and software tests. They have
not been compiled into a new qualified FPGA image or validated on the card.
There is no hardware write/readback or measured bandwidth result yet.

## Live evidence

At 20:37:44 UTC, the unbound endpoint `0003:01:00.0` returned:

```text
COMMAND=0000
BAR2 (18.L)=0000000c
BAR3 (1c.L)=00000000
```

BAR2 declares 64-bit prefetchable memory, but the sysfs resource tables for
both endpoint functions are empty. The root has a 128 MiB bridge-window entry
at `0x1c0000000000..0x1c0007ffffff`; that is not an endpoint BAR mapping.
Do not use that window as a guessed `/dev/mem` test address.

One `18.L=0000000c` write, leaving the original BAR unchanged with decode
disabled, produced:

```text
104.L=00004000  (Completion Timeout)
110.L=00000000
130.L=00000001
276.W=003a
278.W=1f09
27c.L=00000005
82.W=1015
```

No sizing write was attempted. The root's failure snapshot was saved before
recovery; after clearing only saved status and one scoped rescan, endpoint ID
was `0ddb8086`, root AER status was zero, and link/DPC were `3105/1f00`.
The host completion-timeout status does not locate the loss inside the FPGA
or establish a decoded wire completion or a specific spec violation.

The live kernel is RISC-V `6.18.3+`. Its build symlink is dangling and it has
no `/sys/kernel/btf/vmlinux`. The attempted read-only eBPF inspection therefore
failed to resolve `struct pci_dev`; no conclusion about `non_compliant_bars`
or other in-memory PCI policy flags was obtained.

Linux's normal BAR sizing writes a mask, reads it, then restores the original
BAR. Thus a working configuration-write path is a prerequisite for that normal
flow. This is source context, not proof of which kernel branch the live device
took: [Linux v6.18 PCI probe source](https://github.com/torvalds/linux/blob/v6.18/drivers/pci/probe.c).

## Implemented diagnostic scratch ABI

`capcxl_type3_pf1_terminator` preserves its existing default, scratch-disabled
behavior. A separate `ia780i_bar_scratch` project enables
`CAPCXL_BAR_SCRATCH=1`; original project macros and programming outputs are
unchanged. The backend uses the vendor user-CSR AVMM interface, not CEU or HDM
functional decoder registers. Interface names do not prove host-function
selection; the intended BAR2 mapping must still be established on the card.

| Byte offset | Meaning |
|---|---|
| `0x0000` | Existing read-only CapCXL identity |
| `0x0008` | Scratch feature bit 0 |
| `0x0010` | Read-only scratch ABI `0x5343524154434801` |
| `0x0018` | Read-only size, 512 bytes |
| `0x0020` | Accepted, non-poisoned scratch byte count |
| `0x0028` | Accepted, non-poisoned scratch write transaction count |
| `0x1000..0x11ff` | 64 aligned 64-bit read/write scratch words |

Scratch writes honor all eight byte enables and commit only on the actual
WRITE_ACK acceptance edge. Poisoned writes do not mutate storage or counters.
Zero-enable writes count as transactions but not bytes. Reset clears storage
and counters and cancels an unaccepted offer. Configuration space (`bit21=1`),
unaligned and out-of-range addresses cannot modify scratch. Metadata reads
have no clear-on-read or decoder/key side effects.

The host tool requires an unbound expected endpoint, an assigned enabled BAR2,
memory decode already enabled, Gen5 x16 and clean root AER/DPC. It verifies
identity and scratch ABI before writes, snapshots/restores all scratch words,
checks device byte/transaction deltas, drains posted writes with a same-device
read, and stops without further endpoint accesses after containment. The tool
never assigns addresses, enables decode, sets bus mastering, or uses `/dev/mem`.

The reported `guarded_UC_write_drain_MBps` includes CPU stores, an I/O fence,
root health checks and a read drain per 512-byte block. It is not DMA bandwidth,
raw PCIe payload bandwidth or the Gen5 x16 theoretical ceiling. A failed data
or counter check is explicitly marked unverified, not a successful throughput
result. Initial board qualification should use one batch before any sweep.

## Verification

- Scratch-enabled backend: assertion simulation passed all words, byte masks,
  poison, bounds, config isolation, counters and reset cancellation.
- Scratch-disabled backend: existing reserved/configuration/identity and
  sustained read/write assertion simulation passed.
- Eight root-Linux synthetic host guard tests passed without changing the
  synthetic BAR contents. These do not emulate successful FPGA traffic.
- Six synthetic root-port guard tests cover DPC/link errors even when AER is
  zero, Gen5 x8 rejection, Completion Timeout and unexpected root identity.
  The configuration-write helper requires an explicit flag and a per-boot
  single-attempt marker; its default invocation does not write configuration.
- Six existing BAR path tests passed, including the width-adapter simulation.
- C tool compiled with `-O2 -Wall -Wextra -Werror` on giga and native RISC-V
  lanxin2. Its one-batch live invocation exited 3 at disabled memory decode,
  before BAR mapping or writes. Final root checks stayed clean.
- Whole-repo diff checking reports inherited QPF whitespace, not a new scratch
  formatting issue. No whole-project regression or new FPGA timing pass is
  claimed for these source changes.

## Artifacts and remaining blocker

Remote repo: `giga:/root/CapCXL-type3-mem-push`, branch `type3-mem`.
Evidence: `logs/bar-scratch-20260918/`, host archive
`capcxl-bar2-config.h418Iy.tar.gz`, recovery archive
`capcxl-bar-recovery-k7BFA8.tar.gz`, and live guard/final-root records.

The isolated scratch project was created with the vendor project API, with
its own output directory and an eight-worker limit. No new Quartus compile
or temporary load is started: adding scratch cannot fix an unlocalized
standard BAR configuration-write completion. First positively qualify the
active standard configuration-write/response route in the vendor SIP and its
clock/reset/response handshake. Current CSB/CII taps did not trigger for the
previous read controls and cannot establish that route. Then repair the proven
failing boundary, verify sizing/restoration, let Linux claim/assign the BAR,
and qualify scratch readback before sustained bandwidth measurement.
