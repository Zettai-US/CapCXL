/* SPDX-License-Identifier: MIT */
/* Single-host, frozen-directory workloads using the upstream allocator APIs.
 * All modes hold the same mutation mutex for the measurement phase.
 * Borrow validates capabilities once while holding that mutex; it is not a
 * general replacement for live per-object checks or a hardware offload.
 */
#define _GNU_SOURCE
#include "shm_internal.h"
#include "shm_cap.h"
#include <errno.h>
#include <inttypes.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

static uint64_t now(void)
{
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC_RAW, &t)) abort();
    return (uint64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}

static void check(int ok, const char *why)
{
    if (!ok) { fprintf(stderr, "FAIL %s errno=%d\n", why, errno); exit(1); }
}

static void flush_range(void *p, size_t bytes)
{
    uintptr_t end = (uintptr_t)p + bytes;
    for (uintptr_t x = (uintptr_t)p & ~(uintptr_t)63; x < end; x += 64)
        __asm__ volatile("clflush (%0)" :: "r"(x) : "memory");
    __asm__ volatile("mfence" ::: "memory");
}

int main(int argc, char **argv)
{
    check(argc == 5, "usage: allocator-bench posix|dax PATH hot|scan REPEATS");
    const int dax = !strcmp(argv[1], "dax"), scan = !strcmp(argv[3], "scan");
    check(dax || !strcmp(argv[1], "posix"), "backend");
    check(scan || !strcmp(argv[3], "hot"), "workload");
    unsigned reps = (unsigned)strtoul(argv[4], NULL, 10);
    check(reps >= 3 && reps <= 31, "repeat count");
    const size_t n = scan ? 8192 : 16384;
    const size_t object_bytes = scan ? 32768 : 64;
    const size_t region_bytes = scan ? 512UL << 20 : 8UL << 20;
    const unsigned rounds = scan ? 1 : 128;
    shm_region_open_opts_t opts = { .backend = dax ? SHM_BACKEND_DAX : SHM_BACKEND_POSIX,
        .flags = SHM_OPEN_CREATE, .dir_capacity = n, .mode = 0600 };
    shm_region_t *r = NULL;
    check(shm_region_open(argv[2], region_bytes, &opts, &r) == 0, "open region");
    shm_off_t *offsets = calloc(n, sizeof(*offsets));
    shm_cap_t *caps = calloc(n, sizeof(*caps));
    void **borrowed = calloc(n, sizeof(*borrowed));
    check(offsets && caps && borrowed, "local handles");
    uint64_t expected = 0;
    for (size_t i = 0; i < n; i++) {
        uint64_t id;
        check(shm_alloc(r, object_bytes, NULL, 42, SHM_PERM_DEFAULT, 0,
                        &id, &offsets[i]) == 0, "allocate object");
        caps[i] = shm_cap_derive(r, offsets[i], 42, SHM_PERM_DEFAULT, SHM_PERM_READ);
        uint64_t *p = shm_ptr(r, offsets[i], 42, SHM_PERM_DEFAULT, SHM_PERM_WRITE);
        check(p && !shm_cap_is_null(caps[i]), "derive object");
        for (size_t j = 0; j < (scan ? object_bytes / 8 : 1); j++) {
            p[j] = (i * 131 + j * 17) ^ UINT64_C(0x5ab1cd77);
            if (!scan || j % 8 == 0) expected += p[j];
        }
    }
    expected *= rounds;
    const char *names[] = { "offset_check_each", "cap_check_each", "cap_borrow_phase" };
    /* Repetitions rotate mode order, keeping conditions paired. */
    for (unsigned rep = 0; rep < reps; rep++) for (unsigned turn = 0; turn < 3; turn++) {
        unsigned mode = (rep + turn) % 3;
        check(pthread_mutex_lock(&shm_rh(r)->mutex) == 0, "freeze directory");
        /* A cold start for all modes. Flush is outside the measured phase. */
        flush_range(shm_region_base(r), region_bytes);
        if (!scan) { /* Warm the same live metadata and data for hot checks. */
            volatile uint64_t warm = 0;
            for (size_t i = 0; i < n; i++) {
                volatile uint64_t *p = shm_cap_deref(r, caps[i], SHM_PERM_READ);
                check(p != NULL, "warm capability"); warm += *p;
            }
            (void)warm;
        }
        uint64_t start = now(), sum = 0;
        if (mode == 2) for (size_t i = 0; i < n; i++) {
            borrowed[i] = shm_cap_deref(r, caps[i], SHM_PERM_READ);
            check(borrowed[i] != NULL, "borrow validation");
        }
        for (unsigned round = 0; round < rounds; round++) for (size_t i = 0; i < n; i++) {
            volatile uint64_t *p;
            if (mode == 0) p = shm_ptr(r, offsets[i], 42, SHM_PERM_DEFAULT, SHM_PERM_READ);
            else if (mode == 1) p = shm_cap_deref(r, caps[i], SHM_PERM_READ);
            else p = borrowed[i];
            check(p != NULL, "resolved pointer");
            if (scan) for (size_t j = 0; j < object_bytes / 8; j += 8) sum += p[j];
            else sum += *p;
        }
        uint64_t ns = now() - start;
        check(pthread_mutex_unlock(&shm_rh(r)->mutex) == 0, "release directory");
        check(sum == expected, "workload checksum");
        printf("{\"backend\":\"%s\",\"workload\":\"%s\",\"mode\":\"%s\",\"rep\":%u,"
               "\"ns\":%" PRIu64 ",\"objects\":%zu,\"object_bytes\":%zu,\"rounds\":%u,"
               "\"cpu\":%d,\"checksum\":%" PRIu64 ",\"borrow_setup_included\":true}\n",
               argv[1], argv[3], names[mode], rep, ns, n, object_bytes, rounds, sched_getcpu(), sum);
        fflush(stdout);
    }
    /* Return all dirty lines before the caller may revoke device authority. */
    flush_range(shm_region_base(r), region_bytes);
    shm_region_close(r, !dax);
    free(borrowed); free(caps); free(offsets);
    return 0;
}
