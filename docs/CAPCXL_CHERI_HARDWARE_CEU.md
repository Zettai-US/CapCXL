# Hardware CHERI CEU and FAM Page Walker

Date: 2026-09-17
Status: capability checker, hardware page walker and composed CEU core
implemented and unit-tested; trusted metadata/allocator/HDM integration
NOT implemented yet. No new FPGA image has been built or loaded.

## Required Direction

User requirement: replace the CEU's LAM/XOR/C-bit security model with
CHERI capability enforcement plus a hardware page walker. No soft CPU,
firmware interpreter, Nios, MicroBlaze or RISC-V softcore in this datapath.
Trusted host/broker software may provision context, mappings and capabilities;
it must not perform per-request page walks or act as an enforcement fallback.

Reference: [DeACT](https://arxiv.org/pdf/2008.00171), Section III,
decouples FAM translation and access control. DeACT is not a CHERI ISA
implementation. Apply its separation/caching principle, not an equivalence
between its page metadata and CHERI's capability tags.
CHERI's [capability representation](https://ctsrd-cheri.github.io/cheri-c-programming/background/cheri-capabilities.html)
has bounds, permissions, sealing and an out-of-band validity tag.

The older malloc ABI design reserves CHERI-style metadata but explicitly
does not implement native CHERI. A six-bit XOR token, an address C-bit or a
writable valid bit does not establish CHERI provenance. Keep the legacy
prototype labeled as legacy until integration is complete.

## Hardware Datapath

See [CapCXL 系统框图](CAPCXL_BLOCK_DIAGRAMS.md#3-cheri-检查与-fam-硬件页表遍历核心)
for the implemented core diagram and the pending board-integration boundaries.

```text
HDM request + authenticated context + trusted capability reference
  -> capability/tag lookup and native-format decoder, if applicable
  -> hardware tag / sealed / permission / complete-range checks
  -> context-keyed translation cache
       miss -> hardware FAM page-table walker -> protected metadata memory
  -> physical-page ownership / permission metadata check
  -> translated backend access, or fault completion without backend access
```

Permission-cache hits still enforce capability checks. Translation-cache
hits do not authorize a page. Host-supplied translated FAM addresses, if
enabled later, must always be verified against trusted FAM metadata.
Only explicit authenticated mapping state selects translated/direct mode;
an ordinary request cannot choose a bypass path.

## Trust and Interface Contract

- Baseline assumes device-resident capability metadata provisioned by a
  trusted management plane; native CHERI host transport remains an explicit
  alternative requiring a real capability/tag channel and format choice.
- Current HDM AXI requests expose physical addresses, not CPU virtual
  addresses or native capabilities. Do not claim that x86 LAM survives CPU
  translation onto CXL.mem or that its bits constitute a trusted tag.
- Decode into an internal expanded representation: tag, sealed, base64,
  exclusive top65, operation-specific permissions. Top65 represents 2^64
  without wraparound. This is NOT a new compressed CHERI binary encoding.
- Capability tags/metadata and context identity must be inaccessible to
  untrusted data writes and cannot be accepted from unverified request bits.
  A guessed handle is not itself a capability. Context-scoped handle access
  is page/object ACL enforcement unless provenance is separately enforced.
- The primitive's access bits are bit0 load, bit1 store, bit2 execute.
  Require ALL requested rights; reject empty operations and zero-byte ranges.
  Native Permit_Load_Capability / Permit_Store_Capability / Store_Local and
  tag-preserving capability transfers require additional integration.
- Compare the WHOLE transaction interval against bounds, not just its first
  byte. HDM interception must supply burst length/size and account for AXI
  burst types, cacheline/coherency granularity and cross-page transactions.
- CapCXL epochs supplement CHERI spatial/provenance checks; basic CHERI
  does not inherently guarantee temporal revocation. Epoch updates drain or
  cancel in-flight transactions and invalidate capability/permission caches;
  epoch wrap cannot silently restore old authority.
- Intercept request acceptance once, hold response stable under backpressure,
  and bind errors/completions to the original transaction. No rejected request
  may issue a backend access. No fault may be reported as successful zeros.

## Hardware Page Walker Contract

- Translate node physical address (NPA) to FAM physical address (FAMA).
  This is fabric-stage translation, NOT a claim to walk an arbitrary host's
  process page table using a physical CXL.mem request.
- Fix the device-owned PTE format and level count in a versioned ABI before
  integration. Do not infer Sv39, x86 EPT or ARM stage-2 from the host ISA.
  Target 4 KiB, 2 MiB and 1 GiB leaves with defined alignment rules.
- Use RTL FSMs and ready/valid memory transactions; no instruction processor.
  Root, context identity, PT aperture, data aperture and revocation generation
  are trusted context state, latched for the walk. The current core receives
  one externally selected trusted context; it does not authenticate requests.
- Every PTE fetch remains in the protected PT aperture. Reject invalid,
  reserved, misaligned or out-of-aperture PTEs and invalid/non-leaf final levels.
  Accumulate permissions according to the documented PTE ABI.
- Permission/ownership checks cover every translated physical page touched.
  Require metadata authorization even after a valid mapping is found.
- Use bounded completion time, transaction IDs and late-response handling.
  A timeout must not allow an old response to satisfy the next request.
- Translation and permission caches key on authenticated context plus
  generation. Define invalidate acknowledgement after old traffic is drained;
  page/root/context changes cannot race with cached permissions or walks.
- Add hardware counters for translations/hits/misses, PTE fetches, permission
  hits/misses, walk cycles/timeouts and capability/page faults. Measure cold
  and warm paths separately rather than claiming a target frequency as TPS.

## Allocator Integration Source of Truth

Use the user's [disagg-shmem-allocator](https://github.com/kaustav-goswami/disagg-shmem-allocator),
inspected at commit `ce7f071895f76106c6a88d5cdca42640cd7f9986`.
Do not substitute the old CapCXL malloc prototype as the primary allocator.

Inspected interfaces: `include/shm_alloc.h`, `include/shm_cap.h`,
`src/shm_alloc.c`, `src/shm_cap.c`, `src/shm_internal.h`.

- Preserve `shm_region_open`, `shm_alloc`, `shm_lookup`, `shm_free`,
  `shm_resize`, `shm_block_set_perms`, `shm_cap_derive/narrow/deref` APIs.
  Existing `shm_off_t` values are HEAP-relative payload offsets, not NPA,
  host pointers or FAM addresses. Resolve heap/data offsets using trusted
  registered region layout; perform checked additions in the address domain.
- Maintain protected device metadata keyed by authenticated context,
  region identity, full object ID and hardware generation. Plaintext shared
  block headers/directory entries must not be the security authority.
  `allocated` is allocator liveness, NOT a CHERI provenance tag.
- The two-word `shm_cap_t` is a custom software format, NOT CHERI-128:
  offset64 plus perms8, owner-hint8, epoch16 and bounds32. Do not feed it
  into a native CHERI decoder or interpret its "sealed perms" terminology
  as CHERI's sealed object state. Actual sealed capabilities cannot be
  normally dereferenced. Trusted provisioning must validate both words
  against live protected metadata before creating any hardware authority.
- `SHM_PERM_READ` maps to CEU load, `SHM_PERM_WRITE` to store.
  `SHM_PERM_FREE` (bit2), `RESIZE` (bit3), and ADMIN remain management
  rights; bit2 MUST NOT be blindly copied to CEU execute. The inspected
  allocator does not grant code-execution permission. Require all rights.
- Authenticate the full user/context ID. The capability's owner low byte
  and caller-supplied ADMIN flag are not authentication mechanisms.
- Do not reuse truncated `obj_id & 0xffff` as a hardware anti-ABA guarantee:
  it can collide after wrap. Use full object identity plus protected generation;
  define exhaustion/wrap handling. `payload_cap` represents capacity, whereas
  `used_size` is logical size: select and document enforced bounds deliberately.
- Allocation publishes an offset/capability only after trusted mappings and
  capability metadata are committed/acknowledged. Failure must roll back or
  fail closed, not quietly fall back to software enforcement.
- Free: deny new requests, invalidate/drain old hardware and CPU coherence
  state as needed, acknowledge revocation, THEN return the block to the free
  list. Existing allocator persistence fences alone are not that handshake.
- Resize may relocate while retaining object ID. Version mappings and bounds
  even when object identity stays constant; revoke/drain the old location
  before reuse and publish the new offset only after commit acknowledgement.
- Permission narrowing updates protected live permissions and invalidates
  cached authorization before acknowledgement. Hardware monotonic derivation
  and trustworthy capability transport remain required; an integer software
  handle plus ACL is not full CHERI provenance enforcement.
- Object heap headers and payload can share pages/cachelines in the current
  allocator. A page walker alone cannot protect sub-page metadata. Keep the
  authoritative copy out of untrusted mappings; choose a packing/alignment
  policy that the HDM/cacheline-level enforcement can actually observe.

No allocator code was changed by this initial core implementation. The
trusted management protocol and hardware-backed allocator adapter are pending.

## Implemented FAM PTE ABI v1

The standalone walker uses a new device-owned ABI, not a host CPU ABI:
unsigned NPA48; four 9-bit indices `[47:39]`, `[38:30]`, `[29:21]`,
`[20:12]`; 512 eight-byte PTEs in each aligned 4 KiB table.
PTE `[0]` valid, `[1]` leaf, `[4:2]` execute/store/load, `[51:12]` physical
page number, all other bits reserved zero. Rights intersect at EVERY level.
Leaves at levels 2/1/0 cover 1 GiB/2 MiB/4 KiB; level3 leaves are rejected.
Physical leaf base must be naturally aligned. Cross-leaf requests fault;
the future interceptor must split/check them before ANY data forwarding.
Successful output ranges must be inside the data aperture and cannot overlap
the protected page-table aperture. Device metadata ownership validation is
still pending beyond these aperture and trusted-root checks.

The memory port is a cancellable metadata-read queue, NOT raw AXI AR/R.
Acceptance occurs at a positive-edge valid/ready handshake. Response must
arrive at least one positive edge later with the SAME transaction ID.
Pre-acceptance timeout withdraws an unaccepted offer; an AXI adapter must
implement that queue/cancellation contract rather than wiring ARVALID directly.
Accepted IDs increment without wrap; after the final ID, new fetches fault
until a coordinated reset. Late unmatched responses are consumed/ignored.
Reset requires backend quiescence; otherwise reused reset IDs are unsafe.
Timeout counts are clock cycles per request-accept/response phase, not a
measured latency. TIMEOUT_CYCLES must be greater than zero.

## Implementation and Qualification

`rtl/capcxl_cheri_check.sv` is a synthesizable one-stage decoded-capability
checker, not a complete CHERI CEU. It checks tag, sealed, CapCXL epoch,
permission subset and overflow-safe complete bounds. Response fields remain
registered and stable under downstream backpressure; fault address output is
zero and must never be forwarded by an interceptor.

`rtl/capcxl_fam_page_walker.sv` implements the four-level hardware FSM,
page/aperture/permission checks, response IDs, bounded waits and backpressure.
`rtl/capcxl_cheri_ceu.sv` composes checker then walker; a capability fault
cannot trigger a PTE fetch. It snapshots root/apertures/operation at request
acceptance and rejects a changed epoch before producing a translation.
Management MUST drain it before committing updates, including while an
output response is blocked (`context_quiescent` is low). No data-memory
operation is issued by this core; a future interceptor must consume only
successful responses. Core status bit4 distinguishes capability faults
from walker faults. This is not yet a drop-in replacement for the legacy CEU.

`rtl/tb/tb_capcxl_cheri_check.sv` checks bounds edges, 2^64 top, overflow,
invalid tags, sealing, partial-rights violations, epochs, backpressure,
back-to-back replacement and reset. Native compressed-capability decoding,
tag memory, monotonic derivation, management authorization, HDM integration,
caches, per-physical-page ownership, RTL timing closure and hardware tests
remain open. Do NOT advertise full CHERI compatibility or board enforcement.

On giga, Verilator 5.032 with `--timing --assert -Wall`, maximum `-j 8`:
15 capability cases plus handshake/reset checks PASS; 17 standalone walker
cases PASS; 22 composed-core cases PASS, including zero PTE fetches on invalid
tags/bounds. Tests are simulations, not production security or timing proofs.
`tools/test_cheri_hw_ceu.sh` reruns the three suites and saves build/run logs.
Untested residuals include ID exhaustion/reset coordination, native decoding,
coherence-visible fault semantics and concurrent allocator mutation.

Keep this work in the main CapCXL security branch, separate from the
`type3-mem` diagnostic build. That build deliberately removes CEU/SAT;
adding this source there alone would not enable security enforcement.
Do not load or flash a new image until functional, timing and board gates
pass, including configuration-write completion and fault-path behavior.
