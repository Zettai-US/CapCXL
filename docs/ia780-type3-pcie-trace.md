# IA780 Type-3 PCIe/CXL.io fault recorder

This diagnostic revision is separate from the previously completed memory-only build.
The original image passed compilation, not successful endpoint enumeration.
It adds no PCIe traffic, changes no reset acknowledgements and disables no AER
or DPC protection. The debug aperture is read-only and accessed only on explicit
JTAG commands. A debug timeout locks out further reads until FPGA reconfiguration.

## Build and access

```bash
bash tools/build_ia780_type3_trace.sh --full
# Programming is a separate, explicitly authorized step.
/opt/altera_pro/25.1/quartus/bin/jtagconfig
# device-index is zero-based within the selected cable, not a PCIe BDF.
quartus_stp -t tools/dump_pcie_trace.tcl '<cable-name>' 0 /tmp/baseline.txt status
quartus_stp -t tools/dump_pcie_trace.tcl '<cable-name>' 0 /tmp/trace.txt arm
# Reproduce one host configuration scan, then dump without clearing PCIe faults.
quartus_stp -t tools/dump_pcie_trace.tcl '<cable-name>' 0 /tmp/trace.txt dump
python3 tools/decode_pcie_trace.py /tmp/trace.txt -o /tmp/trace.json
# After synthesis: check the actual netlist and diagnostic SDC collections.
LM_LICENSE_FILE=/opt/altera_pro/25.1/lic_qsim_24_any.dat \
  quartus_sta -t tools/check_pcie_trace_constraints.tcl
```

Virtual JTAG instance 42, 8-bit instruction register: IR1 writes a 32-bit word
address, IR2 reads a 32-bit word, IR3 applies control bits (bit0 freeze, bit1
rearm), IR4 requests one hard-IP debug read at the provided 32-bit address.
Do not send another control command before its acknowledgement; IR4 refuses
another read while a previous request is pending. Use only documented, safe IP
debug addresses: read-to-clear registers may have side effects even without writes.
No LTSSM register address is assumed or fabricated in this revision.

## Visibility and causality

### Configuration request to completion

The active memory-only QSF uses the Type-3 IP under
`/root/cxl_mem_expansion_0.3.1/source/ip/agi27dk_q24.3.1/cxl_type3/2slices/cxl_t3_2slice`,
not the older Type-2 example retained in this repository. Quartus reports the
internal `cxl_memexp_sip_inst|cxl_io_cfg_inst` hierarchy. Its `cxl_io_cfg.sv`
source is vendor-encrypted. The normal configuration path therefore includes
this soft configuration block; the application bridge is not its replacement.
Exact per-register ownership and internal ready/valid latency require the
vendor interface documentation or an accessible post-synthesis SignalTap node.

The matching example's `source/docs/CXL_Memory_Expansion_UserGuide_0.3.1.pdf`
section 2.3.1 and its unencrypted `cxl_type3_intf_wrapper.sv` establish two
additional configuration paths outside application AVST:

```text
PF0 compliance configuration/BAR0
  -> ip2cafu_avmm -> pf0_ccsr_wrapper in the reference design
  -> capcxl_cafu_avmm_router in this CapCXL build -> cafu2ip response
PF1 user configuration/BAR2
  -> ip2csr_avmm -> pf1_ucsr_wrapper in the reference design
  -> removed security/control branch in memory-only CapCXL -> csr2ip response
```

Do not infer PF number from the substring `csr` in a port name: the reference
wrapper connects PF0 compliance to CAFU, PF1 user CSR to `ip2csr_avmm`.
The PF1 reference maps configuration reads with address bit21 set and returns
zero at `0x200e00` to terminate the example's extended capability chain.
CapCXL memory-only mode currently ties `csr2ip_avmm_readdatavalid` permanently
low with waitrequest low, and likewise never returns removed CEU/SAT read
valid. Such an accepted read cannot complete on those external interfaces.
This is a concrete RTL response-contract problem, but is not yet proven to
be the cause of the observed root-port timeout: the failing address/PF must
be captured, and the diagnostic image does not change these responses.

`tools/trace_host_pci_config.bt` is a temporary, read-only host kprobe trace
for byte/word/dword configuration read entry/return. It records raw bus
pointer, devfn, offset, return status/value and software-call duration without BTF. Bus pointers
are correlation IDs, not BDFs. It excludes idle-thread IRQ reads and tracks
nested reads per thread; interrupted or detached calls may lack a return.
The duration includes tracing overhead and software/host-controller work;
status zero alone does not establish valid returned register contents or FPGA
completion latency. Run only for the short reproduction window:

```bash
sudo timeout -s INT 30 bpftrace tools/trace_host_pci_config.bt \
  > /tmp/pci-config-reproduction.log 2>&1
```

The HPS register-map PDF's `PCIE_LINK_STATUS_0` describes the example's SSD
root ports, not a verified CXL endpoint hard-IP debug-aperture address. Do not
feed that HPS address to the JTAG debug-read command.

The inspectable forwarded-request path in `rtl/capcxl_cxl_io_bridge.sv` is:

```text
IP application RX AVST, four lanes
  -> u_rx_side: header/data merge and buffering
  -> rx_hdr_reordered: application DWORD representation
  -> u_pf_checker: request routing
       -> u_default_config: unsupported forwarded request -> UR completion
       -> u_pio: BAR/PIO request -> PIO completion
  -> u_tx_tlp_fifos: completion queues and credit arbitration
  -> IP application TX AVST, gated by TX ready
  -> IP internal transmit path -> link
```

The last arrow is not a wire-level observation. A generated completion may
still wait in the completion FIFO. The vendor scheduler requires more than
3 completion-header credits for the unsupported-request queue, or more than
4 header and 6 data credits for the PIO completion queue, plus IP TX ready.
Use words54-63 and the native TX offers to distinguish routing, generation
and application-side transmit progress. Do not change UR to successful
completion merely to prevent a timeout: that would fabricate configuration
register contents.

`tools/test_cxl_ur_completion.sv` checks CfgRd0/1 and CfgWr0/1 responses in the
actual unsupported-request block, including requester ID, 10-bit tag, UR
status and posted-request suppression. It does not test the encrypted normal
configuration responder, the complete bridge, or physical enumeration.

The 256-entry ring records all four native RX and TX application headers in
the same entry, plus handshake, credits, app-error offers, hard-IP AER header/
flags, quiesce, CXL-reset outputs, internal resets and memory status.
The dedicated PERST pin cannot also drive fabric logic on this R-Tile device.
Its recorder bit is unavailable, held zero, and excluded by the word53 mask.
Physical PERST/nCONFIG correlation therefore needs external capture or a
separately wired GPIO; this revision does not silently bypass the HIP reset.
Events are sparse before triggering; an idle sample is recorded every 4096
capture cycles. After the first auto trigger, 32 additional capture cycles are
recorded and then the ring freezes. Manual freeze stops immediately. Ring
overwrite is deliberate; it retains the latest 256 entries, not an unlimited trace.

Capture uses the existing CXL.io bridge clock (`ip2hdm_clk`). A separate
`refclk4`/USER_CLK supervisor records reset falling edges and capture-clock
loss even if that bridge clock stops. The watchdog arms only after observing
a capture heartbeat; it expires after 4096 reference cycles without a change.
It is not a true PCIe link/LTSSM monitor. Existing `p0_link_up`/`p1_link_up`
remain legacy PLL/reset indicators and must not be treated as Data Link Active.

JTAG operates independently of PCIe/BARs. A clock-lost dump can read stable
memory even without a freeze acknowledgement, but a resumed clock can overwrite
it: require a frozen dump for signoff. Multi-bit metadata is only authoritative
after freeze/clock-loss settling; the dump refuses an ordinary live ring.
Reference and capture timestamps are different clock domains with different
origins. Reference reset observations include synchronizer latency; do not
directly subtract them from capture cycles or assume a fixed frequency.

Hard-IP-internal configuration requests/completions and internally generated
ERR messages may not traverse application AVST. A missing AVST packet is not
proof the wire packet was absent. True LTSSM/DLActive requires the vendor debug
register map or an R-Tile internal SignalTap probe, not the legacy link outputs.
AER output direction/valid semantics must be checked against this IP revision
before identifying a captured AER message as an endpoint-originated ERR_FATAL.

For one reproduction, save host DPC status, RP PIO status, AER status/header,
endpoint configuration failure and the FPGA ring before any W1C clearing.
Distinguish endpoint reset/clock loss preceding a request timeout, malformed
packet/error signalling preceding host isolation, and host isolation preceding
the endpoint's reset. A latched DPC bit alone does not establish which came first.
SMART/Montage on the same host are useful A/B baselines; CXL1.1 firmware
initialization remains a hypothesis until those transaction sequences are compared.
Missing CEDT concerns later Linux CXL memory discovery, not this packet recorder.

## Verification boundary

Recorder simulation covers simultaneous RX/TX lanes, ring wrap, automatic and
manual freeze, reset-history retention, stopped capture clock, control
acknowledgements, debug waitrequest/zero-latency completion and timeout lockout.
Decoder unit tests and a mocked Quartus JTAG dump/decode round trip pass.
Quartus 25.1 analysis and elaboration succeeds with the JTAG endpoint present
and the history array extracted as RAM. These checks are not routed timing
signoff, a completed diagnostic SOF, or a physical JTAG/PCIe capture test.

## Entry layout (64 little-indexed 32-bit words)

| Words | Contents |
| --- | --- |
| 0-1 | Capture cycle counter, low word first |
| 2 | Events bits7:0, first-cycle trigger inputs bits15:8 |
| 3 | Reset levels: PERST, HDM reset, warm, cold, PLL lock, SIP warm |
| 4 | RX hvalid/sop/eop/dvalid/passthrough/pvalid, TX ready bit24 |
| 5 | TX hvalid/sop/eop/dvalid/pvalid, app-error valid bit20/ready bit21 |
| 6-21 | RX native 128-bit headers, lane0 through lane3, low word first |
| 22-37 | TX native 128-bit headers, same layout |
| 38 | RX BAR bits11:0, PF number bits23:12 (3 bits per lane) |
| 39-40 | Offered app-error header, info bits13:0/function bits16:14 |
| 41 | AER flags (bit0 correctable-valid, bit1 uncorrectable-valid, bit2 SERR) |
| 42-45 | AER metadata and native 96-bit header |
| 46-49 | Raw TX/RX header/data credit update/count/init/ack |
| 50 | EMIF status and PF memory-access/bus-master enables |
| 51 | Quiesce/reset outputs bits3:0, TX stall counter bits19:4 |
| 52 | Bus/device number and auxiliary status |
| 53 | Reset observation validity mask, bits1-5 set; PERST bit0 unavailable |
| 54 | Bridge stage flags bits0-15, completion header credits bits28:16, simultaneous UR/PIO bit29, CA input bit30, TX ready bit31 |
| 55-58 | Merged RX header, byte-reordered into the application's low-DWORD-first representation |
| 59-62 | Generated completion header before TX DWORD reversal; UR wins if both UR and PIO are valid |
| 63 | Merged RX count low16; generated-completion cycle count high16; both wrap and reset with the bridge |

Word54 bits0-15 are merged RX header/data valid, passthrough, UR input valid/
ready, UR completion valid, PIO credit-ready, PIO input valid/ready, PIO
completion valid, posted FIFO empty/almost-full, nonposted FIFO almost-full,
bridge reset released, UR header-credit threshold (>3), and PIO data-credit
threshold (>6). Event bit7 captures active bridge stages. A generated completion
is only an offer into the vendor TX FIFOs, not proof it reached the wire.

`intel_cxl_default_config` builds UR completions for unsupported forwarded
requests; it is not a successful PCIe configuration-space register responder.
The vendor CXL soft wrapper includes encrypted logic, so this application's
trace does not establish ownership of every configuration-space offset.
The decoder identifies CfgRd0/1, CfgWr0/1, target BDF/register offset, 10-bit
tags and completion status only on the explicitly reordered application
headers, never by guessing the native AVST header byte order. Matching a tag
requires the requester ID as well; the 16-bit counters are not latency measures.
For application TX completions, the decoder inverts the explicit DWORD
reversal in `capcxl_cxl_io_bridge.sv` before the vendor FIFO; it does not apply
that transformation to arbitrary RX/native headers. `ready_high_at_offer`
reports a sampled signal, not confirmed wire transmission. The matching IP's
backpressure timing must be checked before interpreting it as acceptance.

Metadata 0x10000 signature `43545243`, 0x10001 version1, 0x10002 words64,
0x10003 depth256, 0x10004 state (frozen bit0, triggered bit1, clock-lost bit2),
0x10005 next write slot, 0x10006 valid count, 0x10007 first trigger reason,
0x10008-9 first reset-fall reference cycle, 0x1000a falling-edge mask,
0x1000b current reference-domain levels, 0x1000c-d first clock-loss reference
cycle, 0x1000e debug state (busy/timeout/valid/pending bits0-3), 0x1000f debug
result, 0x10010 rearm pending bits0-1 (capture/reference domains).

Metadata 0x10011-14 (PF0 CAFU) and 0x10015-18 (PF1 CSR) contain, respectively,
last accepted read, accepted read count, read-response beat count and last
accepted write. Address words contain seen bit31, byteenable bits29:22 and
22-bit AVMM address bits21:0. Counts wrap at 32 bits and start at configuration
POR; recorder arm and observed PCIe/interface reset do not clear them.
These are AVMM transactions, not physical PCIe completion counts or latency.
The scan-domain bus is sampled through two stages; the dump tool requires
unchanged snapshots before and after the dump, and leaves a `.partial` file
rather than promoting an unstable capture. Dump only after configuration
traffic is quiescent. Old version1 dumps without these optional words remain
decodable.

Diagnostic POR is released synchronously in each clock domain. Observed PLL
lock/reset levels are synchronized before capture; their edge timestamps thus
include synchronization delay. Targeted SDC exceptions cover only first-stage
observations and asynchronous POR into reset-release flops, not functional CXL
data paths or second-stage timing.

Auto trigger reasons: bit0 app error, bit1 IP uncorrectable/SERR, bit2 reset
fall, bit3 TX header stalled 1024 capture cycles, bit4 manual freeze, bit5 clock
lost (recorded on capture-clock resume), bit6 CXL reset error.

## Programming the diagnostic image

Build on giga with eight workers and keep the original memory-only SOF:

```bash
cd /root/CapCXL-type3-mem-push
bash tools/build_ia780_type3_trace.sh --full
/opt/altera_pro/25.1/quartus/bin/quartus_pfg -c \
  output_files_type3_trace/ia780i_type3_trace_bbrev1.sof \
  output_files_type3_trace/ia780i_type3_trace_bbrev1.rbf
sha256sum output_files_type3_trace/ia780i_type3_trace_bbrev1.{sof,rbf}
```

JTAG programming uses SOF, not the BMC RBF. On the cable host, use a programmer
that supports this device and SOF version; Quartus 25.1 is the preferred match.
Identify the actual cable and chain position before replacing placeholders:

```bash
jtagconfig
quartus_pgm -m JTAG -c '<cable-name>' \
  -o 'p;/absolute/path/ia780i_type3_trace_bbrev1.sof@<chain-position>'
```

The programming chain position is one-based; the dump script's device index
is zero-based. Programming replaces the FPGA configuration, drops its PCIe
link, and erases the recorder. Obtain explicit permission and quiesce any
users before executing it. Programming and host reset/recovery are separate
operations; do not reboot, perform SBR, or disable DPC as a side effect.

On shu2, the USB device is writable only by root. A root 23.1 `jtagconfig`
query discovers `USB-BlasterII [1-6]`, IDCODE `434BD0DD`, with one
`AGIB023R18A(.|R0)` device: programming position 1, dump index 0. Discovery
does not validate programming a 25.1 SOF with the older programmer.

The user's BMC tools are in Docker container `929`. USB discovery there
identifies IA-780I serial `9100125`, BMC `1.3.1-6`, `Configured Normal`.
`current` reports `ia780i_type3_mem_bbrev1.rbf`; `table` shows priority 0.
The container's `stream --help` accepts one RBF filename. Once the built RBF
has been copied to shu2 and its hash verified, the temporary-load command is:

```bash
# On shu2; run only with explicit permission after quiescing the card.
sudo docker cp /tmp/ia780i_type3_trace_bbrev1.rbf \
  929:/tmp/ia780i_type3_trace_bbrev1.rbf
sudo docker exec -it 929 bw_bmc_fpga_load -i USB -c 0 stream \
  /tmp/ia780i_type3_trace_bbrev1.rbf
# This only queries the name; it does not program anything.
sudo docker exec -it 929 bw_bmc_fpga_load -i USB current
```

Do not substitute `program`, `default`, or `priority` for a temporary stream:
those operate on persistent flash or boot-image selection. The working
container resolves the old host SDK's failure to recognize the upgraded BMC.
No FPGA load has been performed during this inspection.

## Current validation boundary

The first full diagnostic compile completed on 2026-09-17 05:03 UTC with no
compiler errors but failed timing (setup -91.243 ns, recovery -88.615 ns).
Its generated SOF is not approved for programming. Worst paths led into
diagnostic logic from raw PLL-lock and reference-clock POR. The subsequent
revision adds diagnostic-only level/reset synchronizers and PF0/PF1 lifetime
AVMM counters; this revision must complete a fresh timing check before load.
The build script now rejects any negative reported slack, even if Quartus
returns compile success. The original memory-only image is preserved.

At source level the memory-only PF1 CSR branch ties readdatavalid low while
waitrequest is low. An accepted read on that interface therefore lacks a
response. The vendor PF1 user configuration map uses address bit21 and
includes the 0x200e00 capability-list terminator. This is a candidate contract
defect, not proof of the host's current failing configuration offset. The
passive counters are intended to distinguish that case from PF0 CAFU or
application-AVST stalls before changing functional behavior.

The synchronized revision subsequently completed synthesis at 05:17 UTC and
the remaining full flow at 06:01 UTC on 2026-09-17. All 691 reported slack
entries are nonnegative: minimum setup 0.002 ns, hold 0.000 ns, recovery
0.637 ns and removal 0.146 ns. The narrow setup margin and preliminary vendor
timing models mean this is a diagnostic compile, not production sign-off.
SOF SHA256: `aaa2db9829ea40eda8474aeac40c485741c4a78b9028a23219b6c995dbffe022`.
RBF SHA256: `a4ae6e43215183d07cad7e8a6a17289d0778503ee7ef4842585d5dea3e357e5b`.
RBF conversion completed with zero errors/warnings and local transfer hashes
match giga. Final-netlist enumeration found 88,568 named configuration
register nodes (including physical duplicates/retimed nodes), of which 3,512
matched diagnostic name heuristics. This does not establish SignalTap access
or an internal cycle-by-cycle causal trace.

Detailed final timing identifies the 0.002 ns setup path inside vendor
`cxl_io_cfg_inst|cxl_io_credit_steal_inst` from a physical duplicate of
`infinite_cpl_hdr` to an adder pipeline node. It is not the previously failing
diagnostic PLL-lock observation. This names a narrow timing margin, not the
cause of the host completion timeout. Actual-netlist configuration-read
candidates also include `pcfgrdrdy1|CFGRDRDY_ps`, `PQcfgrdy` and
`PQ_pMir_CplSt_vld_q`; their semantic interpretation and probeability still
require vendor documentation/SignalTap validation.

Temporary loading remains unperformed: at the post-build attempt the configured
lanxin2 endpoint `108.181.27.85:6017` refused SSH; shu2 depends on that jump
host. Direct shu2 access and access via giga both reported network unreachable.
No stream, flash operation, priority change, host reboot, SBR, or DPC clear
was issued in this attempt. Restore SSH forwarding or supply a new access
route to complete the explicitly approved one-case diagnostic capture.
