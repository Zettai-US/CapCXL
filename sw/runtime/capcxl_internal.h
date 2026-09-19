/* SPDX-License-Identifier: MIT */
#ifndef CAPCXL_INTERNAL_H
#define CAPCXL_INTERNAL_H

#include <stdint.h>

#include "capcxl_runtime.h"

/* Must match META_TABLE_DEPTH in rtl/capcxl_pkg.sv. */
#define CAPCXL_META_TABLE_DEPTH 4096u

/* CEU metadata doorbell offsets (must match rtl/capcxl_pkg.sv). */
#define CAPCXL_MMIO_META_PAGE  0x0300u
#define CAPCXL_MMIO_META_BASE  0x0308u
#define CAPCXL_MMIO_META_BOUND 0x0310u
#define CAPCXL_MMIO_META_CTRL  0x0318u
#define CAPCXL_MMIO_META_CFG   0x0320u
#define CAPCXL_MMIO_META_FLUSH 0x0328u

/* CTRL word layout (see rtl/capcxl_pkg.sv MMIO_META_CTRL):
 *   [11:0]  entry index (hash of the 4KB page number)
 *   [15]    valid
 *   [18:16] perms
 *   [29:24] token
 */
#define CAPCXL_META_CTRL(idx, valid, perms, token)                \
    ((uint64_t)(idx) | ((uint64_t)(valid) << 15) |                \
     ((uint64_t)(perms) << 16) | ((uint64_t)(token) << 24))

int __capcxl_hw_enabled(void);
uint8_t __capcxl_hw_key(void);
uint8_t __capcxl_hw_token_alloc(void);
void __capcxl_hw_token_free(uint8_t token);
int __capcxl_hw_program_meta(uint32_t idx, uint64_t page, uint64_t base,
                             uint64_t bound, uint8_t token, uint8_t perms);
void __capcxl_hw_clear_meta(uint32_t idx);
void __capcxl_malloc_set_dpa_base(uint64_t dpa_base);

#endif /* CAPCXL_INTERNAL_H */
