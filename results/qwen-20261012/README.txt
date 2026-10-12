Qwen3-0.6B on CapCXL — accepted inference test, 2026-10-12
========================================================

PASS on 6787p / gpu01, Ubuntu 7.0.0-38-generic, boot
aee60d96-9e1a-4ecf-8215-a755e0c00ef7. No reboot, driver reload or FPGA
reprogramming. SAT and the native context CEU remained enabled. Final
state: CEU ready, 4 GiB device_dax, no process occupying /dev/dax0.0.

The model performed actual CPU inference with every unique FP32 parameter
in the /dev/dax0.0 mapping. All 310 parameter tensors (596,049,920 values,
2,384,199,680 bytes / 2.22046 GiB) were copied and checked exactly. An eager
dispatch trace observed 197 matrix multiplications receiving DAX-backed
operands. The trace was disabled for performance measurements. The tied
embedding/output-head shares one parameter. KV cache and scratch stay in
DRAM; a DRAM reference copy is retained for paired testing and verification.
This does not measure production host-memory savings.

Configuration
-------------
Official Qwen/Qwen3-0.6B revision:
  c1899de289a04d12100db370d81485cdf75e47ca
Weights, model configuration and tokenizer files match the official pinned
snapshot; see official-model-verification.json. PyTorch 2.9.1+cu128 and
Transformers 5.5.4, CPU-only FP32, eager attention, MKLDNN disabled,
four threads on CPUs 2-5 / NUMA 0, batch size one, thinking disabled.
No quantization, GPU offload or per-object capability instrumentation.

Three paired repetitions: 128 input tokens, exactly 32 generated tokens,
greedy decoding. Tier order alternates between repetitions. Each timed
run has a short warmup. Model loading and weight copying are not timed.

Results — median of three runs
------------------------------
                               DRAM             CapCXL
First-token latency            953.427 ms       3190.208 ms
Subsequent decode              11.662728 tok/s   0.389149 tok/s
Whole 32-token loop               3.612534 s     82.850654 s

CapCXL/DRAM first-token time ratio: 3.346043.
DRAM/CapCXL decode throughput ratio: 29.969793 (CapCXL slower).

All measured repetitions (DRAM / CapCXL):
  TTFT ms: 953.427 / 3197.788; 936.727 / 3188.375; 958.398 / 3190.208
  tok/s:    11.662728 / 0.388890; 11.669297 / 0.389149; 11.649821 / 0.389212

Correctness and hardware
------------------------
All three functional prompts produce identical DRAM/DAX token sequences
and exactly equal full first-token logit vectors. Actual responses:
  Arithmetic: "17 + 25 = 42"
  Factual:    "Paris"
  Chinese:    "计算机内存是存储程序和数据的物理存储单元，用于临时存储运行中的程序和数据，以提高处理速度和效率。"
The three benchmark pairs also have identical generated token sequences.
All weights remain unchanged after inference. No non-finite logits occur.
195 AER files remain unchanged, including an independent post-run snapshot.
No new hardware errors, kernel warnings, BUGs or Oops are found in the
audited interval; boot identity is unchanged. The final DAX device is idle.

The first launch stopped on the worker's CPU-affinity preflight before
model loading or DAX mapping: OpenMP's inherited core binding narrowed
the main thread's affinity. The runner now leaves worker scheduling within
numactl's four-core mask. preflight-failure.json preserves that rejected
attempt; it is not part of accepted timings. run-v2 is the accepted run.

Scope and evidence
------------------
This is a memory-placement comparison, not isolated CEU overhead or a
hardware capability speedup. CPU caches remain active. The host was shared
with other work, frequency was not fixed, and three repetitions are a
smoke test rather than publication-grade uncertainty/tail-latency evidence.
TTFT/decode metric boundaries are specified in docs/CAPCXL_QWEN_INFERENCE.txt.

result.json combines the inference and hardware checks. inference/ contains
raw per-step timings, token sequences, source manifest and placement proof.
hardware/ contains the guard command/state, AER snapshots and process logs.
Unrelated AppArmor events from new-dmesg.log remain private on the host;
private-log-sha256.json records their exact log hash. They were included in
the hardware audit. independent-audit.json records local recalculation of
metrics, pair equality, placement/source identity and all AER counters.

Complete host run: /root/capcxl-qwen-20261012/run-v2/
Local raw copy: build/qwen-20261012/accepted/
Reproduction: docs/CAPCXL_QWEN_INFERENCE.txt
Runner: sw/workloads/run_qwen_capcxl.py
SHA256SUMS covers every published file except itself.
