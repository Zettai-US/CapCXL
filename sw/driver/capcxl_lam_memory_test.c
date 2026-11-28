/* SPDX-License-Identifier: MIT */
/* Real CPU LAM data-path test. Tags do NOT carry authority to native CXL. */
#define _GNU_SOURCE
#include <asm/prctl.h>
#include <cpuid.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/reboot.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

#ifndef ARCH_GET_UNTAG_MASK
#define ARCH_GET_UNTAG_MASK 0x4001
#define ARCH_ENABLE_TAGGED_ADDR 0x4002
#define ARCH_GET_MAX_TAG_BITS 0x4003
#endif

#define TAG_MASK (UINT64_C(63) << 57)
static uint64_t reads, writes, atomics;

static uint64_t load64(uintptr_t p)
{
    uint64_t v;
    __asm__ volatile("movq (%1), %0" : "=r"(v) : "r"(p) : "memory");
    reads++;
    return v;
}

static void store64(uintptr_t p, uint64_t v)
{
    __asm__ volatile("movq %1, (%0)" :: "r"(p), "r"(v) : "memory");
    writes++;
}

static uintptr_t tagged(uintptr_t p, unsigned int tag)
{
    return p | ((uint64_t)(tag & 63) << 57);
}

static uint64_t pattern(uint64_t word, unsigned int pass)
{
    uint64_t x = word ^ (UINT64_C(0x9e3779b97f4a7c15) * (pass + 1));
    x ^= x >> 30; x *= UINT64_C(0xbf58476d1ce4e5b9);
    x ^= x >> 27; x *= UINT64_C(0x94d049bb133111eb);
    return x ^ (x >> 31);
}

static void flush(uintptr_t base, size_t bytes)
{
    for (size_t off = 0; off < bytes; off += 64)
        __asm__ volatile("clflush (%0)" :: "r"(base + off) : "memory");
    __asm__ volatile("mfence" ::: "memory");
}

static int fail(const char *stage)
{
    printf("LAM_RESULT {\"passed\":false,\"stage\":\"%s\",\"errno\":%d,"
           "\"pointer_key_enforcement\":false}\n", stage, errno);
    return 1;
}

static void expected_fault(int signal)
{
    _exit(128 + signal);
}

static int test(int argc, char **argv)
{
    int dax = argc == 5 && strcmp(argv[1], "--dax") == 0;
    if (argc != 1 && !(argc == 2 && strcmp(argv[1], "--dram") == 0) && !dax) {
        fprintf(stderr, "Usage: %s [--dram | --dax DEVICE OFFSET BYTES]\n", argv[0]);
        return 2;
    }
    size_t bytes = 2 * 1024 * 1024;
    uint64_t offset = 0;
    if (dax) {
        char *end;
        errno = 0; offset = strtoull(argv[3], &end, 0);
        if (errno || *end || argv[3][0] == '-') return fail("offset_argument");
        errno = 0; bytes = strtoull(argv[4], &end, 0);
        if (errno || *end || argv[4][0] == '-' || bytes < 2 * 1024 * 1024 ||
            bytes > UINT64_C(1) << 30 || bytes % (2 * 1024 * 1024) ||
            offset % (2 * 1024 * 1024) || offset > INT64_MAX - bytes)
            return fail("size_argument");
    }
    unsigned int a, b, c, d;
    if (!__get_cpuid_count(7, 1, &a, &b, &c, &d) || !(a & (1U << 26))) {
        errno = ENOTSUP;
        return fail("cpuid_lam");
    }
    unsigned long max_bits = 0, mask = 0;
    if (syscall(SYS_arch_prctl, ARCH_GET_MAX_TAG_BITS, &max_bits))
        return fail("get_max_tag_bits");
    if (max_bits != 6) return fail("unexpected_max_tag_bits");
    if (syscall(SYS_arch_prctl, ARCH_GET_UNTAG_MASK, &mask) || mask != ULONG_MAX)
        return fail("lam_initially_disabled");
    void *anonymous = mmap(NULL, 4096, PROT_READ | PROT_WRITE,
                           MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (anonymous == MAP_FAILED) return fail("negative_mmap");
    *(volatile uint64_t *)anonymous = UINT64_C(0x1122334455667788);
    pid_t child = fork();
    if (child < 0) return fail("negative_fork");
    if (child == 0) {
        struct sigaction action = { .sa_handler = expected_fault };
        sigemptyset(&action.sa_mask);
        if (sigaction(SIGSEGV, &action, NULL)) _exit(90);
        (void)load64(tagged((uintptr_t)anonymous, 1));
        _exit(91); /* No LAM: a tagged machine load MUST fault. */
    }
    int status;
    if (waitpid(child, &status, 0) != child || !WIFEXITED(status) ||
        WEXITSTATUS(status) != 128 + SIGSEGV) return fail("lam_off_negative");
    munmap(anonymous, 4096);
    if (syscall(SYS_arch_prctl, ARCH_ENABLE_TAGGED_ADDR, 6UL))
        return fail("enable_lam_u57");
    if (syscall(SYS_arch_prctl, ARCH_GET_UNTAG_MASK, &mask) || mask != ~TAG_MASK)
        return fail("enabled_untag_mask");
    int fd = dax ? open(argv[2], O_RDWR | O_CLOEXEC) : -1;
    if (dax && fd < 0) return fail("open_dax");
    void *memory = mmap(NULL, bytes, PROT_READ | PROT_WRITE,
                       dax ? MAP_SHARED : MAP_PRIVATE | MAP_ANONYMOUS,
                       fd, (off_t)offset);
    if (memory == MAP_FAILED) return fail("map_payload");
    uintptr_t base = (uintptr_t)memory;
    if ((base & TAG_MASK) || base + bytes < base || ((base + bytes - 1) & TAG_MASK))
        return fail("mapping_address_bits");
    for (unsigned int pass = 0; pass < 3; pass++) {
        for (size_t i = 0; i < bytes / 8; i++)
            store64(tagged(base + 8 * i, i + 19 * pass), pattern(i, pass));
        for (unsigned int cold = 0; cold < 2; cold++) {
            if (cold) flush(base, bytes);
            for (size_t i = 0; i < bytes / 8; i++) {
                uint64_t actual = load64(tagged(base + 8 * i, i + 19 * pass + 17 + cold));
                if (actual != pattern(i, pass)) {
                    fprintf(stderr, "mismatch pass=%u cold=%u byte=%zu got=%016" PRIx64 "\n",
                            pass, cold, i * 8, actual);
                    errno = EIO; return fail("tagged_pattern_readback");
                }
            }
        }
    }
    /* Every writer tag must alias every reader tag: tags carry NO CEU key. */
    for (unsigned int writer = 0; writer < 64; writer++) {
        uint64_t expected = UINT64_C(0x51a7c00000000000) | writer;
        store64(tagged(base, writer), expected);
        flush(base, 64);
        for (unsigned int reader = 0; reader < 64; reader++)
            if (load64(tagged(base, reader)) != expected) return fail("cross_tag_alias");
    }
    store64(base, pattern(0, 2));
    for (unsigned int tag = 0; tag < 64; tag++) {
        uint64_t delta = 1;
        __asm__ volatile("lock xaddq %0, (%1)" : "+r"(delta) :
                         "r"(tagged(base + 64, tag)) : "memory", "cc");
        atomics++;
        if (delta != pattern(8, 2) + tag) return fail("tagged_atomic");
    }
    store64(base + 64, pattern(8, 2));
    flush(base, bytes);
    if (munmap(memory, bytes) || (fd >= 0 && close(fd))) return fail("unmap_close");
    printf("LAM_RESULT {\"passed\":true,\"scope\":\"%s\","
           "\"lam_u57\":true,\"tag_bits\":6,\"tag_variants\":64,"
           "\"untag_mask\":\"0x%016lx\",\"offset\":%" PRIu64 ","
           "\"bytes\":%zu,\"passes\":3,\"reads\":%" PRIu64 ","
           "\"writes\":%" PRIu64 ",\"atomics\":%" PRIu64 ","
           "\"lam_off_fault_verified\":true,\"cross_tag_alias_checks\":4096,"
           "\"all_tags_alias_same_storage\":true,\"pointer_key_enforcement\":false}\n",
           dax ? "native_lam_device_dax_data_path" : "cpu_lam_anonymous_dram",
           mask, offset, bytes, reads, writes, atomics);
    return 0;
}

int main(int argc, char **argv)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    int rc = test(argc, argv);
    if (getpid() == 1) {
        printf("LAM_GUEST_EXIT %d\n", rc);
        sync();
        reboot(RB_POWER_OFF);
        for (;;) pause();
    }
    return rc;
}
