# Completion timeout / DPC: timing versus response semantics

## Conclusion

The available evidence does not prove a static timing violation or an excessively
slow successful completion. It proves a reproducible configuration-write
completion timeout and containment. Missing, dropped or unmatched completion,
packet validation, reset/CDC and initialization remain separate candidates.
No new fault injection, reset, flash or protection changes were made for this review.

## Evidence reviewed

- Native-clock multicorner STA passed. HIP setup minimum is 0.001 ns; preliminary
  vendor timing-model warnings remain. This is little reported margin, not a
  proven hardware timing failure or a protocol-latency measurement.
- Root after the approved write: AER uncorrectable 00004000, DPC 1f09,
  RP PIO status 00000005. DPC reason masked by 0006 is zero: local unmasked
  uncorrectable detection, not the ERR_FATAL-received reason. RP PIO contains
  both configuration UR and timeout bits; without first-error attribution it
  is not a transaction-specific completion-status decode.
- Recovered root lspci advertises current completion timeout range 50us..50ms.
  This does not reveal its exact implementation timer threshold. Root is the
  requester for endpoint configuration accesses; changing endpoint requester
  timeout settings would not fix that root-originated transaction.
- Recovered endpoint lspci retains Malformed TLP, FEP 12, and AER header log
  74008001 00000050 00000000 00000000. This is sticky historical evidence.
  Standard header interpretation suggests MsgD / Set_Slot_Power_Limit with
  one data DWORD and digest-present bit set. Validate against fresh on-link
  capture before attributing it to any particular request or initialization.
- Root ECRC generation/checking is enabled in the saved snapshot; endpoint
  advertises no ECRC generation/check support. This alone is not proof of an
  incompatibility or malformed packet. Header framing and digest handling need
  verification; a scoped reversible ECRC-generation A/B is diagnostic only.
- The frozen application ring shows no TX stall and TX-ready high with credits,
  but was not rearmed for the approved write. It does not observe the encrypted
  normal configuration completion scheduler and cannot rule out its starvation.
- Repaired trigger expressions prevent early captures. The single HIP trigger
  covers segment 0 only, and CAM covers p_slcfgwr1; their timeouts do not prove
  absence of traffic on every segment or decode path.

## Source findings, not matched root causes

Historical source findings below describe the image tested at 04:51 UTC.
The PF1 and memory-only routing issues are now repaired in source and pass
assertion-enabled simulations. They are not yet a board-verified repair of
PF0 configuration offset 104. See REPAIR_RESULTS_20260918.md for new receipts.

Verified on giga:/root/CapCXL-type3-mem-push:

1. rtl/capcxl_type3_pf1_terminator.sv:18-23 responds only to read && !write at
   address 200e00; every other request keeps waitrequest asserted indefinitely.
2. rtl/capcxl_g5x8x2_top_cfgtrace.sv:2218-2222 ties removed CEU/SAT read-valid
   low while their waitrequest is low; the router at
   rtl/capcxl_cafu_avmm_router.sv:153-158 selects those read-valid signals.
   Reads to those routes can be accepted without a response.

The approved failing access is PF0 configuration 104. Neither finding is proven
to be its route. Do not replace a real required register with blanket successful
zero responses, inject a second completion alongside the IP, or create an
unbounded wait as a substitute for a documented unsupported-request response.

## Repair sequence

1. Capture every RX segment, actual config-write decode path, header AND one-DW
   payload, requester ID/tag/byte enables, completion enqueue/dequeue and internal
   TX acceptance. Rearm the independent recorder before reproduction and preserve
   root RP PIO first-error/header data and endpoint AER history before clearing.
2. Check configuration-write acknowledgement independent of register mutation:
   even a zero W1C write is a non-posted request requiring a no-data completion.
   Verify returned requester/tag, format/status and register side-effect ordering.
3. Make every externally reachable route terminate according to the documented IP
   contract. Hide removed capabilities or implement their specified behavior;
   return supported error responses where legal instead of silent loss or endless
   wait. The present AVMM endpoints lack a general error output, so do not invent
   an error mapping without vendor support.
4. Audit the exact generated IP's TX ready timing, SOP/EOP/header/data placement,
   NP header/data credits and completion arbitration. Preserve fields under its
   specified backpressure behavior; do not assume same-cycle AXI ready/valid.
5. Audit reset release and CDC, including outstanding contexts during link/CXL
   reset. Keep required configuration servicing independent of DDR/CEU startup.
   Use readiness/retry mechanisms only where specified; waiting seconds after
   already accepting a request is not a response protocol.
6. Run vendor unmodified Type-3 reference on the same board/host as an isolation
   baseline. Compare CXL mode, generated IP/Quartus compatibility and initialization
   messages. Lower link generation is a reversible signal-integrity A/B, not a
   proof of user-clock timing closure; do not change HIP clocks arbitrarily.
7. Measure request-to-accepted-completion cycles with calibrated clock domains and
   an engineering latency budget below the actual requester timeout. Watchdog
   diagnostics must report stuck context rather than forge success. Increasing
   timeout, masking AER or disabling DPC does not repair a missing completion.

## Primary references

- Linux DPC implementation and reason definitions:
  https://github.com/torvalds/linux/blob/master/drivers/pci/pcie/dpc.c
  https://github.com/torvalds/linux/blob/master/include/uapi/linux/pci_regs.h
- PCIe non-posted configuration requests:
  https://www.intel.com/programmable/technical-pdfs/683140.pdf
- R-Tile TX-interface backpressure (illustrative guide; verify the exact generated
  CXL IP version's interface rather than importing its example latency):
  https://cdrdv2-public.intel.com/704818/ug20316-21-2-2-0-0-683501-704818.pdf
- Message code 50 is Set_Slot_Power_Limit:
  https://intel.github.io/simulator-bindings/simics/reference-manual-api/__rm_interface_pci_express.html

Raw evidence: logs/capcxl-write-probe.Os9gMm.tar.gz,
logs/capcxl-recovery-FBUuiM.tar.gz, logs/approvedwrite-ring-20260918.{txt,json},
logs/native-clock/, logs/board-approvedwrite/. Findings are qualified by their
coverage and sticky-history limits; no wire-level matched completion is claimed.
