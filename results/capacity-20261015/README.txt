CapCXL capacity work, 2026-10-15

Status: native 32 GiB physical hardware acceptance PASS on October 16.
hardware/ retains this new image/boot, full 32 GiB four-pattern and 17-window
partial-write tests, 30 memory-kernel samples and AER/error checks. Vendor
signoff remains incomplete. Older source-only results below retain their
original scope; they have not been relabeled as hardware measurements.

hardware/capacity-workloads/: five native correctness cases with 4 processes.
At equal object count, compact placement removes 15.06 GiB of duplicate CXL
reservation. Full compact 1/4/16 KiB cases support 56.888/62.060/63.503 GiB of
combined CXL+DRAM payload; physical CXL remains 32 GiB. Explicit allocation
overhead is 6.251/1.563/0.391%, excluding baseline runtime/OS RAM. No slowdown
target is measured by these single observations. Independent rights remain.
hardware/tigon-capacity/: 31 one-GiB allocations with application checks,
high-offset pointer translation, flushed first/last words and denial checks.
hardware/audit.json replays original observations, allocation arithmetic,
source/binary pins and hardware guards. Four offline tamper controls reject
wrong boot, missing 16 GiB partial-write boundary, lost update and bad budget.
hardware/final-host-state.json confirms the same ready boot and idle DAX.

physical/ reports inside hardware/ retain their historical pre-deployment
fields: assembly.programmed_hardware=false and review.hardware_pending do
not describe the later deployment. Flash, same-boot image, activation and
full-acceptance records establish the later hardware result. Full vendor
signoff remains false. Raw source paths in build reviews refer to retained
local proprietary Quartus/IP snapshots; only selected reports are published.

Replay: python3 tools/audit_capacity_hardware.py
Figures/tables: python3 papereval/export_capacity.py
The main manuscript remains 12 pages; the shared-object companion contains
the separate capacity analysis and explicitly hypothetical CEU-table budget.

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
