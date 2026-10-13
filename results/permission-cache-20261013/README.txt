Permission reuse: application experiments and an unprogrammed RTL candidate
==========================================================================

The eight-way Tigon cache reduces measured application-check overhead for
4K keys / one worker on CapCXL from 28.88% to 3.40%. Median paired throughput
improves 1.24x over uncached checks; the 16K-entry cache has 99.82% hits and
uses 514 KiB per checking thread, excluding container bookkeeping.

For 64K keys / four workers, the same capacity has 28.91% hits and does not
improve performance: overhead changes from 36.85% to 41.43%, with 0.98x
paired throughput. The earlier linear-search cache also regresses. All
observations, including regressions, remain in the artifact. A separate
42-run follow-up with 64K entries (2,056 KiB/thread) recovers 86.94% hits:
DAX overhead drops from 39.52% to 18.46%, with 1.17x paired throughput.
Its DRAM control improves 1.209x. This follow-up uses the same binary and
its own contemporaneous off/uncached controls; do not mix its baseline with
set8/. Defaults stay cache-off; capacity and lookup cost determine benefit.

Application measurements
------------------------
linear/ and set8/ are independent cohorts, each containing 112 jobs:
two memory tiers x two configurations x four modes x seven repetitions.
Both use single-process TwoPLPasha YCSB RMW with 95% reads, full premigration
and NoOP coherence. The configurations vary both keys and worker count.
Do not pair timings across cohorts or interpret a cross-configuration
difference as an isolated working-set or thread-count effect.

Within each tier/configuration, mode order rotates by repetition and all
configuration/repetition groups use a fixed shuffle. The executable, source,
guard and acceptance hashes are frozen. All job guards pass: image and boot
unchanged, all 195 PCIe error-counter files unchanged, no newly logged hardware
errors, SAT/context CEU ready. The accepted FPGA image was not changed.
The host runs Linux 7.0.0-38 on a shared Xeon 6710E; frequency is not fixed.

Time is inverse commit rate, not transaction latency. Reported overhead is
the median of seven paired (off throughput / on throughput - 1) ratios.
Cache speedup is the median of seven paired cached / uncached throughputs.
These two medians need not divide to the same value. No pooled speedup across
configurations is reported. Seven observations support exploratory intervals,
not broad claims of statistical significance across all applications.

set8-large/ contains the 42-job larger-capacity follow-up: two tiers,
three modes (off/uncached/65536 entries), seven repetitions, 64K keys and
four workers. Total application performance evidence is 266 jobs/samples.

Hit/miss counters include initialization, warmup and verification as well as
the measurement window. The set8 mutation version equals live object count
plus one: these runs contain no steady-state allocation/free churn. Update
frequency remains an unmeasured dimension. The 64-entry and 16K-entry search
both probe at most eight descriptors. The original linear design searches
all 4/64 entries and reserves a 64-entry TLS array in either cache mode.

Correctness
-----------
Six real-allocator tests cover the initial design and ten cover the eight-way
design, each on DRAM and DAX. They exercise warm rights, overflow/bounds,
20 cross-thread revocations, free/reuse, close and fork fallback; the eight-way
tests add cross-page ranges and separate object rights. Three deliberately
unsafe variants fail the intended POSIX-DRAM oracle: missing invalidation,
missing hit bounds and missing fork fallback. Their guard result is expected
to be false because the software test aborts; hardware guards remain clean.

fork-hardening/ adds ten current-source DRAM/DAX cases and four negative
controls. An earlier parent atfork handler waits for a child to free shared
metadata, then checks before the adapter's parent handler can execute.
This catches the missing-prepare-handler race: caching must be disabled
BEFORE process creation. All ten current-source cases and four deliberate
mutations pass their intended oracles. Fork requires quiescent adapter users;
the change does not repair inherited allocator locks for active concurrent
users. The performance cohorts use their frozen earlier binaries and do not
fork. Current-source hardening changes atfork setup, not the timed lookup
algorithm; performance of that exact rebuilt binary was not remeasured.

This trusted single-process adapter caches positive descriptors under the
original shared lock. Every adapter mutation advances a nonwrapping version
under the exclusive lock. It does not protect arbitrary C++ dereferences,
identify raw-pointer lifetimes, or support out-of-band policy changes.
Fork disables caching in both copies. No arVM cache is implemented here.
See docs/CAPCXL_PERMISSION_CACHE.txt for the full contract and commands.

RTL scope
---------
rtl/ preserves a four-entry positive SAT cache, independent CEU/HDM checks,
configuration invalidation and suppression of stale late refills. Unit tests
and three unsafe-mutation witnesses pass in Verilator and VCS. Native tests
agree on 2,239 transactions (2,113 allowed, 126 denied); the depth-16 window
combination passes 3,827 transactions in Verilator. Cache-off native tests
also pass. These use functional FIFO/Avalon models, not an analog PHY or a
proof of CDC safety.

The initial native test failed when the old adapter interpreted unfinished
CEU as denial. Its report is retained in diagnostic-native4-before-join/.
The fixed adapter holds the faster SAT result until CEU/HDM completes.
Standalone hit/miss latency is 1/4 cycles; integrated allowed-policy latency
is 3/4 cycles. The native correctness test contains only four allowed hits;
its access stream is not a workload-locality benchmark. No hardware cache
hit rate, isolated CEU overhead, or deployed RTL speedup is claimed.

The RTL default is disabled. Any registered-shell physical characterization
is separate from full-board timing, CDC, assembly and device acceptance.
The running card and server boot remain unchanged.

Current V2 RTL sources pass a matched 450 MHz registered-shell comparison:
worst setup is +0.189 ns with four cache entries and +0.173 ns cache-off
across five modeled corners. All 256 SAT entries remain. The failed initial
cache fit (-0.372 ns) is preserved alongside the final reports. Mapping the
tiny key table to logic and removing hit-dependent snapshot enables fixes
that failure without adding timing exceptions. This single-seed experiment
uses Quartus 25.1's non-final device model; full-board timing/CDC and actual
workload locality remain unestablished. V2 unit/native reports and source
snapshots are checked against current repository RTL by the independent audit.

Reanalysis
----------
  python3 tools/audit_permission_cache.py
  python3 tools/audit_permission_cache_rtl.py
  python3 papereval/export.py

The audit independently parses all 266 stderr throughput/counter records,
checks the paired schedule and source/binary hashes, verifies guards and
the 16 earlier allocator tests and three mutations, plus the ten current-source
cases and four lifecycle mutations.
Figures use native vectors, raw points, medians and exploratory unadjusted
95% empirical bootstrap intervals. The failed linear-cache cohort has its
own figure. Private kernel deltas are kept on the experiment host; their
digests and final idle/ready state are recorded in the package. Source
bundles still depend on the pinned upstream inputs identified in
sw/workloads/baseline-provenance.json.

The Qwen DRAM weight cache is an independent payload optimization in
results/optimization-20261013/. Its 4.546x original-FP32 decode result must
not be presented as a permission-cache speedup.

Raw tool output retains its original whitespace; checksums cover exact bytes.
