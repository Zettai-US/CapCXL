# Configuration-write predicate capture, v11

## Result

The board capture identifies a fresh receive-check failure for the selected
TD=1 Command write: both `rx_payload_len_err` and `rcv_malf_data_phase` assert
on its CAM SOP/EOP sample, followed one sample later by `pp_qc_hdr[135]`.
The observed header-error encoded bit and prefix-check signal stay zero.
This is stronger than the earlier connectivity-only hypothesis, but it is
NOT a repaired configuration-write path or a recovered Boolean equation.

The known-good TD=1 read produced an exact-tag SC CplD at the native TX
interface and returned the expected device ID on the host. The original-value
Command write still produced completion timeout and DPC. The original CEU
image was restored after capture, and scoped recovery returned the endpoint
to an accessible Gen5 x16 state. Host ECRC generation/checking, AER and DPC
were not disabled; no host reboot, flash or priority change was performed.

## Scope

This diagnostic revision extends v10 without changing the FPGA's functional
packet processing. It does not clear TD, mask malformed status, manufacture
completion packets, disable host ECRC, or assign BAR addresses. A successful
build is not a repaired configuration-write path.

The previous fitted cone identified multiple input branches of
`gti1|pp_qc_hdr[135]`, but did not expose their Boolean function. v11 records
raw pre-synthesis signal aliases, not the polarities of v10's optimized LUTs.
Protected-source LUT equations were not obtained or bypassed.

## Added observations

Thirty bits are added to `cfg_path_0`, increasing its width from 1283 to 1313.
The other eight collectors, all acquisition clocks, trigger conditions and
one-stage input pipelines are retained.

| Signal | Bits | Purpose |
| --- | ---: | --- |
| `gti1/rx_payload_len_err` | 1 | Raw length-check observation |
| `gti1/rcv_malf_data_phase` | 1 | Raw data-phase-check observation |
| `gti1/gtihdrchk1/encoded_error_type[0]` | 1 | Raw encoded header-check bit |
| `gti1/gtihdrchk1/local_tlp_prefix_unsptd` | 1 | Raw prefix-check observation |
| `gti1/tlp_length_cnt_q[10:0]` | 11 | Registered length-counter state |
| `gti1/cmb_rx_hdr_q[6,7,16,17,23,24..31]` | 13 | Registered format/TD/length-related fields |
| `gti1/pp_qc_hdr[135]` | 1 | Registered malformed state |
| `ckunit/devreset1/LUreset_b_i` | 1 | Receive-domain reset state |

The existing CAM SOP/EOP, DW-valid mask, full header and receive data remain
available. The four raw checks are combinational observations: their capture
connections, source-domain fanins and timing must each be qualified. They are
not automatically equivalent to the five physical branches in the v10 cone,
and the protected D-driver equation remains unavailable.

## Tooling and regression

- `extend_cfg_predicate_stp.py` rejects missing/ambiguous node names and wrong
  node types, preserves the existing collectors and refuses to overwrite
  diagnostic inputs. Its generated manifest is explicitly unqualified.
- `check_cfg_predicate_clocks.tcl` uses supported TimeQuest queries, resolves
  combinational cell output pins and checks synchronous register fanins
  against the CAM clock. The query needs `get_cells -compatibility_mode` to
  match the full hierarchy. Physical suffixes are retained in evidence.
- `decode_cfg_predicate.py` matches the entire 128-bit native request header
  to the byte-reversed CAM header, retains unknown bits and sampled masks,
  and reports nearby SOPs and truncated windows. Relative CAM samples are
  not interpreted as HIP latency. Predicate semantics and DPC repair are
  never asserted automatically.
- `endpoint_read_control.sh` now requires root-port ECRC generation/checking
  capabilities and enables to remain set, rejects unreadable state and
  archives ECRC status before/after the read. It never writes ECRC controls.

The tool suite ran 224 tests with no failures and one existing
skip: `logs/predicate_v11_tools_tests_20260920c.log`. Fourteen tests cover the
new generator, clock gate and decoder; two additional tests cover the read
probe's ECRC guard. Commits `db26bef` and `b090fc7` are on `type3-mem`.

The corrected combinational-clock query passed on the existing v10 fitted
database (four aliases, all resolved fanins on CAM, 0 errors, 126 inherited
warnings). This checks the query, not the new v11 fit. Failed earlier query
attempts are retained rather than treated as passing evidence.

The guarded read probe was deployed as
`lanxin2:/tmp/capcxl-parser-probe/endpoint_read_control_v11.sh`; the previous
probe was not overwritten. SHA-256:
`cfe9cf80d9e277cd69947d28078074d680ef87ec67205bc8907919dfffe1be4c`.

## Build and board qualification

The isolated project is `ia780i_predicate_cfg_v11`, revision
`ia780i_predicate_cfg_v11_bbrev1`. Evidence is under
`giga:/root/CapCXL-type3-mem-push/logs/predicate_cfg_v11_fit_20260920/`.
The build ran with at most eight Quartus workers and completed before stream.

- Synthesis: 0 errors, 8548 warnings; all requested inputs connected across
  all nine collectors, including all four raw combinational checks.
- Multicorner reported slack gate: 691 records, no negative slack, minimum
  reported slack 0.000 ns. This is not a claim of unconstrained CDC safety.
- All nine acquisition-clock checks passed. The checked unconstrained
  clock/input/output report categories had zero entries.
- Full native TX register check: 1852 expected and resolved physical bits.
- The inherited and added register-clock checks passed. The new combinational
  gate passed on v11: four aliases, all resolved register fanins on the
  expected CAM clock, 0 errors, 126 inherited warnings.
- Pre/post-assembly source hashes passed. The source list is explicit in
  `source-sha256.txt`; it is not a hash closure of every vendor IP file.

| Artifact | SHA-256 |
| --- | --- |
| v11 SOF | `9d046272c8f29a9eba5acbdabeb116c9ce4133decb6273dd751ea44826501929` |
| v11 RBF | `166323fcd84888a865a68b382ac26ca35860dde4d9b3e51b8063480ac8a65263` |
| Read STP | `2a3495061cd9f05fa19ec96477edc5400c531ffe99bb39a451056d48c297d5b2` |
| Command-write STP | `da5321a6a8b5dfee223398b0fdfb5d7ba7eec44bc4d13aeb856932a7c75eb63c` |
| Restored CEU RBF | `7cfc1163132237f8b0254d2628ae07d3acdc6d8a818a6202b9647997cb2b2758` |

STP hashes matched on giga, the local transfer copy and shu2. RBF hashes
matched on giga, locally, on shu2 and inside container `9299d78187a6`.
The stream command succeeded and all nine new collectors entered actual PRE
state before each host probe. The persistent boot image was not modified.

### DRC limitations

DRC is **not clean**: 19 failing rule classes remain, with no added ignored
assignments or waivers. Six rule counts differ from v10:

| Rule | v10 | v11 |
| --- | ---: | ---: |
| CDC-50004 | 7 | 8 |
| CDC-50012 | 654 | 653 |
| CDC-50102 | 7 | 8 |
| FLP-40006 | 34 | 41 |
| RES-50101 | 42 | 43 |
| TMC-20602 | 77 | 74 |

The extra CDC-50004 row is the vendor PF1 bus-master enable crossing from
CAM to HIP. Read-only timing-netlist queries found the same
`pf1_bus_master_en_f` register and the same two source-register boundaries
in BOTH v10 and v11: PF1 `shared_PCICMD.BME[0]` on CAM and
`sip_cmb_rstn~SynDup_1` on HIP. PF0 boundaries also match. Evidence is in
`bme-baseline.log`, `bme-current.log` and `inspect_bme.tcl`. This establishes
an already-existing boundary, not formal equivalence or resolution of its
CDC hazard. The temporary experiment used only PF0 ID read and an unchanged
PF0 Command value, with neither function driver-bound and no CXL bus present.
No DMA, BAR traffic, CXL.mem test or production qualification is claimed.

## Board observations

Both acquisition runs exported CSV and VCD for all nine collectors, but
each had five DONE and four TIMEOUT states. Quartus returned exit 3 for
incomplete acquisition. Timed-out channels are not treated as valid aligned
negative evidence. The matched RX, CAM and TX windows below are explicitly
correlated; same-CAM sample offsets are not HIP-clock latency measurements.

### Read positive control

- One guarded `0.L` read returned `0ddb8086`.
- Native RX: `0400800100003c0f0100000000000000`, TD=1, tag=0x3c,
  requester=0, BDF=01:00.0, offset=0, HIP cycle 42792398000.
- Native TX: `4a0000010000000400003c0000000000`, SC CplD,
  tag=0x3c, byte count=4, one data DWORD, HIP cycle 42792398199.
- `ready=1`, `SOP=1`, `EOP=1`, `dvalid=1`, ready history `ffffffff`;
  payload includes the expected `0ddb8086`. Observed delta: 199 HIP cycles.
- All four raw checks and `pp_qc_hdr[135]` were zero in the isolated CAM
  request window; reset was released. The captured length counter was 8.
- Host ECRC remained `000001e0`, DPC `1f00`, link `3105` through the guard.

Native TX acceptance is not an external physical-wire analyzer trace. The
host read and native correlation are separate, mutually supporting results.

### Failed original-value write

One fresh 150-second attestation authorized exactly `04.W=0000`. It was
prepared before capture arm and consumed once after all nine PRE states.
No endpoint read occurred in the write phase or after containment.

- Native RX: `44008001000096030100000400000000`, TD=1, Length=1,
  tag=0x96, requester=0, BDF=01:00.0, offset=4, FirstBE=3.
- HIP cycle: 218653124948. Native SOP/EOP/header-valid/data-valid all 1;
  the captured 256-bit data beat is zero.
- The exact byte-reversed CAM header matches one SOP in the selected window;
  there are no other or unknown SOPs in that window.

| Relative CAM sample | SOP/EOP | DW-valid | length error | data-phase error | header encoded bit / prefix check | counter | pp[135] | reset_b |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: |
| -1 | 0/0 | 0000 | 0 | 0 | 0 / 0 | 8 | 0 | 1 |
| 0 | 1/1 | 0001 | 1 | 1 | 0 / 0 | 8 | 0 | 1 |
| +1 | 0/0 | 0000 | 0 | 0 | 0 / 0 | 1 | 1 | 1 |
| +2 through +12 | 0/0 | 0000 | 0 | 0 | 0 / 0 | 1 | 1 | 1 |

The registered sampled header fields change from masked value `01800000`
to `01800040` at +1, consistent with retaining the selected TD/length bits
and latching the write-format bit. The JSON retains the sampled mask; the
unobserved header bits must not be interpreted as zero.

No matching TX Cpl was observed in either aligned native TX window covering
the request. That is a bounded-window observation, not proof of absence for
all later time. The host independently reported:

| Root register | Before | After |
| --- | --- | --- |
| AER uncorrectable status, 104.L | 00000000 | 00004000 |
| AER capability/control, 118.L | 000001e0 | 000001ee |
| DPC control, 276.W | 003a | 003a |
| DPC status, 278.W | 1f00 | 1f09 |
| Link status, 82.W | 3105 | 1015 |

The `118.L` change is in the low status/pointer field; the ECRC capability
and enable mask remains `0x1e0`. The write probe exited 3 and stopped.

### Recovery

After all exports finished, the original CEU RBF was streamed back. Scoped
recovery saved and cleared the observed timeout status, retained DPC
protection and rescanned only this downstream bus. It returned ID
`0ddb8086`, DPC `1f00`, link `3105`. Final root-only verification showed
104.L=`00000000`, 118.L=`000001e0`, 276.W=`003a`, 278.W=`1f00`,
82.W=`3105`. Host uptime was 265881 seconds, confirming no reboot during
this experiment. Recovery directories on lanxin2 are
`/tmp/ia780-dpc-reinit.BYm4e6` and `/tmp/ia780-dpc-reinit.dUB2Yh`.

## Interpretation and remaining repair

The selected write causes **new length and data-phase check assertions at
the receive boundary**, before the malformed register latches. In this
window, neither the observed header-error bit nor prefix check asserted,
the prior malformed register was zero and reset remained released. This
rules out stale malformed state or a reset pulse in the selected window as
the observed initiating event. It does not prove the complete Boolean
function, all header-error bits, or absence of every other internal error.

TD=1, Length=1 and only one valid CAM DWORD is the concrete failing input
combination. A mismatch between digest handling and length/data-phase
interpretation remains the leading hypothesis. These internal taps do not
show the pre-strip wire packet, and ECRC enable bits alone do not prove the
digest actually sent on the wire. The generic R-Tile PCIe guide documents
optional ECRC stripping in TLP Bypass mode, but does not establish the
contract of this generated CXL SIP instance:
[R-Tile PCIe user guide](https://www.intel.com/programmable/technical-pdfs/683501.pdf).

The next functional change needs the supported CXL HIP-to-SIP digest
contract or a compatible vendor simulation that differentiates forwarded
digest versus stripped digest, legal one-DWORD writes, missing/bad digest,
SOP/EOP alignment and stalls. Repair that boundary consistently and retain
rejection of genuinely malformed packets. Do not infer an acceptable fix
by clearing TD, suppressing the two checks, padding a dummy DWORD or
fabricating SC completions. No such functional change was made here.

## Evidence locations

Under the giga build evidence directory:

- `capture-read/` and `capture-write/`: all original CSV/VCD/STP files,
  acquisition status, native decodes, exact-header correlations and masked
  predicate windows.
- `capcxl-read-control.miLJFF.tar.gz` and
  `capcxl-write-probe.djGIyn.tar.gz`: host logs and before/after registers.
- `connections.json`, `slack-gate.json`,
  `native-clock-unconstrained-gate.json`, `full-tx-register-gate.json`,
  `parser-clocks.tsv`, `predicate-clocks.tsv`, `drc-review.json`: distinct
  build/clock/timing/DRC qualification evidence.
- `evidence-sha256.txt`: artifact checksums. Original capture files also
  passed rsync content-checksum comparison through shu2/local/giga copies;
  directory timestamps alone differed after adding offline decoded files.

Selected small JSON results and checksum receipts are committed under
`docs/evidence/cfg_predicate_v11_20260920/`. Large raw captures and binary
images stay in the remote evidence directory; they are not embedded in Git.

## Acquisition contract

Use an exact-header-correlated TD=1 known-good configuration read as the
positive control, followed by one attested original-value Command write.
Wait for all nine actual PRE states, not merely queued acquisition requests.
Preserve partial exports if inactive collectors time out; do not treat them
as aligned negative evidence. Retain the full native RX, FIFO, CAM and TX
headers and real TX ready/SOP/EOP/data-valid handshakes.

Host ECRC generation/checking, AER and DPC must stay enabled. No host reboot,
flash, priority change or forced BAR assignment is authorized by this report.
On containment, stop endpoint accesses, save evidence, restore the previous
image by temporary stream as needed and use only the scoped recovery path.

The board data must distinguish which raw check changes before the error
register from stale state or a different header/data condition. Even a
length-check assertion would not independently prove the digest was absent
on the wire or establish a supported internal digest-stripping contract.
