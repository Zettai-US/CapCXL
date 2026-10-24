/* SPDX-License-Identifier: MIT */
#ifndef CAPCXL_OPT_COPY_H
#define CAPCXL_OPT_COPY_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Explicit fixture opt-in: no change to global libc or memory cache policy. */
int bs_opt_mode(void);
void bs_copy_profile(const char *family);
void bs_response_reused(void);
void bs_copy_read(void *dst, const void *src, size_t bytes);
void bs_copy_write(void *dst, const void *src, size_t bytes);
void bs_copy_reset(void);
void bs_copy_report(const char *family, size_t private_bytes, unsigned long long prepare_ns);
#ifdef __cplusplus
}
#endif
#endif
