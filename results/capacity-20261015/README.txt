CapCXL capacity work, 2026-10-15

Status: 32 GiB candidate; physical hardware acceptance is pending.
The running accepted board image still exposes 4 GiB. No new hardware
throughput or available-capacity claim may be derived from this directory yet.

simulation/: seven positive Verilator/VCS cases plus an expected failing
26-bit physical-port alias control. Exact tested RTL, generated models and
testbench revisions are content-addressed in sources/, with per-case indexes.
The full initializer accepts 268,435,456 writes on EACH channel and tests
backpressure on its final write. Behavioral models do not validate DDR PHY.

large-dram-layout/: three large-count compact-layout correctness runs on
ordinary POSIX DRAM on 6787p. Both simulated placement tiers use DRAM. The
cold extent is sized against a modeled 32 GiB device. This is software scaling
and allocation accounting, not an actual 32 GiB DAX mapping or CXL benchmark.

tigon-dram-contract/: 31 actual 1 GiB allocations in a 32 GiB DRAM pool,
with object checks enabled, high-offset translation, independent first/last
word validation and denied invalid/freed accesses. No CXL device was used.

kernel-accounting/: installed kernel source and BTF observations, plus a
source-derived vmemmap-backing estimate. It is not a measured total RAM delta.

See docs/CAPCXL_CAPACITY.txt for constraints, exact accounting scope, hardware
acceptance gates and reproduction commands. The prior accepted 4 GiB hardware
cohorts remain in results/hardware-20261015 and must remain separate.

object-metadata-model.json: illustrative 32-byte per-object record budget,
not an implemented CEU extension. The current native hardware uses a single
privileged range context; its physical capacity is not proof of per-object
hardware capability coverage. See the explicit limitation in the capacity doc.
The model also records the legacy page table's 4096-slot limit, the budget
for a hypothetical complete 32 GiB page table, and the current hash's
sixteen-page collisions. Neither a larger backing table nor miss handling
has been implemented by this physical-capacity change.

high-address-test-dram/: matched 32 GiB host-DRAM validation of the updated
memory test, including 17 partial-write windows and deliberate-corruption
rejection. Exact test source and compressed event journals are retained.
No device-DAX mapping or FPGA payload operation was performed by this test.
