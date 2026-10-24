/* SPDX-License-Identifier: MIT */
#ifndef CAPCXL_SHARED_MALLOC_H
#define CAPCXL_SHARED_MALLOC_H
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>

/* Ordinary malloc ABI in an explicit thread-local allocation scope. Outside
 * that scope malloc uses libc; free/realloc dispatch by allocation ownership.
 * No implicit DRAM fallback is permitted inside a shared allocation scope.
 * This library replaces, and must not be preloaded with, the legacy runtime.
 */
enum { CAPCXL_LAM_OFF = 0, CAPCXL_LAM_REQUIRED = 1 };
enum { CAPCXL_SHARED_READ = 1, CAPCXL_SHARED_WRITE = 2 };
struct capcxl_shared_ticket {
    uint64_t key[2];
    uint64_t bytes;       /* requested size; backing isolation rounds to pages */
    uint64_t alignment;
};
struct capcxl_shared_stats {
    uint64_t live_objects, requested_bytes, backing_bytes;
    uint64_t allocations, imports, grants, withdrawals, destroys;
    uint64_t tag_mask, tag_checks, rejected_tags, reserved_va_bytes;
    int lam_enabled;
};

/* One allocator session owns [backing, backing+bytes). The caller must hold
 * the existing exclusive board policy lock for the entire session. Pass its
 * fd; the library duplicates it. /dev/capcxl-windows-test is RAM/MMIO only.
 * Initialize before creating threads. Fork children become import-only and
 * discard inherited allocation records/fds; grants are always explicit.
 */
int capcxl_shared_open(const char *device, int policy_lock_fd,
                       uint64_t backing, size_t bytes, int lam_mode);
int capcxl_shared_close(void); /* EBUSY until every local object is released */
int capcxl_shared_scope(int enabled); /* returns previous thread-local scope */
int capcxl_shared_export(const void *ptr, struct capcxl_shared_ticket *ticket);
int capcxl_shared_grant(const void *ptr, pid_t recipient, unsigned rights);
int capcxl_shared_withdraw(const void *ptr, pid_t recipient);
void *capcxl_shared_import(const struct capcxl_shared_ticket *ticket);
int capcxl_shared_get_stats(struct capcxl_shared_stats *stats);
/* Local process record only; excludes driver, FPGA, page-map and payload state. */
size_t capcxl_shared_record_bytes(void);
/* Only allocator/sharing API calls validate the local handle. Ordinary CPU
 * loads intentionally ignore LAM tag differences; authority is the installed
 * PID/window mapping, not the tag. Keys cross the ioctl/MMIO control path.
 */
#endif
