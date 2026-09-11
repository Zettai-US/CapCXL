/* SPDX-License-Identifier: MIT */
#ifndef CAPCXL_MALLOC_H
#define CAPCXL_MALLOC_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Full libc allocation surface, backed by the CapCXL HDM arena with
 * CHERI-convention out-of-band headers and CEU metadata reservation. */
void *malloc(size_t size);
void *calloc(size_t nmemb, size_t size);
void *realloc(void *ptr, size_t size);
void free(void *ptr);
void *aligned_alloc(size_t alignment, size_t size);
int posix_memalign(void **memptr, size_t alignment, size_t size);
void *memalign(size_t alignment, size_t size);
void *valloc(size_t size);
void *pvalloc(size_t size);
size_t malloc_usable_size(void *ptr);

/* Number of currently tagged (hardware-metadata-reserved) allocations. */
unsigned long capcxl_malloc_tagged_count(void);

#ifdef __cplusplus
}
#endif

#endif /* CAPCXL_MALLOC_H */
