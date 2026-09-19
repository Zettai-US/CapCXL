# Real configuration-completion capture attempt

## Result

**The approved configuration write still causes Completion Timeout and DPC.
No request/tag-matched PCIe completion has been captured.** The new source
repairs therefore do not establish a repair of the PF0 standard configuration
write path. A successful, known enumeration-path read also failed to trigger
the four RX probes, so their coverage must be validated before assigning blame
to soft-core completion timing.

Final host state: DPC `1f00`, link `3105` (Gen5 x16, DLL active), DPC control
`003a`, root AER uncorrectable/correctable/root-error status all zero. Boot ID
remained `40bc0d8d-8dca-4027-93c6-90bfb2d72fdb`. No reboot, flash write,
priority change, DPC/AER masking, or timeout relaxation was performed.

## Board And Image

- lanxin2 / wr5219: root `0003:00:00.0`, endpoint `0003:01:00.0`.
- shu2 / M700-igs3: IA-780I serial `9100125`, BMC `1.3.1-6`, Docker `929`.
- JTAG: `USB-BlasterII [1-6]`, `@1: AGIB023R18A(.|R0) (0x434BD0DD)`.
- Image: `ia780i_type3_cfgtrace_resetcopy_20260918.rbf`.
- RBF SHA-256:
  `fd8a9efac311e5abcaeaadb4aea2135bcb17fe6b9c091f3ca29debf2b87aa241`.
- Runtime RX STP SHA-256:
  `8c3680edd835422a649c3e5bcef708b102d9b5b4300ea6f8dfc29f12d6301d72`.
- Transfer and container hashes matched before temporary USB stream loading.
  SDK subsequently reported `<stream image>`; this is not independent hardware
cryptographic attestation. No persistent programming operation was issued.
The pre/post-test persistent image tables match exactly; priority 0 remains
`ia780i_type3_mem_bbrev1.rbf`.

Temporary loading interrupted the link and produced root Surprise Down
(`104.L=00000020`, DPC `1f09`, link `1011`). One bounded recovery saved the
status, cleared only saved W1C errors/DPC trigger bits, and rescanned the scoped
downstream bus once. Endpoint ID `0ddb8086`, DPC `1f00`, link `3105` returned.
This load-induced error is distinct from the later configuration-write timeout.

## Single Approved Write

The first redirected capture attempt provided no usable live armed-state
receipt and was interrupted without issuing a write. Its directory was retained.
The second attempt used a pseudo-terminal recording; all six collectors
reported PRE with zero triggers before the host write. The independent recorder
was freshly armed. A fresh root-owned one-shot attestation was consumed.

At host UTC **2026-09-18 18:17:40**, exactly one endpoint
`104.L=00000000` was executed. No endpoint read followed containment.

| Root register | Before | After |
|---|---|---|
| AER uncorrectable `104.L` | `00000000` | `00004000` |
| AER correctable `110.L` | `00000000` | `00000000` |
| AER root error `130.L` | `00000000` | `00000001` |
| DPC control `276.W` | `003a` | `003a` |
| DPC status `278.W` | `1f00` | `1f09` |
| RP PIO status `27c.L` | `00000001` | `00000005` |
| Link status `82.W` | `3105` | `1015` |

Root `lspci` decoded `CmpltTO+`, First Error Pointer `0e`, and DPC reason `00`.
The AER HeaderLog and saved RP PIO header words were zero. The RP PIO UR bit was
already set before this write; do not treat it as evidence of a new UR completion.
The new timeout bit and root Completion Timeout are clear fault evidence, but
neither supplies the missing request/tag-matched completion packet.

All six collectors timed out after the configured 120 seconds. All twelve
CSV/VCD exports succeeded, while acquisition failed: export success is not
transaction-capture success. Each CSV has 4098 exported rows; each tap has three
unknown entries and 4095 known entries. Each of the four parser hvalid taps has
4095 zero entries and three X entries. A timeout export is not a timestamped
window matched to the host write, and X entries are never converted to zero.
The CSV `time unit: ns` label is not a validated hardware/cross-domain time axis.

## Ring Recorder Limitation

The independently armed recorder exported 256 chronological records with valid
signature/layout/geometry. Its trigger was **manual_freeze**, issued after the
SignalTap timeout, not an automatically latched write-fault event. The retained
window contains no application RX/TX events, TX ready is high, and completion
header credits are 63. It is a later quiescent window, not the failure window.

The cached merged header `04008001 0000b80f 01070000 00000000` is not accompanied
by a merged-header valid event. Likewise, cached generated-completion counters
are not packets. Neither is matched to the failing `104.L` write.

Lifetime PF0 counters before recovery were one accepted read / one response,
last address `200f00`; PF1 counters were zero. Later metadata after recovery and
the read control shows PF0 three accepted reads / three responses and no observed
external write. The intervening rescan also accesses configuration space, so
this delta cannot be assigned entirely to the single read control. Metadata
counters/reset history remain live even when the ring itself is frozen.

## Read Positive Control

After preserving captures/ring and root status, one bounded post-fault recovery
at host UTC **18:22:51** restored endpoint identity and Gen5 x16 without reboot.
No configuration write was retried.

All four RX collectors again reported PRE, zero triggers. At host UTC
**18:24:19**, one read of endpoint `f00.L` returned `00000000`; root health stayed
`1f00` / `3105` immediately and after a 200 ms guard. The control address was
chosen from the previously observed enumeration-path external CSR alias
`200f00`; packet/alias mapping is not established by this host return alone.
All four RX collectors nevertheless timed out after 60 seconds.

This is a host-level successful read control, not a captured CplD. It means
the selected probes have not demonstrated coverage even for this working
configuration-read path. It does not distinguish filtering/bypass from an
incorrect observable alias or runtime-trigger problem. It also does not prove
that the failed standard AER write follows the same path as the user extension.

## Required Next Proof

1. Validate the actual standard-configuration routing and native trigger
   points with a known-successful transaction, rather than adding more aliases
   without a positive control.
2. Add a native SBR read/response trigger for the external CSR control. The
   current fitted SBR trigger is PF0 detail bit 482 (offered write), not its
   read-offer/read-accept/read-response bits 484/485/486. Runtime changes alone
   cannot replace the physical trigger input. CAM also waits for a write decode.
3. Capture requester/BDF/offset/tag and completion status/header with actual
   valid/ready acceptance on the standard configuration route. Internal
   AVMM read-response or generated-completion counters alone are insufficient.
4. Freeze the recorder on a verified hardware event covering the fault, or use
   independent wire observation. A late software freeze cannot preserve a
   microsecond-scale ring history across minutes of timeout/export delay.

There is still no measured completion latency or demonstrated PCIe timing-spec
violation. Do not increase the host timeout or disable containment to hide it.

## Raw Evidence

Local root: `logs/realcompletion-20260918/` in this evidence bundle.
Control host root: `shu2:/tmp/capcxl-realcompletion-20260918-1812/`.

- `capture/`: six CSVs, six VCDs, saved session, acquisition/export status.
- `acquisition-tty.log`: six-PRE and six-timeout receipt.
- `timeout-data-quality.json`, `timeout-hvalid-histograms.json`: exact scalar
  review with unknowns preserved.
- `ring-after-write.txt/json/log`: valid ring framing, but late manual freeze.
- `read-control/`, `read-control-tty.log`, `read-control-data-quality.json`:
  four-PRE/four-timeout read control and raw exports.
- `capcxl-read-control.ifFLwN.tar.gz`: host read return/root guard receipt.
- `counters-after-read.txt/log`: explicitly metadata-only lifetime counters.
- `capcxl-capture-recoveries-20260918.tar.gz`: distinct post-load/post-write
  recovery receipts, with pre-clear root status and dmesg.
- `capcxl-cfg-board-preflight.Z5W8nq.tar.gz`: board identity/current/flash table.
- `flash-table-after.json`: post-test persistent table.

The one-write receipt and full root fault dump are additionally in the parent
logs directory: `capcxl-write-probe.l7V6xF.tar.gz`,
`capcxl-rootcompletion-20260918.txt`, and
`capcxl-rootcompletion-full-20260918.txt`.
