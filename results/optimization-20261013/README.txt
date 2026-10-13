Qwen3-0.6B: lossless storage and bounded DRAM weight reuse
========================================================

On the unchanged accepted CapCXL image and Linux 7.0.0-38, an 832 MiB
BF16 DRAM cache budget reaches 1.769019 tokens/s median decode (three
observations). This is 4.54586x the original FP32-storage baseline of
0.389149 tokens/s. All three observations exceed the requested 4x target
of 1.556598 tokens/s. The cache retains 830.75 MiB (93 matrices).

This is hybrid placement: all master weights remain DAX-backed, but cached
matrices are consumed from DRAM. It is not a hardware CEU speedup, nor an
application permission cache. CPU arithmetic remains FP32 and each BF16
value promotes exactly to the original checkpoint's FP32 value. The CPU
executes all inference; no GPU or new FPGA image is involved.

Budget MiB  Resident MiB  DAX median tokens/s  / original FP32
0           0             0.720476             1.851x
384         382.75        0.967379             2.486x
640         638.75        1.298144             3.336x
768         766.75        1.550445             3.984x
832         830.75        1.769019             4.546x

The one-repeat 768 MiB pilot reached 1.628149 tokens/s but its formal
three-repeat experiment missed 4x. Both remain in this package. The 832 MiB
configuration was a follow-up, not a selected fastest repetition. Budgets
were tested consecutively, not randomized; each budget has alternating
DRAM/DAX order. CPU frequency is not fixed on this shared host. These are
diagnostic observations, not a population-level confidence claim.

Each generation starts with an empty weight cache. First-token time includes
cold fills and all conversions; cleanup of a previous cache before generation
is excluded. At 832 MiB, median DAX first-token time is 2.501771 seconds and
the 32-token loop takes 20.027024 seconds (4.137x versus original FP32).
The paired DRAM decode control is 11.647667 tokens/s, leaving DAX 6.584x
slower. Input length is 128 tokens, output 32, batch one, four CPU threads
bound to CPUs 2-5 and NUMA node 0. KV state and temporary FP32 matrices are
in DRAM. A full FP32 DRAM reference remains allocated for validation; the
experiment makes no total host-memory-saving claim.

Selection is deterministic: largest unique linear matrix first, name as
tie-breaker, only matrices that fit; tied matrices are counted once. Per-call
logs report selected/resident bytes, cold loads, hits and logical DAX linear
source bytes. Logical bytes are not physical PCIe traffic counters.

All 310 tensors round-trip exactly. Three functional prompts match the DRAM
reference's first-token logits exactly and produce identical tokens. All 30
timed samples match the original FP32 token output; pre/post weight checks
pass. Hardware guards preserve boot and all 195 audited PCIe counter files,
verify image identity and confirm SAT/context CEU ready. No reboot/reflash.

Contents and reproduction
-------------------------
cache*-r3/ retains command, raw measurements, cache plan, operator placement,
correctness, source manifest and guard evidence. cache768-smoke/ is the pilot.
sources/ freezes the runner and hardware guard; the pilot differs only in
documentation, and its exact source snapshot is retained separately.
new-dmesg.log is local-only; private-log-sha256.json records its hashes.

From repository root:
  python3 tools/audit_qwen_cache.py
  python3 papereval/export.py

The independent audit recomputes matrix selection, all timings, speedups,
operator counts, source hashes, placement and output checks from raw files.
Hardware reproduction requires the pinned checkpoint and accepted device
described in docs/CAPCXL_QWEN_INFERENCE.txt; do not treat artifact replay as
authorization to overwrite another process's DAX allocation.

Raw tool output retains its original whitespace; checksums cover exact bytes.
