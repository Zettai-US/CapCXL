/* SPDX-License-Identifier: MIT */
#ifndef CAPCXL_SHARED_RECORD_H
#define CAPCXL_SHARED_RECORD_H
#include <stdint.h>

/* Private process bookkeeping, not a wire capability or kernel ABI.
 * Keep the full logical key and grant fd. Derive mapped length from requested
 * bytes; represent aligned addresses relative to the fixed allocator arenas.
 * meta: VA page[20:0], backing page[34:21], alignment log2[40:35],
 *       local LAM tag[46:41], owner[47]. Upper bits are reserved and zero.
 * A zero VA page denotes an unused record (the arena's first page is a guard).
 */
struct allocation {
    uint64_t key[2];
    uint64_t meta;
    uint32_t bytes;
    int32_t fd;
};
_Static_assert(sizeof(struct allocation) == 32, "local allocation record must be 32 B");
#define RECORD_VA_MASK ((UINT64_C(1) << 21) - 1)
#define RECORD_BACKING_SHIFT 21
#define RECORD_BACKING_MASK ((UINT64_C(1) << 14) - 1)
#define RECORD_ALIGN_SHIFT 35
#define RECORD_TAG_SHIFT 41
#define RECORD_OWNER (UINT64_C(1) << 47)

static inline unsigned record_va_page(const struct allocation *a)
{ return (unsigned)(a->meta & RECORD_VA_MASK); }
static inline unsigned record_backing_page(const struct allocation *a)
{ return (unsigned)((a->meta >> RECORD_BACKING_SHIFT) & RECORD_BACKING_MASK); }
static inline unsigned record_alignment_log2(const struct allocation *a)
{ return (unsigned)((a->meta >> RECORD_ALIGN_SHIFT) & 63); }
static inline unsigned record_tag(const struct allocation *a)
{ return (unsigned)((a->meta >> RECORD_TAG_SHIFT) & 63); }
static inline int record_owner(const struct allocation *a)
{ return !!(a->meta & RECORD_OWNER); }
#endif
