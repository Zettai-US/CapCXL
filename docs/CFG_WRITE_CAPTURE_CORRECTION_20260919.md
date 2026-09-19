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
  --output diagnostics/native_cfg_parser_v5.stp
/opt/altera_pro/25.1/quartus/bin/quartus_sh \
  -t tools/create_cfg_parser_project.tcl
bash tools/build_native_cfg.sh logs/parser_cfg_fit_v3_20260919 \
  ia780i_parser_cfg ia780i_parser_cfg_bbrev1 \
  diagnostics/native_cfg_parser_v5.stp output_files_parser_cfg
```

Generators and build evidence directories refuse overwrite. Choose fresh names
for repeat runs and change the project STP assignment consistently. Generate a
write runtime definition with `tools/set_cfg_packet_trigger.py --probe
write-command` or `--probe write-aer`. First complete the endpoint attestation,
then arm capture, then consume that attestation with exactly one guarded write.
Do not run endpoint identity reads between arming and the write.

## Acceptance Still Required

Software regression currently has 158 tests, no failures and one skipped test.
Six Verilator suites pass, including coherent AVMM snapshots and the recorder's
clock-loss/reset tests. Quartus 25.1 and shu2's 23.1 runtime both parse the
request-filtered STP with zero errors and warnings. New-image synthesis has
zero errors (8,546 warnings), and all 13,600 requested capture inputs have exact
connected-port receipts. Fitter and board qualification are not implied by
these results.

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
