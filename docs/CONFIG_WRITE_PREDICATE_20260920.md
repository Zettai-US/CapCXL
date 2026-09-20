# Configuration-write malformed predicate: fitted-cone investigation

## Result and limits

The v10 fitted design now has a reproducible, read-only connectivity trace
from `gti1|pp_qc_hdr[135]` through its physical D-input LUT to register
boundaries. This identifies five physical input branches, NOT their Boolean
function, polarity, or the branch that fired on the board. No FPGA functional
repair, new board capture, or successful standard configuration write is
claimed by this investigation.

Host ECRC generation/checking, AER, and DPC were not changed. No host reboot,
FPGA stream/flash, BAR override, packet mutation, or ECO commit occurred.
The v10 SOF hash remains
`b10ff31eb5e5efe8c9dc60b55f4bec93444c52d8004dddcff15f3c2f81595659`.
The earlier restored CEU board state was not re-tested in this netlist-only run.

## Physical D-input branches

The observed driver is `gti1|i338~32|combout`, driving
`gti1|pp_qc_hdr[135]|d`. The register's `sclr` path is separate.
Names below are physical names from this fit, not portable RTL probe aliases.
Synthesis may combine conditions inside a named LUT; do not infer an OR gate
or an error's polarity from its name.

| LUT input | Observed source (common hierarchy omitted) | Boundary nodes |
| --- | --- | ---: |
| dataf | gtihdrchk1/local_tlp_prefix_unsptd~0xsyn/combout | 10 |
| datae | gtihdrchk1/encoded_error_type[0]~5xsyn/combout | 282 |
| datad | RX FIFO cmb_rx_eop~SynDup/q | 1 |
| datac | gti1/rx_payload_len_err~1xsyn/combout | 58 |
| dataa | gti1/rcv_malf_data_phase~0/combout | 25 |

Counts are physical timing-node boundaries, not unique logical bits. All five
queried branches reach register boundaries without unresolved terminal nodes.
This is completeness within the queried timing graph, not proof that all
functional inputs or constant values have been recovered.

The length-named branch reaches all 16 `cmb_rx_data_dw_valid` bits, SOP/EOP,
current/registered header bits 6, 7, 16, 17, 23, 24..31,
`tlp_length_cnt_q[10:0]`, and a feedback boundary named `pp_qc_hdr[135]`.
The data-phase-named branch reaches the same 16 data-valid bits, SOP/EOP,
and current/registered header bits 6, 7, 23.

For the byte-reversed CAM header already correlated with native RX, bit 23
maps to TD; bits 16..17 and 24..31 map to Length. This establishes that both
TD and length-related inputs participate in the queried cone. It does not
establish which internal representation includes a digest or that the wire
packet was missing one. The exact LUT predicates remain unavailable.

## Why an equation was not obtained

The supported `get_lutmask_equation` query was tried against the final fitted
design, without committing any ECO. Quartus rejected protected-source LUTs:

> Error (22327): ... is from an encrypted source file. LUT-mask will not be reported.

That failed query is retained as `logs/predicate_query_v10_20260920b.log`;
it is not a passing verification run. The earlier `...20a.log` also records
unavailable legacy `get_netlist_*` commands and a missing `cmdline` Tcl package
in the Fitter/Signal Tap SDC loading context. No attempt was made to circumvent
IP protection. The committed tool uses supported TimeQuest connectivity
queries only and does not call the LUT-mask or ECO APIs.

## Next discriminating acquisition

Retain the v10 native RX/FIFO/CAM/header/tag and true TX handshake collectors.
Add same-CAM-clock observations of the four check-logic branches above,
the D-driver output, `pp_qc_hdr[135]`, `tlp_length_cnt_q[10:0]`, and the
registered header selection inputs. Capture the register clear and relevant
SOP/EOP/data-valid signals in the same window. Re-resolve physical nodes after
any synthesis and verify every fitted tap; generated LUT names cannot be
silently reused as stable aliases. Acquisition timing and CDC checks remain
required before stream.

Use a known-good TD=1 configuration read and one guarded original-value
Command write, leaving host ECRC enabled. Correlate the exact request header
and tag, then inspect the branch values BEFORE the rising error bit. The
current capture does not contain these branch values or counter state, so it
cannot distinguish a fresh length/digest failure from feedback state or the
other header/data checks. No absent value is treated as zero.

A vendor-supported simulation is still needed to assign error semantics:
vary legal payload length, digest presence/validity, SOP/EOP, segmentation,
and stalls; confirm acceptance of legal requests and rejection of malformed
ones. No licensed compatible simulation executable was found in the locations
checked on giga in this run. This does not prove none exists elsewhere.
Blind TD clearing, discarding malformed status, or fabricating success Cpl
remains prohibited.

## Reproduction and validation

Run on giga in `/root/CapCXL-type3-mem-push` (Tcl 8.6 or later):

```sh
LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat \
  /opt/altera_pro/25.1/quartus/bin/quartus_sta \
  -t tools/inventory_cfg_predicate_cone.tcl \
  ia780i_receive_cfg_v10 ia780i_receive_cfg_v10_bbrev1 \
  logs/predicate_cone_NEW
python3 tools/summarize_cfg_predicate_cone.py logs/predicate_cone_NEW
python3 -m unittest discover -s tools -p 'test*.py'
```

The inventory refuses to overwrite evidence, requires exactly one seed,
records disabled arcs without following them, stops at registers/ports, and
caps traversal at 5000 nodes. Its completion receipt marks graph traversal,
not a passing tool exit or hardware validation; also check the Quartus log.
The summarizer separates D and register-control paths and accepts a distinct
feedback node with the same physical register name. It rejects missing enabled
edge endpoints, duplicate IDs, count mismatches, and incomplete receipts.

Live result `logs/predicate_cone_v10_20260920c.log`: 2741 nodes, 3716 edges;
Quartus exit 0, 0 errors, 126 warnings, elapsed 38 seconds. These warnings are
not waived or treated as production timing signoff. Tests: 208 run, no failures,
1 existing skip, including 7 new diagnostic-tool tests. The first local test
attempt used macOS Tcl 8.5 and failed on `try`; the passing suite ran on giga.

Raw evidence remains on giga under `logs/`:

| File suffix, prefix predicate_cone_v10_20260920c | SHA-256 |
| --- | --- |
| .nodes.tsv | 29a59caf688ed81b0df98499c6eaa6a1be58deb23babfc491d7910999a07ef03 |
| .edges.tsv | 3b588f7917f0c5b92273b7ac8dda9b0150dd01aac821f74be3151759d8fb1c9f |
| .complete | bb609c23b69bb3bf7bc511da1b5b80061eb3566ddf5e3fa34515d4474713483e |
| .summary.json | e47f2cf7bc02c9677d9b3ff07066eba334a8e18cb57f2fb04d5f5c8da4e63f31 |

The earlier board observations and their separate limitations remain in
[the receive-path report](CONFIG_WRITE_RECEIVE_PATH_20260920.md).
