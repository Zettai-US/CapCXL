# PF0 Metadata Integration Contract

Date: 2026-09-28. Status: integration requirements and decision gates, not an
implemented transport or an enabled board datapath.

The existing requirement is a hardware capability checker and FAM page
walker, without a soft CPU. Preserve the direction and limitations in
[Hardware CHERI CEU and FAM Page Walker](CAPCXL_CHERI_HARDWARE_CEU.md).
Do not silently replace it with a region ACL and claim CHERI enforcement.

## Active Path And Blocker

The current board top instantiates `capcxl_hdm_interceptor`, legacy
`capability_extension_unit`, and SRAM for HDM0. The interceptor zero-extends
a 52-bit address; the legacy checker expects token bits 62:57. These bits
cannot arrive through that address port. The updated regression still
observes CEU checks followed by a fault, with zero backend payload traffic.

`capcxl_cheri_ceu` is a separate, tested core. It accepts trusted, expanded
capability metadata and context configuration, but the board does not
instantiate or supply those inputs. It is not a drop-in transport fix.

Keep the active path fail-closed until the missing sources below exist.
Widening the local wire, inventing tags, using an address bit as provenance,
or disabling the checker is not an acceptable integration solution.

## Required Request Tuple

| Information | Intended source | Current integration status |
| --- | --- | --- |
| Address, operation, complete byte footprint, transaction ID | Accepted HDM request, with supported burst rules | Physical address/control available; future CEU adapter must preserve the full footprint and response identity |
| Authenticated security context | Trusted host/interface binding established by management | Missing for per-request capability selection; no process identity should be inferred from an AXI ID |
| Capability reference or equivalent authenticated selection | Real transport or protected context/address binding | Missing from active HDM0; a guessed integer is not capability provenance |
| Tag, sealed state, base64, exclusive top65, permissions | Protected device metadata or verified native capability transport | Inputs exist on the new core; trusted lookup/transport is not connected |
| Current generation and capability generation | Protected management state | Core checks exist; management commit/drain integration is missing |
| Translation root and protected page/data apertures | Trusted context table | Supplied externally to the core; authenticated context selection is missing |
| PTE memory, response identity, errors, timeout/cancellation | Protected metadata backend and protocol adapter | Standalone walker tested; board metadata backend is not connected |
| Physical-page ownership authorization | Protected allocation/mapping metadata | Still an integration requirement beyond a successful translation |

The expanded representation is an internal checker interface, not a native
compressed CHERI encoding. Native tag preservation, derivation, and
capability-load/store semantics require their own implementation.

## Realizable Transport Choices

These choices are not interchangeable security claims:

1. **Trusted context/address lookup for ordinary HDM traffic.** Bind a trusted
   context and physical region to device-resident object metadata. This can
   enforce context/object access policy, but cannot distinguish two original
   pointers that produce the same device-visible request. It does not by
   itself establish pointer-capability provenance.
2. **Explicit capability-bearing commands.** A command queue can carry an
   operation, object reference, generation, address/offset, length and data.
   Authentication and protected metadata determine authority, not the caller's
   supplied valid bit. This is a practical prototype interface, but changes
   the programming model from ordinary transparent loads/stores. An integer
   handle plus ACL must still not be advertised as native CHERI provenance.
3. **Native/custom capability transport.** Integrate an actual source of
   capability identity, tag and context at the host/IP boundary, with an
   agreed encoding and tag-preserving semantics. A testbench sideband alone
   proves only the checker, not the physical transport.

Before changing the active board wiring, select a realizable path and state
its security claim explicitly. The current repository has not established
the necessary upstream contract for any native per-pointer capability path.

## Management And Revocation

Configuration ports and writable allocator headers are not automatically a
trusted management plane. Identify who may provision metadata and how
unauthorized writes are rejected before treating any metadata tag as authority.

The initial safe software-visible update protocol should be:

1. Stop admission for the affected context/object.
2. Drain or explicitly cancel its outstanding authorization, page walks and
   data transactions, including stalled final responses.
3. Disable old authority, update mapping/bounds/permissions/generation, and
   invalidate relevant cached translations and authorizations.
4. Publish the new valid metadata atomically and acknowledge completion.
5. Resume admission; only reuse freed storage after the revoke acknowledgement
   and any required host-coherence handling have completed.

The new core's `context_quiescent` covers that core, not a future interceptor's
pending backend transactions or CPU caches. Do not use it alone as a global
revocation acknowledgement. Generation reuse/wrap needs explicit anti-ABA
handling; reset does not make late backend responses disappear.

The SAT regression added in this change tests **quiesced** disable/update/enable
and old-region denial. It does not implement atomic management updates under
live traffic, cancellation of accepted requests, or host-cache invalidation.

## Integration Acceptance Gates

- No trusted context or capability metadata: fault, zero data-backend traffic.
- Forged context, tag, handle, rights, generation or allocator header: rejected
  against protected authority, with no software-enforcement fallback.
- Check the whole request and every required translated page before forwarding
  any payload; unsupported shapes fault rather than silently shrinking bounds.
- Successful translation without page/object authorization must still fault.
- Invalid capability must not initiate page-table or data access.
- Revocation acknowledgement must not precede the promised drain/invalidation.
- Stale walk/backend responses must never satisfy a newer transaction.
- Preserve IDs, error status, lengths and response stability under backpressure.
- A datapath-block negative control must stop the end-to-end transaction test.

The ordinary HDM0 probe remains the mandatory negative control until these
gates are met. Isolated CHERI-core tests may run meanwhile, but must remain
labeled core-only and must not turn PF0's blocked status into a passing result.
