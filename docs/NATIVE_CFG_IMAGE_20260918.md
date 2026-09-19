# Native configuration packet diagnostic image

## Status

RTL, synthesis, fit, multicorner STA, physical-register inventory, assembly, and
RBF conversion completed in the fresh v5 evidence directory. All nine collectors
have every requested input connected. Reported-slack review passed 691 records
with minimum slack 0.001 ns. All six unconstrained-path classes are zero. The two
TX collectors each resolve the same 1,852 requested aliases, and all 1,852 exist
as physical registers on the qualified native clock.

The image is a fitted diagnostic candidate, not a board-qualified image. The DRC
comparison retains 19 failed rule classes from the baseline. It adds no rule,
ignored assignment, or waiver, but 10 existing rule counts changed; among them,
CDC-50001 increased from 1,341 to 1,470 and CDC-50007 from 39 to 43. Therefore
`clean_drc` remains false. No FPGA programming, host reset, configuration write,
or hardware packet capture was performed by this build-validation round.

Project: `/root/CapCXL-type3-mem-push/ia780i_native_cfg.qpf`.
Revision: `ia780i_native_cfg_bbrev1`. Maximum parallelism: eight workers.
Evidence directory: `logs/native_cfg_fit_v5_20260918_2330/`.
Exact STP: `diagnostics/native_cfg_packets_v2.stp` and its adjacent manifest.

Images:

- `output_files_native_cfg/ia780i_native_cfg_bbrev1.sof`, 9.7 MiB,
  SHA-256 `f1344857821f797173ce9fe85936604ea7575160b49acff0b1847137972de563`.
- `output_files_native_cfg/ia780i_native_cfg_bbrev1_20260918.rbf`, 9.7 MiB,
  SHA-256 `5cc88300d18ecac8a7d5fa41e19f598b57d30f77d34316f6c3bf6c26b92475dd`.

## Passive full-width TX observation

The independently copied, plaintext `cxl_t3_2slice_intel_rtile_cxl_ast_2331_jq7ycoq.sv` wrapper instantiates
`capcxl_native_tx_observer` on `coreclkout_hip`. Every snapshot samples actual
native input/output ports unconditionally on the same rising edge. Nothing from
the observer feeds the protocol datapath, configuration responder, reset logic,
or ready/credit controls. The original wrapper remains untouched. A byte comparison
confirmed that removing only the marked observer block reproduces the original
wrapper byte-for-byte, including the helper module following the main module.
Original AST SHA-256: `bcf220f5f553b31215f8b5d26c4152f43d4c92da25fff19ac5e530e0d18f4e40`.

Full header registers are driven by all 128 actual bits per segment, including
true constant-driven bits. They are not reconstructed from the prior 116-bit
register inventory. The observer uses `preserve`, `noprune`, and `dont_merge`;
the tool must still prove that all requested bits exist as actual fitted native-clock
registers. These attributes follow the vendor's register-preservation mechanisms.
[Quartus signal preservation documentation](https://docs.altera.com/r/docs/683236/25.3/quartus-prime-pro-edition-user-guide/preserving-signals-for-monitoring-and-debugging).

| Snapshot | Width | Packing, low bits first |
| --- | --- | --- |
| hdr | 512 | segments 0, 1, 2, 3; each complete 128-bit native header |
| data | 1024 | segments 0, 1, 2, 3; each complete 256-bit native data |
| prefix | 128 | segments 0, 1, 2, 3; each native 32-bit prefix |
| control[3:0] | 4 | hvalid[0..3] |
| control[7:4] | 4 | dvalid[0..3] |
| control[11:8] | 4 | SOP[0..3] |
| control[15:12] | 4 | EOP[0..3] |
| control[19:16] | 4 | passthrough[0..3] |
| control[27:20] | 8 | two pvalid bits per segment, 0..3 |
| control[28..31] | 4 | ready, parity error, reset_status_n, dl_up |
| empty | 12 | three actual empty bits per segment, 0..3 |
| ready_history | 32 | bit 0 is ready at the most recently snapshotted edge |
| cycles | 64 | common HIP cycle reference, preserved across warm reset |

The 48-bit credit snapshot has header update count [5:0], header update [8:6],
header init [11:9], header channel [14:12], header init ACK [17:15], data update
count [29:18], data update [32:30], data init [35:33], data channel [38:36], and
data init ACK [41:39]. [47:42] are explicitly defined padding, not invented
header bits. Credit channel/type interpretation remains vendor-mode-dependent.

Snapshots are one HIP register stage after the actual ports. All six HIP collectors
record the same hardware cycle-reference bus so independently triggered RX/TX
windows can be aligned. CAM/SBR are separate clock domains, not a synchronized
end-to-end latency axis.

There is deliberately no `accepted`, `sent`, or `host_received` synthesis flag.
Actual TX ready behavior and credit update semantics require the active IP's
protocol rules; a same-cycle `hvalid && ready` is not physical-wire proof.
[Vendor TX interface description](https://docs.altera.com/r/docs/683501/25.1.1/r-tile-avalon-streaming-ip-for-pci-express-user-guide/avalon-streaming-tx-interface).

## Nine native-clock collectors

| Collector | Clock period | Trigger and retained data |
| --- | --- | --- |
| cfg_path_0 | 6.666 ns | internal standard read decode; requester/tag/address/response candidates |
| cfg_path_1 | 6.666 ns | internal standard write decode; same candidate vectors |
| cfg_path_2 | 2.222 ns | actual registered TX segment-0 hvalid; all 1,852 TX snapshot bits |
| cfg_path_3 | 2.222 ns | actual registered TX segment-2 hvalid; same full TX vectors |
| cfg_path_4..7 | 2.222 ns | independent EHP RX segment 0..3 hvalid; full header/data plus HIP cycles |
| cfg_path_8 | 8 ns | previously qualified external AVMM read control |

All are independent basic triggers, depth 4,096. An inactive segment need not
trigger for an individual transaction; an exported timed-out instance is not
successful packet capture. No functional TL-bypass or CII mode is changed.

## Required build evidence

Verified this round: the complete Python suite ran 131 tests, with 130 passing and
one skipped. It includes native packet topology, complete TX register review,
nine-collector qualification, and DRC comparison.
The v4 remote RTL simulation passed exact snapshots, true zero bits, invalid cycles,
and ready history. These results are not a substitute for actual fitted-bit or
timing checks. The original-wrapper byte comparison also passed before launching
v4; all source hashes were rechecked before launching v5. The isolated QSF uses
the instrumented AST wrapper in the AST library,
with the unused generic wrapper restored to its original source.

At 22:51 UTC, lanxin2 was reachable with uptime one day, 18:59; giga's configured
SSH endpoint `108.181.27.85:6009` accepted TCP but failed SSH banner exchange.
That establishes an access failure, not its cause. No OOM, host reboot, or remote
compiler termination is inferred from the failed connection.

After giga returned, no old compiler remained and v5 was restarted under `nohup`.
It completed from 23:27 UTC through 00:22 UTC with a maximum of eight workers.
Pre- and post-assembly source hash checks passed.

`tools/build_native_cfg.sh` runs the observer RTL simulation, exact-width synthesis
gate, every-input connectivity review, fitter, multicorner STA, native acquisition
clock/unconstrained-path review, and physical full-TX-register review. Missing
constant-driven header registers fail the gate instead of being filled with zeros.
Source hashes are checked before/after assembly. SOF/RBF generation is separate
from DRC review and board qualification.

The initial early synthesis was intentionally stopped to add the shared HIP cycle
reference. Its logs remain in `logs/native_cfg_fit_20260918_2210/`; it is not the
final image's evidence. Neither build programs the FPGA, resets a host, changes
flash priority, assigns BARs, or issues configuration writes.

The subsequent v2 synthesis was stopped after Quartus warning 21774 rejected
output-port declaration initializers. The final observer instead uses an explicit
initial block for the cycle reference and ready-history registers. Its actual
simulation passed in the earlier attempts; final qualification receipts must come
from the v5 evidence directory, not those stopped builds.

The v3 synthesis then detected partially connected TX collectors: only their
clocks connected. The similarly named `rtile_cxl_ip.v` file is not the active
wrapper at the probed hierarchy. That failed build was stopped and retained.
The final v4 project instead instruments the active AST wrapper, restores the
unused generic wrapper to its original file, and puts the observer in the AST
library. No partially connected build is eligible for fitting/assembly.

Board qualification must subsequently use this exact STP/image pair, a guarded
known-read positive control, and then one authorized guarded write. Matching must
use observed requester/tag, actual header layout, completion status, and retained
cycle windows, not host return status or an internal three-bit token.
