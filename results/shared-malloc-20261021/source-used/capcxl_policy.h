/* SPDX-License-Identifier: GPL-2.0-only */
/* ABI 2 context / ABI 3 directory-readiness audit, shared by the kernel and
 * host-side regression tests. This checks privileged context and directory
 * state, not x86 pointer tags or process identity. A snapshot is not a lease.
 */
#ifndef CAPCXL_POLICY_H
#define CAPCXL_POLICY_H
#ifdef __KERNEL__
#include <linux/types.h>
typedef u64 capcxl_u64;
#else
#include <stdint.h>
typedef uint64_t capcxl_u64;
#endif

struct capcxl_policy_snapshot {
        capcxl_u64 status, capacity, hpa, size, cap[4], diagnostic;
        capcxl_u64 sat_meta, sat_base, sat_size;
        unsigned int sat_live;
        unsigned int abi;
        capcxl_u64 object_status, payload_bytes, metadata_bytes;
        capcxl_u64 retired_page, spare_page;
};

enum capcxl_policy_check {
        CAPCXL_CHECK_INVALID = 0,
        CAPCXL_CHECK_DISARMED,
        CAPCXL_CHECK_PAUSED,
        CAPCXL_CHECK_READY,
};

static inline enum capcxl_policy_check
capcxl_check_policy(const struct capcxl_policy_snapshot *s)
{
        const capcxl_u64 limit = (capcxl_u64)1 << 52;
        const capcxl_u64 meta = ((capcxl_u64)1 << 48) |
                               ((capcxl_u64)3 << 29) | ((capcxl_u64)1 << 28);

        if (s->status & ~(capcxl_u64)31 || s->status & 4 ||
            !(s->status & 8) || !s->capacity ||
            s->capacity > ((capcxl_u64)32 << 30) ||
            (s->capacity & (((capcxl_u64)1 << 28) - 1)) ||
            s->diagnostic != (((capcxl_u64)0x20261011 << 32) |
                             ((capcxl_u64)1 << 16) | (30 << 5) | 30))
                return CAPCXL_CHECK_INVALID;
        if ((s->abi == 3 || s->abi == 4) &&
            (s->capacity != 34359738368ULL || s->payload_bytes != 33317453824ULL ||
             s->metadata_bytes != 1041170432ULL ||
             s->retired_page != 0x53fac7000ULL || s->spare_page != 0x7fffff000ULL ||
             (s->object_status != 0 && s->object_status != 6)))
                return CAPCXL_CHECK_INVALID;
        if ((s->status & 3) == 3 && s->sat_live == 0 &&
            !(s->cap[0] | s->cap[1] | s->cap[2] | s->cap[3]))
                return CAPCXL_CHECK_DISARMED;
        if ((s->abi == 3 || s->abi == 4) && s->object_status != 6)
                return CAPCXL_CHECK_INVALID;
        /* The shipped driver supports exactly one root-managed R/W context,
         * epoch 1, in the last SAT slot. Reject extra/widened authority.
         */
        if (!(s->status & 16) || !s->size || s->size > s->capacity ||
            s->hpa >= limit || s->size > limit - s->hpa ||
            ((s->hpa | s->size) & 63) ||
            s->cap[0] != s->hpa || s->cap[1] != s->hpa + s->size ||
            s->cap[2] != (capcxl_u64)0x200000002ULL || s->cap[3] != 0x16 ||
            s->sat_live != 1 || s->sat_meta != meta ||
            s->sat_base != s->hpa || s->sat_size != s->size)
                return CAPCXL_CHECK_INVALID;
        if (s->status & 1)
                return s->status & 2 ? CAPCXL_CHECK_PAUSED : CAPCXL_CHECK_INVALID;
        return CAPCXL_CHECK_READY;
}
#endif
