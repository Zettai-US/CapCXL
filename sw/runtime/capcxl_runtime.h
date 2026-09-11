/* SPDX-License-Identifier: MIT */
#ifndef CAPCXL_RUNTIME_H
#define CAPCXL_RUNTIME_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define CAPCXL_LAM_BIT_HI      62u
#define CAPCXL_LAM_BIT_LO      57u
#define CAPCXL_TOKEN_WIDTH     6u
#define CAPCXL_TOKEN_MASK      ((1ull << CAPCXL_TOKEN_WIDTH) - 1ull)
#define CAPCXL_LAM_MASK        (CAPCXL_TOKEN_MASK << CAPCXL_LAM_BIT_LO)

#define CAPCXL_PERM_READ       0x1u
#define CAPCXL_PERM_WRITE      0x2u
#define CAPCXL_PERM_EXEC       0x4u
#define CAPCXL_PERM_RW         (CAPCXL_PERM_READ | CAPCXL_PERM_WRITE)
#define CAPCXL_PERM_RWX        (CAPCXL_PERM_RW | CAPCXL_PERM_EXEC)

typedef struct capcxl_runtime_stats {
    int initialized;
    int hw_enabled;
    int lam_enabled;
    int amx_enabled;
    uint64_t ceu_status;
    uint64_t fault_info;
    uint32_t active_regions;
    uint32_t shadow_slots;
    unsigned long tagged_regions;
} capcxl_runtime_stats_t;

int __capcxl_runtime_init(void);
void __capcxl_runtime_fini(void);

void *__capcxl_register_region(void *ptr, size_t size, uint32_t perms);
void __capcxl_revoke_region(void *ptr);
void *__capcxl_realloc(void *ptr, size_t size);

void *__capcxl_strip_pointer(const void *ptr);
void *__capcxl_pad_pointer(const void *ptr, uint64_t lam_value);

int __capcxl_runtime_enable_lam(void);
int __capcxl_runtime_enable_amx(void);
int __capcxl_runtime_stats(capcxl_runtime_stats_t *stats);

#ifdef __cplusplus
}
#endif

#endif /* CAPCXL_RUNTIME_H */
