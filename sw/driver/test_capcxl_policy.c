/* SPDX-License-Identifier: GPL-2.0-only */
#include "capcxl_policy.h"
#include <assert.h>
#include <stdio.h>

int main(void)
{
        struct capcxl_policy_snapshot reset = {
                .status = 27, .capacity = 1ULL << 32,
                .hpa = 0x4080000000ULL, .size = 1ULL << 32,
                .diagnostic = 0x20261011000103deULL,
        }, good, bad;
        assert(capcxl_check_policy(&reset) == CAPCXL_CHECK_DISARMED);
        good = reset;
        good.status = 26;
        good.cap[0] = good.hpa;
        good.cap[1] = good.hpa + good.size;
        good.cap[2] = 0x200000002ULL;
        good.cap[3] = 0x16;
        good.sat_live = 1;
        good.sat_meta = (1ULL << 48) | (3ULL << 29) | (1ULL << 28);
        good.sat_base = good.hpa;
        good.sat_size = good.size;
        assert(capcxl_check_policy(&good) == CAPCXL_CHECK_READY);
        good.status = 24; /* live traffic need not be idle */
        assert(capcxl_check_policy(&good) == CAPCXL_CHECK_READY);
        good.status = 27;
        assert(capcxl_check_policy(&good) == CAPCXL_CHECK_PAUSED);
        good.status = 26;
#define REJECT(change) do { bad = good; change; assert(capcxl_check_policy(&bad) == CAPCXL_CHECK_INVALID); } while (0)
        REJECT(bad.status = ~0ULL);
        REJECT(bad.status |= 4);
        REJECT(bad.status &= ~8ULL);
        REJECT(bad.status &= ~16ULL);
        REJECT(bad.status = 25); /* paused but not drained */
        REJECT(bad.diagnostic ^= 1);
        REJECT(bad.diagnostic ^= 1ULL << 6);
        REJECT(bad.diagnostic ^= 1ULL << 16);
        REJECT(bad.capacity = 0);
        REJECT(bad.size += 64);
        REJECT(bad.hpa = ~63ULL);
        REJECT(bad.hpa++);
        REJECT(bad.cap[0]--);
        REJECT(bad.cap[1]++);
        REJECT(bad.cap[2] ^= 2); /* revoked epoch */
        REJECT(bad.cap[3] ^= 1); /* upper current-epoch bit */
        REJECT(bad.cap[3] &= ~16ULL); /* invalid tag */
        REJECT(bad.cap[3] |= 32); /* sealed */
        REJECT(bad.cap[3] |= 64); /* laboratory CEU bypass is not production authority */
        REJECT(bad.cap[3] |= 8); /* execute permission not granted by driver */
        REJECT(bad.sat_live = 2);
        REJECT(bad.sat_live = 0);
        REJECT(bad.sat_meta ^= 1ULL << 48);
        REJECT(bad.sat_base--);
        REJECT(bad.sat_size++);
        bad = reset; bad.cap[3] = 16;
        assert(capcxl_check_policy(&bad) == CAPCXL_CHECK_INVALID);
        good.capacity = good.size = good.sat_size = 32ULL << 30;
        good.cap[1] = good.hpa + good.size;
        assert(capcxl_check_policy(&good) == CAPCXL_CHECK_READY);
        REJECT(bad.capacity = 64ULL << 30);
        REJECT(bad.size = 32ULL << 30 | 64);
        REJECT(bad.sat_size = 4ULL << 30);
        REJECT(bad.cap[1] = good.hpa + (4ULL << 30));
        good.abi = 3; good.payload_bytes = 33317453824ULL;
        good.metadata_bytes = 1041170432ULL; good.object_status = 6;
        good.retired_page = 0x53fac7000ULL; good.spare_page = 0x7fffff000ULL;
        assert(capcxl_check_policy(&good) == CAPCXL_CHECK_READY);
        REJECT(bad.payload_bytes += 2097152);
        REJECT(bad.metadata_bytes--);
        REJECT(bad.object_status = 0);
        REJECT(bad.object_status = 7);
        REJECT(bad.object_status |= 8);
        REJECT(bad.object_status |= 16);
        REJECT(bad.object_status |= 32);
        REJECT(bad.object_status |= 64);
        REJECT(bad.capacity = 4ULL << 30);
        REJECT(bad.retired_page += 4096);
        REJECT(bad.spare_page -= 4096);
        good.abi = 4;
        assert(capcxl_check_policy(&good) == CAPCXL_CHECK_READY);
        REJECT(bad.object_status = 0);
        REJECT(bad.payload_bytes++);
        REJECT(bad.metadata_bytes--);
        good.status = 27;
        assert(capcxl_check_policy(&good) == CAPCXL_CHECK_PAUSED);
        REJECT(bad.status = 25);
        puts("PASS: disarmed, paused, active, busy and malformed/revoked/lab-bypass policy cases");
        return 0;
}
