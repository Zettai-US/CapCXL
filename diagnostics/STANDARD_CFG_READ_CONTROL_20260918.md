# Standard configuration read positive control

## Scope and current status

The user authorized a new diagnostic image and temporary stream loading for
known-successful configuration-read controls. No failing configuration write,
permanent flash operation, priority change, reboot or DPC masking is included.

The isolated project is `ia780i_standard_cfg`, revision
`ia780i_standard_cfg_bbrev1`, on `giga:/root/CapCXL-type3-mem-push`.
The original qualified diagnostic project and its programming files are retained.
Compilation is limited to eight workers. Build evidence is collected in
`logs/standard_cfg_read_qualification_20260918` on giga.

Synthesis completed in 16 min 4 s, with zero errors and 12175 warnings.
Exact input checks passed: 350 + 1570 + 1570 + 1016 = 4506 inputs, including
all four clocks and triggers. No input was disconnected.

The first fitter attempt stopped after 2 min 12 s: the inherited diagnostic
SDC required PF1 detail reset-release pins, but the compact PF0-only capture
had optimized away that unused detail monitor. This is a constraint-topology
mismatch, not evidence about PCIe completions.

The isolated project now selects `constraints/capcxl_standard_cfg.sdc` instead.
It requires PF1 detail registers to be absent, requires PF0 stages 0/1 (with
only the previously documented optional stage-1 copy), and excepts only
POR-to-asynchronous-clear paths. D, clock and release-stage paths remain timed.
The original project's SDC is unchanged. Whitelist tests passed.

Continuation evidence is in `logs/standard_cfg_read_v2_qualification_20260918`.
The QSF diff changes only this SDC selection. All other synthesis-source hashes
passed before/after checks, allowing reuse of the committed synthesis snapshot
without repeating RTL synthesis. The original failed build receipts are retained.

An early `-post_syn` acquisition-clock query could not resolve even the
previously qualified HIP collector's clock (`trigger_out_ff` was unclocked or
ambiguous in that snapshot). This is not a successful clock receipt and does
not qualify the new 4 ns candidates. The subsequent actual post-fit clock checks
passed; their receipts are retained separately from the failed query.

**Partial hardware positive control is established.** The temporary image was
loaded successfully. A controlled `f00.L` read captured the SBR request,
acceptance and internal response. The three CSB/CII collectors did not trigger.
A controlled `0.L` read returned the expected device ID, but no collector
triggered for that read. Thus the full standard configuration route is not yet
qualified, and the previously failing write completion is not localized.

## Instrumentation

| Collector | Data bits | Basic trigger | Expected native period |
|---|---:|---|---:|
| cfg_path_0 | 348 | CSB ingress pcmsgip candidate | 2.222 ns |
| cfg_path_1 | 1568 | CII cii_req_int candidate | 4.000 ns |
| cfg_path_2 | 1568 | CSB pld_avmm_req_valid candidate | 4.000 ns |
| cfg_path_3 | 1014 | Source-defined PF0 read offer, detail bit 484 | 8.000 ns |

All collectors use 4096 samples, one independent basic trigger, and no
cross-trigger connection. The two 4 ns clock nodes are observable candidates;
their actual acquisition-register clock domains passed the post-fit receipt
before assembly and loading. Neither the manifest nor node visibility alone
would prove that mapping.

SBR includes source-defined read offer/acceptance/response, the raw PF0 AVMM
interface and the application CSB adapter. Vendor CSB/CII sources are encrypted;
payload/tag fields remain undecoded candidates. Native collector axes are not a
synchronized end-to-end latency measurement. An internal response is not proof
of a wire CplD.

## Qualification and read guards

Before loading, require exact synthesis input connectivity, 4096-sample depth,
successful fitting, multicorner timing, zero unconstrained paths, actual native
acquisition clocks, source-hash stability, and review of ignored assignments.

The root-Linux mock tests passed all four read-probe cases: known ID/extension
reads, rejection of writes and other offsets before access, stopping after
delayed DPC, and rejection of all-ones data. Seven qualification-check tests and
two topology-generator tests also passed. Nineteen existing capture/connection/
timing review tests passed locally. These are software tests, not board evidence.

A broader local discovery run executed 57 tests: 45 passed, six root-Linux
fixture tests were skipped, and six BAR-path tests were unavailable because
the evidence mirror does not contain their full RTL/QSF/testbench inputs.
The four root-Linux read tests were separately run successfully on giga with
mock PCI tools. No full-project regression pass is claimed from the local mirror.

The deployed read script allows only `0.L` and `f00.L`. It validates the root
identity, DPC capability, link activity and unbound endpoint, reads the endpoint
exactly once, checks containment immediately and after 200 ms, and archives
root status and kernel logs. ID reads must return `0ddb8086`.

Hardware reads require live PRE/zero-trigger acquisition receipts. A collector
that triggers before the controlled read is background evidence, not a matched
positive control. An offset may take only part of the candidate route; unrelated
collector timeouts do not establish transaction failure.

## Preload health evidence

Root-only reads on lanxin2 returned:

```text
0.L   abcd16c3
270.L 2b41001d
104.L 00000000
110.L 00000000
130.L 00000000
276.W 003a
278.W 1f00
82.W  3105
```

This is a healthy Gen5 x16 link with DPC not triggered, not a device completion
capture. Boot ID remains `40bc0d8d-8dca-4027-93c6-90bfb2d72fdb`.
The endpoint has no driver symlink.

BMC/container/card/current-image/flash-table receipts were saved before loading:
local `logs/standard_cfg_board_preflight_20260918.tar.gz`, originating from
`shu2:/tmp/capcxl-cfg-board-preflight.VtvDvh.tar.gz`.

## Compiler recovery

Quartus startup previously failed before Tcl execution with
`DDM_T::verify_token: Cannot identify the client`. The official Quartus 25.1
patch 0.36 was installed on giga; the version receipt confirms patch 0.36.
No host clock changes or reboot were used. Patch evidence is retained in
`giga:/tmp/capcxl-ddm-patch-20260918`.

Official guidance:
[Altera DDM error KDB](https://community.altera.com/kb/knowledge-base/why-do-i-unexpectedly-observe-intermittent-ddm-errors/349714).

## Final build qualification

Fitting completed in 29 min 48 s with zero errors and 440 warnings. All 691
reported slack records passed; the tight HIP setup slack is 0.009 ns. All six
unconstrained-path properties report zero setup and hold paths. Four unique
collectors passed the native-clock check: 1918, 8013, 8014 and 5245 native
acquisition registers respectively, plus 29 known JTAG communication registers
per collector. Source digests passed before and after assembly.

The 3734 ignored assignments exactly match the baseline. Design Assistant is
not clean: 20 of 85 rules failed versus 19 in the baseline, including a new
medium-severity CDC-50103 rule and changed high-severity CDC/reset counts.
No waivers were introduced. This is an experimental diagnostic image, not a
production CDC/reset signoff. The failed initial assembler invocation used an
unsupported option; the corrected assembler and programming-file generator
completed successfully.

| Artifact | SHA-256 |
|---|---|
| SOF | `637177189b44115fda420c1233761865910ce9fd688a842667e1f950e059ca85` |
| RBF | `6212ed0ad0a923443f219e84fefee27ef2e4ca01253596eee613e38a20bfa9db` |
| Actual source STP | `85bddffadb5f5b2fd6244ee958766a2977fa1db418c28a82f3be4c663fbbf781` |
| Manifest | `d763ecf6f06ec248ebbb6147945466a846f954e76f11eb3da16a234594d62716` |

The actual build STP and manifest are archived in the v2 qualification log
directory. The older local `diagnostics/standard_cfg.stp` is not this build's
input. The new output is
`output_files_standard_cfg/ia780i_standard_cfg_bbrev1_20260918.rbf`.

## Temporary load and recovery

Container 929 streamed the hash-verified RBF once to IA-780i serial 9100125.
Persistent flash-table entries and priorities remained unchanged, including
priority-0 `ia780i_type3_mem_bbrev1.rbf`. The current temporary image is reported
as a stream image.

The programming-induced link loss triggered DPC, with root status `104=20`,
`110=1`, `130=3` and `27c=1`. This is a link-error event, not the earlier
completion-timeout signature. Exactly one evidence-first recovery cleared only
saved status flags and performed one scoped downstream rescan. It restored
the link without reboot, DPC masking or timeout relaxation.

## Hardware read controls

Both reads followed live PRE receipts with zero triggers on all four
collectors. The endpoint was unbound. Each probe performed one endpoint read
and checked containment immediately and after 200 ms.

| Host read | Returned data | Triggered collector | Result |
|---|---|---|---|
| `f00.L` | `00000000` | cfg_path_3 SBR only | Internal request/accept/response captured |
| `0.L` | `0ddb8086` | None | Host read succeeds; collector route unqualified |

In the SBR CSV at export-axis 2048, the raw address is `0x200f00`, byte enable
is `0xf`, read is 1, waitrequest is 0, readdatavalid is 1, and returned data
is zero. At axis 2049, source-defined registered detail bits 484/485/486
are all 1, matching their one-cycle monitor delay. Do not associate that delayed
flag group with the newly changed raw address at axis 2049. The upper address
bits have not been decoded; only the low 12 bits match the controlled offset.

This is a successful SBR backend read with no waitrequest stall at that tap.
It is not a decoded PCIe wire CplD, a measured round-trip latency, or proof that
the failing write uses the same route. The CSV axis increments by one despite
the 8 ns native clock and is not a measured nanosecond axis. Export boundary
placeholders are not extra hardware samples. The 217 application-adapter aliases
show no dynamic change in this control and are not qualified by it.

The other three collectors timed out for `f00.L`; all four timed out for
`0.L`. CSV/VCD export succeeded for all collectors in both runs, but an exported
timeout buffer must not be treated as a request-matched capture. No failing
configuration write was executed in this scope.

## Final health and remaining work

Final root values are `104=0`, `110=0`, `130=0`, `276=003a`, `278=1f00` and
`82=3105`: Gen5 x16 with DPC not triggered. The boot ID is unchanged.

The next instrumentation task is to identify and positively qualify the
standard configuration request and completion taps that are actually active
for the selected offsets. Only after that qualification should a separately
authorized failing write be retried. The present data does not establish a
PCIe specification violation, a soft-core timing cause, or where the missing
write completion is lost.

Raw evidence is under `logs/standard_cfg_read_v2_qualification_20260918/`:
`read-f00/`, `read-id/`, the two `capcxl-read-control.*.tar.gz` host archives,
`ia780-dpc-reinit.6MJtum.tar.gz`, full build/clock/DRC reports, final root/boot
receipts, and `capcxl-standardcfg-20260918-1937.tar.gz` for the complete board
session including live acquisition and stream/flash-table receipts.
