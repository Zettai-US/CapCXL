# Real configuration capture, 2026-09-18

## Result

The actual board read-control capture succeeded on the external SBR/AVMM path.
**A real configuration write matched to its PCIe completion has NOT been captured.**
No configuration writes, BAR assignments, DPC-disable operations, FPGA programming,
flash changes, priority changes or host reboots were performed in this run.

## Live capture

Restored USB-BlasterII access on shu2 by stopping the specific ordinary-user
jtagd daemon started during diagnosis and querying JTAG as root. Root enumerated
`AGIB023R18A(.|R0)` with ID `0x434BD0DD`. This was not an FPGA reset.

Used the exact STP and manifest paired with the existing standard-config image
from `/tmp/capcxl-standardcfg-20260918-1937`, not the subsequently modified repository
STP. All four collectors reported PRE before the guarded host read was issued.
The console subsequently reported one DONE and three TIMEOUT states. Exports
exist for all four instances, but **export success does not mean trigger success**;
the acquisition correctly exited with an incomplete-acquisition error.

At `2026-09-18T21:55:41Z`, lanxin2 performed one `f00.L` read of
`0003:01:00.0`, returning `00000000`. The endpoint was unbound.

| Observation | Actual value |
| --- | --- |
| cfg_path_3 native sample | 2048 |
| AVMM address | 0x200f00 |
| Byte-enable | 0x0f |
| read / write / waitrequest | 1 / 0 / 0 |
| readdatavalid / readdata | 1 / 0x0000000000000000 |
| Registered read offer, acceptance and response events | all 1 at sample 2049 |
| Root AER 104.L / 110.L / 130.L, before and after | all 0 |
| Root DPC 278.W, before and after | 1f00, trigger bit clear |
| Root Link 82.W, before and after | 3105, DLL active |
| Root PIO 27c.L, before and after | 00000001, unchanged; not cleared |

The AVMM bus and trace_detail field meanings are defined in
`rtl/capcxl_avmm_trace_detail.sv` in the remote repository. The export axis label
`time unit: ns` is NOT treated as a calibrated nanosecond timestamp. A coincident
read acceptance and response is not a raw CplD, its tag, or physical host receipt.

## Why the old standard probes cannot prove correlation

In the actual active generated wrapper `rtile_cxl_ip.v`, line 97876 terminates
`p0_cii_req_o` and line 97885 ties `p0_cii_override_en_i` to zero. Therefore a CII
request probe cannot be assumed to observe this image's standard-config traffic.

The separate `p0_pci_cfg_tag_o` interface is 3 bits (declaration line 7397;
connection line 96632). It must NOT be substituted for a captured PCIe tag.
Internal configuration ACK/status also must not be called a transmitted Cpl.

## New actual post-fit packet-node inventory

Executed `tools/inventory_native_cfg_packets.tcl` on giga against the final fitted
`ia780i_internal_cfg_bbrev1` database. Quartus 25.1 patch 0.36 succeeded with
0 errors and 126 warnings; this was a netlist query, not new timing signoff.

The resulting 6,224 physical-register rows have single-clock membership:
1,759 RX candidates, 1,963 TX candidates, 2,362 decode candidates and 140 response
candidates. The internal 3-bit configuration interface did not resolve to registers
under these patterns; that is not evidence that its combinational nets are absent.

Actual EHP RX header vectors exist with all 128 bits on each of segments 0..3.
Actual pdecode1 candidates include `p_tag0/1/2` (10 bits), `p_reqid0/1/2`
(16 bits), and `p_slcfgwr1`. These are promising instrumentation points, not
transaction-validated field semantics.

The selected native TX `pld_tx.tx_st_hdr_s0_i` and `s2_i` registers each retain
116 of 128 bits. Missing bits are 102..107, 110..114 and 127. No missing bits
were filled with guessed zeros, and no packet was decoded from this inventory.

The next image must fit upstream EHP RX headers/payload, standard write decode
and requester/tag fields, actual TX headers with verified constant-net resolution,
and the vendor-qualified TX handshake. It must pass a known-read positive control
before one guarded configuration write is permitted. Capture windows and independent
clock domains must remain explicit; an untriggered collector is not proof that a
completion was lost on the wire.

## Artifacts

- Local raw capture: `diagnostics/read-positive-2155/` (all CSV/VCD exports and session).
- Field/host receipt: `diagnostics/read-positive-2155/receipt.json`.
- Exact image-paired manifest: `diagnostics/read-positive-2155.manifest.json`.
- Host log, root before/after and dmesg: `diagnostics/read-positive-2155-host.tar.gz`.
- Actual post-fit candidate/clock evidence: `diagnostics/native_cfg_packets_20260918_2200.tsv`.
- Board originals: shu2 `/tmp/capcxl-standardcfg-20260918-1937/read-positive-2155/`.
- Netlist original: giga `/root/CapCXL-type3-mem-push/logs/native_cfg_packets_20260918_2200.tsv`.

The scalar CSV review's 5 unit tests passed. The capture contains 4,098 exported
rows with 1,014 unknown scalar values; unknown values are preserved, not zero-filled.
