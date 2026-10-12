CapCXL optimization evidence — 2026-10-12
========================================

Live software result: PASS on 6787p, Ubuntu 7.0.0-38-generic, unchanged
boot aee60d96-9e1a-4ecf-8215-a755e0c00ef7 and accepted SPD FPGA image.
No reboot, driver reload, FPGA programming or security-policy bypass.

Qwen3-0.6B / CPU FP32 computation / BF16 DAX weight storage:

                         Original FP32 DAX    BF16 streaming DAX
  Decode tokens/s                 0.389149              0.726928
  First-token latency ms       3190.208              2245.796
  Whole 32-token loop s           82.851                44.944
  Unique stored weight bytes 2384199680            1192099840

Decode improves 1.868x; TTFT falls 29.60%. BF16 streaming's paired DRAM
control is 11.550937 tokens/s, so CapCXL remains 15.89x slower in decode.
The earlier FP32 control is 11.662728 tokens/s. Three paired repetitions
per configuration, 128 input tokens, 32 output tokens, four CPU threads.
The configurations were not interleaved. Host frequency is not fixed.

The original BF16 checkpoint values are stored losslessly and converted
one matrix at a time to temporary FP32 DRAM during each forward call.
Conversion time is included. All 310 parameter placements and pre/post
weight checks pass. The operator trace observes 197 DAX matrix conversions.
Three functional prompt outputs and all paired timing tokens match the
DRAM control and original FP32 baseline; full first-token logits match
within each paired run exactly. The full DRAM reference remains allocated
for validation: no reduced-total-host-memory claim is made.

Raw optimized run: qwen-bf16-stream/.
Host run: /root/capcxl-opt-20261012/qwen-bf16-stream/.
Original baseline: ../qwen-20261012/.
Model revision: c1899de289a04d12100db370d81485cdf75e47ca.
Model hash and environment are in qwen-bf16-stream/inference/manifest.json;
the original evidence package has official-model-verification.json.

Cold-read diagnostic, 512 MiB, three passes per thread count:

  Threads       DRAM GB/s       CapCXL GB/s
        1          6.032             1.045
        2         10.451             0.992
        4         20.836             0.935
        8         26.941             0.916

read-scaling/stdout retains all 24 samples and checksums. Each pass flushes
cache lines before timing; all loaded words contribute to a checked sum.
Host run: /root/capcxl-opt-20261012/read-scaling-final/.
An earlier diagnostic pass, before tightening the launcher's environment
check, is retained in build/opt-20261012/read-scaling-run and is not mixed
into these medians. Source and executable hashes identify the final run.

RTL candidate: FUNCTIONAL SIMULATION ONLY, not deployed
------------------------------------------------------
An optional read window allows a new SAT/CEU lookup after the preceding
approved request enters mc_top, while keeping bounded response ownership,
ordered errors, write drain and policy quiescence. The default remains 1.
Depths 1, 2, 16 and 32 pass. rtl/depth*/ has source-hashed backend.json and
raw run.log, including both-slice overlap, ID wrap, bad ID/last injection,
denied bursts, mixed writes, pause/drain and full-window reset. Depth 32
also includes the sparse logical-4-GiB address/partial-write test.

For 512 sequential reads, depth 1 uses 44951/44940 cycles on the two
slices; depth 16 uses 3671/3669. The modeled extra DDR latency is 40 DDR
cycles, with 4 ns IP and 6 ns DDR-side clocks. Do not multiply live bandwidth
by this simulated ratio. No new full-board fit, STA, CDC, SOF or hardware
measurement exists for this candidate. Vendor FIFO models are functional;
metastability, PHY behavior and ECC are outside this test's coverage.

rtl/core-default.json covers 33 passing default frontend cases. Nine
existing timing/wiring contract checks pass. rtl/formal-default.json and
its logs retain the depth-1 admission proof, nonvacuity checks and three
expected-failure mutations; these are not a proof of the read window.
An initial coverage assertion demanded full-window saturation in a stream
that needed only 15 credits. The final test explicitly holds responses,
fills every credit and checks rejection of an extra request on both slices.
Only the completed accepted-depth* runs are published here.

Audit and reproduction
----------------------
independent-audit.json recalculates throughput, medians, placement intervals,
source hashes and comparisons with the earlier FP32 tokens. All 195 AER
files remain unchanged through both workloads and the final snapshot.
Final CEU ready, sat_live=1, pointer_tags=false, 4 GiB device_dax, no active
DAX mapping. SAT/context CEU overhead is not isolated by these comparisons.

Unrelated host audit events in new-dmesg.log are retained privately on 6787p;
private-log-sha256.json records their hashes. The guard audited them before
accepting each run. All other benchmark logs are retained in this package.

Reproduction and deployment boundary: docs/CAPCXL_PERFORMANCE.txt.
Inference details: docs/CAPCXL_QWEN_INFERENCE.txt.
SHA256SUMS covers every published file except itself.
