# CapCXL

CapCXL implements native CXL memory on a BittWare IA-780i. Its native memory
profiles expose one CXL Gen5 x16 endpoint: PF0 is the memory/control function,
and PF1 is management. Address bit 6 selects two interleaved DDR channels.
Both channels enforce HDM range, SAT permissions and a hardware context CEU.

![Native CapCXL memory path](docs/diagrams/capcxl-native.svg)

Start with the [hardware usage guide (中文)](docs/CAPCXL_HARDWARE_GUIDE.txt)
for host setup, driver/CEU checks, DAX tests, application benchmarks and recovery.

The [two-process PID-grant prototype](docs/CAPCXL_PID_WINDOWS.txt) passed native
CXL acceptance on `6787p` under `7.0.0-38-generic` on October 21. Four runs check
same-key denial before grant, read-only/RW sharing, selective withdrawal and
stale mappings over a 64 KiB shared object. The driver remains loaded. PID
authorization trusts Linux; separate FPGA window descriptors protect the shared
backing. This does not deploy the protected-ingress RTL described below.

The latest RTL revision implements [two context IDs, explicit grants and two
CEUs sharing one fixed-record directory](docs/CAPCXL_CONTEXT_GRANTS.txt).
P1 needs P0's grant even when it has the same object key; read-only sharing and
fenced withdrawal are checked in RTL. IDs must come from protected ingress
binding, not caller-supplied Linux PIDs. This is a context-bound grant profile;
native protected host/key-transport integration remains pending.

The earlier bearer-profile research target is [explicit multi-host object sharing with an
untrusted host OS](docs/CAPCXL_MULTIHOST_SHARING.txt): one 64-byte authoritative
record per allocation, two host-facing CEUs, and protected-context
`ALLOC → SHARE → OFFER → IMPORT`. The [two-page architecture note](paper/challenges-20261013/dual-ceu-note.pdf)
separates the passing model/TLS tests from required protected-host hardware,
attestation and native key transport, which remain unimplemented.

The earlier [ABI 4 native address-window profile](docs/CAPCXL_NATIVE_WINDOWS.txt)
is a trusted-kernel baseline. Full keys cross privileged MMIO; Linux authorizes
UC mappings and the card checks physical window selectors. LAM tags are masked
by the CPU. Its S21 build passes actual board timing and scoped custom CDC
checks, and was flashed on October 20. The PID profile above now validates
native window access on kernel 7.0. The October 22 malloc follow-up below
also accepts combined native LAM+CXL under the trusted-kernel PID contract;
the original bearer-driver acceptance remains separate.
The non-final timing model and vendor findings still prevent full signoff. On
2026-10-20, `6787p` booted the requested 6.18-rc5 kernel and passed
[native CPU LAM tests on DRAM](results/native-lam-20261020/result.json).
The bare-metal [kernel mapping model](results/native-lam-20261020/kernel-model/result.json)
also passes delayed-command and timeout tests; it does not access CXL memory.
The later October 21 PID run re-attested S21 on the current 7.0 boot and loaded
the native stack without reboot or reflash. Raw DAX stays unbound to preserve
the window permission contract; see the PID guide for the ready-to-run test.

The [shared malloc ABI](docs/CAPCXL_SHARED_MALLOC.txt) adds individually granted
objects from 1 B to 8 KiB in the tested range. After the authorized October 22
reboot, three [combined bare-metal LAM+CXL runs](results/shared-lam-native-20261022/audit.json)
pass on `6787p` under `6.18.0-rc5-capcxl-lam-20261017`; its driver is ready.
Each run checks two processes, 32 grants, 16 withdrawals and 1024 cross-tag
aliases. Keys use grant/import control operations and LAM is a local handle.
Hardware isolation still uses dedicated 4 KiB pages. The earlier kernel-7
and KVM cohorts remain separately archived.

The earlier [Ubuntu 7.0 driver port](docs/CAPCXL_KERNEL7.txt) was validated on
`6787p` under `7.0.0-38-generic`, with SAT/CEU enabled and 4 GiB device-DAX.
Full-capacity data checks, paired memory benchmarks and the allocator suites
passed during that run without rebooting or changing the FPGA image.
The earlier 98-configuration application report remains a separate 6.18 run.

## Historical ABI-2 laboratory configuration

On 2026-10-12, host `6787p` passed persistent-image coldboot, both DDR-channel
initialization, native driver activation, full exposed 4 GiB data checks,
and Kaustav allocator tests on `/dev/dax0.0`. The card contains two 16 GiB
SO-DIMMs; only the exposed 4 GiB has been validated. The corrected controller
uses 1200 MHz DDR clock, CL18/CWL12, 17 row bits and 550 ns tRFC1.

The accepted 450 MHz image has zero reported timing violations across five
corners and passes scoped custom CDC checks. Full vendor signoff remains
open because of the non-final Quartus 25.1 device model and unresolved vendor
CDC findings. See [DDR configuration and acceptance](docs/CAPCXL_DDR_SPD.txt)
for image hashes, exact evidence and limitations.

The hardware CEU enforces a privileged host/context range. It does not
recover per-object tags from x86 pointers. Application capability checks
remain necessary for object-level authorization. See the
[native policy contract](docs/CAPCXL_NATIVE_MEMORY.txt) and
[driver/allocator acceptance](docs/CAPCXL_ALLOCATOR.txt).

## Workloads and measurements

- [LAM + native CXL two-process workloads](docs/CAPCXL_LAM_WORKLOADS.txt):
  800 accepted jobs over libpgas, GAPBS, Memcached PGAS, arVM Store/DSec and
  Tigon shared-index/TwoPL paths, with four memory/tag controls and five paired
  repeats. [All results and plots](papereval/lam-workloads/summary.txt) keep
  LAM overhead separate from UC CXL versus cached DRAM slowdown. Keys use
  explicit grant/import; LAM remains a local handle.
- [Native memory benchmark](docs/CAPCXL_MEMORY_BENCHMARK.txt): scalar reads,
  stores with writeback, and dependent loads, with full content checks.
- [Allocator comparison](docs/CAPCXL_ALLOCATOR.txt): actual DAX/POSIX execution
  of the pinned Kaustav allocator, object checks and frozen-phase borrowing.
- [Qwen3-0.6B inference](docs/CAPCXL_QWEN_INFERENCE.txt): CPU FP32 inference
  with model weights in CapCXL DAX, paired DRAM controls, tensor/operator
  placement verification and exact generated-token comparisons.
- [Permission caching](docs/CAPCXL_PERMISSION_CACHE.txt): opt-in Tigon object
  checks, matched capacity experiments, revocation/fork tests and a separately
  validated RTL SAT cache. The running image remains unchanged.
- [Tigon source and build](sw/workloads/tigon/CAPCXL_README.md): the instrumented
  benchmark sources are included directly, with upstream license and provenance.
- [Application suite](sw/workloads/README.txt): hash-pinned Splash libpgas,
  GAPBS, memcached storage engine, Damer arVM sharing API, and Tigon YCSB.
  Each measurement records correctness, CEU readiness, AER and boot state.
  The [completed application report](results/workloads-20261012/README.txt)
  contains 612 accepted jobs, 98 configurations and 2,744 samples, with
  [all configuration figures](results/workloads-20261012/figures/all-configurations.pdf)
  and raw evidence. Seven repeated pairs and unfixed CPU frequency limit
  statistical claims; hardware CEU on/off cost was not measured.

Application check on/off tests retain the same active FPGA image and enabled
native SAT/CEU. A laboratory-only `CAPCXL_CEU_ABLATION` build passes modeled
timing and scoped CDC checks, while full vendor signoff remains open; see its
[build status](results/workloads-20261012/hardware-preparation/status.json).
It was not installed for those measurements. Hardware changes require an
exclusively owned card and the profile's deployment acceptance checks.

## Source map

- `rtl/capcxl_g5x8x2_top.sv`: native endpoint and two protected DDR stripes.
- `rtl/capcxl_sat_interceptor.sv`, `rtl/capcxl_access_control.sv`,
  `rtl/capcxl_cheri_check.sv`: transaction ownership and SAT/CEU decisions.
- `rtl/capcxl_cafu_avmm_router.sv`, `rtl/capcxl_csr_*.sv`: policy registers,
  bounded CSR responses and clock crossings.
- `rtl/mc_top/`: request/response paths, real EMIF and generated DDR IP.
- `constraints/`: clock/reset contracts and reviewed physical constraints.
- `sw/driver/`: native memory driver, read-only CEU audit, policy manager,
  correctness test and memory benchmark.
- `sw/allocator/`, `sw/workloads/`: application adapters and comparisons.
- `rtl/tb/`, `tools/`: functional, timing, CDC and source-retention checks.

The legacy token/shadow-register CEU, SRAM path, LLVM pass and malloc runtime
remain separate experiments. [Earlier architecture diagrams](docs/CAPCXL_BLOCK_DIAGRAMS.md)
describe the 2026-10-07 profile; their PF-to-HDM mapping is historical.

## Build and verify

The board flow uses Quartus Prime Pro 25.1 and machine-local vendor CXL/reset
IP bundles. Create an isolated snapshot so the native PCI identity patches,
dependencies and source hashes are recorded:

```bash
python3 tools/characterize_capcxl_board.py \
  --build-dir build/NEW_BOARD --seed 10 --jobs 8
```

Use `--help` for vendor-root/toolchain overrides and `--prepare-only` to
create the snapshot without compiling. Fitting or assembling an image does
not establish hardware acceptance. The build command does not program a card.

The native functional regression and laboratory CEU switch regression are:

```bash
python3 tools/check_capcxl_mc_backend.py \
  --build-dir build/NEW_NATIVE_TEST --native-memory --extended-policy
python3 tools/check_capcxl_mc_backend.py \
  --build-dir build/NEW_ABLATION_TEST --native-memory --extended-policy \
  --sparse-capacity --ceu-ablation
python3 -m unittest discover -s tools -p 'test_capcxl*.py'
```

Deployment and policy changes require an exclusively owned, quiesced DAX
region and the acceptance checks documented above. The workload runner
performs no reboot, FPGA programming, driver reload or policy update.
