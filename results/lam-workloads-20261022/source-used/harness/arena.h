/* SPDX-License-Identifier: MIT */
#ifndef CAPCXL_LAM_BENCH_ARENA_H
#define CAPCXL_LAM_BENCH_ARENA_H
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>
#ifdef __cplusplus
extern "C" {
#endif
void bs_require(int ok, const char *what);
uint64_t bs_now(void);
void bs_open(size_t bytes);
void *bs_base(void);
size_t bs_bytes(void);
void *bs_alloc(size_t bytes, size_t alignment); /* setup-only, owner */
size_t bs_used(void);
void *bs_control_alloc(size_t bytes, size_t alignment);
void bs_prepare(void);
void bs_parent(pid_t child, unsigned rights);
void bs_child(void);
int bs_fork(unsigned rights); /* parent=0, recipient=1 */
void bs_barrier(void);
unsigned bs_new_lock(void);
void bs_lock(unsigned index);
void bs_unlock(unsigned index);
void bs_record(uint64_t operations, uint64_t ns, uint64_t checksum);
void bs_record_span(uint64_t operations, uint64_t start, uint64_t end, uint64_t checksum);
void bs_finish(const char *family, const char *config_json);
int bs_role(void);
int bs_lam(void);
#ifdef __cplusplus
}
#endif
#endif
