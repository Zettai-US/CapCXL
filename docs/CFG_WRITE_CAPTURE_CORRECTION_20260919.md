# Standard configuration-write capture correction

## Finding

The earlier EHP capture is **not** a request-matched capture of either guarded
PF0 write. On shu2, the receive event in
`/tmp/capcxl-cfg-completion/capture-native-rx0-write-20260919T0622Z/cfg_path_4.csv`
has this native header:

```
44008001 00003c0f 01010010 00000000
```

Its Type-0 configuration-write target is `01:00.1`, offset `0x010` (BAR0),
requester `0000`, tag `3c`, length one DWORD, first BE `f`, last BE `0`.
This is not `01:00.0/0x104` or `01:00.0/0x004`. It is consistent with
enumeration traffic, but the originating host task has not been proven.

The host-side Command and AER controls did enter DPC. However, this unrelated
EHP event cannot locate where those specific requests stopped. In particular,
the older claim that the guarded PF0 write was observed at EHP is withdrawn.
No absence of application RX is used as evidence that internal configuration
dispatch failed: configuration can be handled inside the imported CXL IP.

The prior successful read positive control remains useful: the request header
`04008001 00005a0f 01000000 00000000` and completion header
`4a000001 00000004 00005a00 00000000` have matching requester/tag. The new
decoder regression uses both this read and the unrelated write.

## Repairs

- `capcxl_g5x8x2_top_cfgtrace.sv` now connects both AVMM statistics sources to
  the snapshot request/ack toggle protocol, matching the main top-level.
  Previously its newly required ports were left disconnected.
- The parser diagnostic keeps all four native EHP receive collectors and adds
  the adjacent multi-segment/parser input, dispatch and output control/header
  registers. Full payload remains observable at EHP and parser input/dispatch.
- Each receive collector has 35 basic-trigger inputs: hvalid, Fmt/Type, BDF,
  and configuration offset. Runtime files independently select PF0 ID read,
  exact-value Command write or the zero-mask AER write without changing inputs.
- Trigger expressions use explicit AND operators. Actual Quartus STP parsing
  caught the initial missing-operator warning, which the build gate now rejects
  even if Quartus otherwise reports success.
- Post-fit checks must verify every new parser alias and physical duplicate
  against its acquisition clock. A connectivity-only inventory is not timing
  qualification or evidence of a transaction.

## Reproduction On Giga

Use the existing qualified native diagnostic baseline and licensed generated
Intel dependencies in `/root/CapCXL-type3-mem-push`; these are not redistributed
as vendor RTL in Git. The parser project is separate from the native baseline.

```sh
python3 tools/extend_cfg_parser_stp.py \
  --stp diagnostics/native_cfg_packets_v2.stp \
  --manifest diagnostics/native_cfg_packets_v2.manifest.json \
  --inventory logs/cfg_ingress_edges_v4_20260919.tsv.registers.tsv \
  --output diagnostics/native_cfg_parser_v7.stp --align-tx-to-rx0
/opt/altera_pro/25.1/quartus/bin/quartus_sh \
  -t tools/create_cfg_parser_project.tcl \
  ia780i_parser_cfg_v7 ia780i_parser_cfg_v7_bbrev1 \
  diagnostics/native_cfg_parser_v7.stp output_files_parser_cfg_v7
bash tools/build_native_cfg.sh logs/parser_cfg_v7_next_fit \
  ia780i_parser_cfg_v7 ia780i_parser_cfg_v7_bbrev1 \
  diagnostics/native_cfg_parser_v7.stp output_files_parser_cfg_v7
```

Generators and build evidence directories refuse overwrite. Choose fresh names
for repeat runs and change the project STP assignment consistently. Generate a
write runtime definition with `tools/set_cfg_packet_trigger.py --probe
write-command` or `--probe write-aer`. First complete the endpoint attestation,
then arm capture, then consume that attestation with exactly one guarded write.
Do not run endpoint identity reads between arming and the write.

## Acceptance Still Required

Software regression before the TX-trigger change had 165 tests, no failures
and one skipped test (`logs/parser_python_regression_v9_20260919.log`).
The final full regression, including TX request-trigger switching and clock
audit aggregation, has 168 tests, no failures and one skipped test
(`logs/parser_python_regression_v10_20260919.log`).
Six Verilator suites pass, including coherent AVMM snapshots and the recorder's
clock-loss/reset tests. Quartus 25.1 and shu2's 23.1 runtime both parse the
request-filtered STP with zero errors and warnings. New-image synthesis has
zero errors (8,546 warnings), and all 13,600 requested capture inputs have exact
connected-port receipts. Fitter completed with zero errors, but multicorner
timing failed: HIP setup slack is -0.140 ns, TNS -4.902 ns, 87 failing endpoints
at Slow vid2 100C. The critical path is parser3 `rcrb_detected_o`, through
RCRB start/end address arbitration and parser2's address comparator, to a
retimed Hyper-Register. This is an internal functional path, not merely a
debug-register endpoint. It has not been proven to cause the failures on the
older, timing-qualified board image.

The build stopped before assembly; no RBF from this fit was generated or
streamed. No false-path exception or relaxed HIP clock was introduced.
Evidence is in `logs/parser_cfg_fit_v3_20260919/`, especially `slack-gate.json`
and `ia780i_parser_cfg_bbrev1.sta.rpt` (critical path at line 77250).

A separate post-fit audit checked all 5,538 added parser aliases and rejected
12 missing register aliases: `rx_st_hdr_mrrip_c[0]`,
`rx_st_hvalid_mrrip_c`, and `rx_st_sop_c` in each parser segment. All other
aliases and their matched physical copies passed the clock/period check.
The checker now inventories registers once and reports all failures without
weakening rejection. The generator excludes these three combinational/merged
aliases while retaining registered stage outputs. Generated candidate
`diagnostics/native_cfg_parser_v6.stp` has 5,526 added aliases and passes
Quartus's STP parser (zero errors/warnings). It is **not fitted or board
qualified**; removing probes does not inherit the old fit's qualification.

The write probe also now waits for its log writer before archiving, so the
archive includes the final containment/exit messages.

Candidate v7 additionally fixes the TX acquisition blind spot reproduced below:
both full-width TX observers use the exact RX0 request as their trigger. Their
1,852 data bits are unchanged; the 35 request-filter pins are trigger-only,
not synthesized TX-header replacements. Runtime `read-id`, `write-command`
and `write-aer` selection updates the TX filters as well as all four RX filters.
Old TX-valid triggers are cleared from the presentation metadata. The v7 read
and Command-write STPs both passed Quartus 25.1 parsing with zero errors and
warnings. V7 has not been synthesized/fitted or streamed. This profile only
qualifies TX windows for requests on RX segment 0, while sampling every native
TX segment. Other RX lanes and completion beyond the post-trigger window must
not be reported as covered.

`decode_cfg_native.py` preserves adjacent parser headers as raw values rather
than assuming an encrypted vendor format. `correlate_cfg_native.py` separately
checks selected BDF/offset/type, requester/tag, frame controls, and whether the
TX capture window covers the request. Do not combine captures from different
FPGA epochs or capture sessions. The tool never certifies physical-wire or
host receipt from an offered native header alone.

1. Exact tap connections, fit, all-corner timing, parser-clock validation and
   source/image hashes must pass before temporary stream loading.
2. On the new image, match a known-good PF0 ID read to its native TX completion
   and verify the host result while DPC stays clear.
3. Match the controlled PF0 write by BDF/offset/type, then follow its actual
   requester/tag through parser, config decode and completion generation/TX.
4. An absent completion in a finite capture window is not proof that no later
   completion occurred. TX ready alone is not physical-wire or host-receipt proof.

This work does not yet certify configuration-write completion, BAR accesses,
CEU authorization, or CXL.mem. No host reboot, flash write or priority change is
part of this investigation.

## New Board Reproduction

After rejecting the new fit, the previously timing-qualified native diagnostic
RBF was temporarily streamed on shu2 (SHA-256
`5cc88300d18ecac8a7d5fa41e19f598b57d30f77d34316f6c3bf6c26b92475dd`).
Scoped recovery on lanxin2 restored DPC `1f00`, link `3105`, endpoint
`0ddb8086`; evidence is `/tmp/ia780-dpc-reinit.1HGpBY`.

The first read session captured five PF1 configuration reads at offsets
0/4/8/c/10 and five successful CplD headers with matching requester/tag,
200--202 HIP cycles apart. This is useful live RX/TX activity, **not** a match
for the guarded PF0 ID read. The host's PF0 ID read did return `0ddb8086` with
DPC clear (`/tmp/capcxl-read-control.PjAb1h.tar.gz`). These are separate facts.
Read-only strace A/B of default setpci and `setpci -r -A linux-sysfs`, targeting
only the Root Port, opened only the Root Port's config node. It did not prove
that those checks caused the extra PF1 traffic.

The subsequent write session did capture the exact intended request:

```
Header:       44008001 0000a203 01000004 00000000
Type/target:  CfgWr0, 01:00.0, offset 0x004
Requester:    0000
Tag:          a2
Length/BE:    1 DW, first BE=3, last BE=0
RX cycle:     232053814878
RX controls:  hvalid=dvalid=SOP=EOP=passthrough=1
```

This matches the host's single `04.W=0000` exact-value Command write. The
host probe immediately observed DPC `1f09`, link `1015`, AER uncorrectable
status `00004000`, and RP PIO status `00000005`, then stopped endpoint access.
The complete log was archived in `/tmp/capcxl-write-probe.vCDWws.tar.gz` on
lanxin2. No write retry was issued.

Native TX collectors exported zero active-header events. The correlator finds
one selected request and no matching TX, but explicitly reports
`tx_window_covers_request=false`: the timed-out TX buffers do not retain the
request's time window. Thus this proves the write reached EHP and reproduced
host containment, **not** its exact internal loss point or universal absence
of completion. Parser-stage tracing still requires a qualified new image.

Raw session on shu2:
`/tmp/capcxl-cfg-completion/capture-command-control-20260919T2051Z/`.
The directory label is an identifier, not a cross-host clock synchronization
claim. SHA-256 receipts:

```
1bddb40777a93a6538459d8ba86b9eeec415d8b736577b0cd2da47ee15af1cb5  cfg_path_4.csv
e333cc0c1a8defda528b32d69079f7e20d86263bdc227da0cabc9dc8b35495d7  cfg_path_2.csv
f16c5302db5ffeb437be44d07449a13f76d52034339c8a6f1fa5f7d5bd0bf888  cfg_path_3.csv
8cc63b99f720aface2bb22824e3ea7939b81386a1aa62e3f7ae1cc95624989b4  /tmp/capcxl-command-2051-correlation.json
```

After capture, the original compact CEU trace image was restored by temporary
stream (SHA-256
`7cfc1163132237f8b0254d2628ae07d3acdc6d8a818a6202b9647997cb2b2758`).
Scoped recovery `/tmp/ia780-dpc-reinit.jwnNVx` verified DPC `1f00`, link `3105`
and endpoint ID `0ddb8086`. No reboot, flash operation, or priority change was
performed. This leaves the board accessible, not configuration-write fixed.
