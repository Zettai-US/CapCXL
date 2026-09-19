#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#ifndef EP
#define EP "/sys/bus/pci/devices/0003:01:00.0"
#endif
#ifndef ROOT
#define ROOT "/sys/bus/pci/devices/0003:00:00.0/config"
#endif
#define SCRATCH 0x1000u
#define WORDS 64u
#define MAP_SIZE 8192u
static int root_fd;

static uint32_t config(int fd, off_t offset, size_t bytes)
{
    unsigned char b[4] = {0};
    if (pread(fd, b, bytes, offset) != (ssize_t)bytes) {
        perror("PCI config read");
        exit(3);
    }
    return (uint32_t)b[0] | ((uint32_t)b[1] << 8) |
           ((uint32_t)b[2] << 16) | ((uint32_t)b[3] << 24);
}

static int healthy(void)
{
    uint32_t dpc = config(root_fd, 0x278, 2);
    uint32_t link = config(root_fd, 0x82, 2);
    return config(root_fd, 0, 4) == 0xabcd16c3 &&
           (config(root_fd, 0x270, 4) & 0xffff) == 0x001d &&
           dpc != 0xffff && !(dpc & 1) && link != 0xffff &&
           (link & 0x23ff) == 0x2105 &&
           !config(root_fd, 0x104, 4) && !config(root_fd, 0x110, 4) &&
           !config(root_fd, 0x130, 4);
}

static void guard(void)
{
    if (!healthy()) {
        fputs("STOP: root error or non-Gen5-x16 link; no further endpoint access\n", stderr);
        exit(3);
    }
}

static void io_fence(void)
{
#if defined(__riscv)
    __asm__ volatile("fence iorw, iorw" ::: "memory");
#elif defined(__aarch64__)
    __asm__ volatile("dsb sy" ::: "memory");
#elif defined(__x86_64__)
    __asm__ volatile("mfence" ::: "memory");
#else
#error Unsupported MMIO architecture
#endif
}

static double now(void)
{
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t)) exit(2);
    return t.tv_sec + t.tv_nsec * 1e-9;
}

int main(int argc, char **argv)
{
    char *end;
    unsigned long batches = 128;
    if (argc > 2 || geteuid()) return 2;
    if (argc == 2) {
        errno = 0;
        batches = strtoul(argv[1], &end, 10);
        if (errno || *end || batches < 1 || batches > 16384) return 2;
    }
    if (!access(EP "/driver", F_OK)) {
        fputs("STOP: endpoint driver bound\n", stderr); return 3;
    }
    root_fd = open(ROOT, O_RDONLY);
    if (root_fd < 0) { perror(ROOT); return 2; }
    guard();
    int cfg = open(EP "/config", O_RDONLY);
    if (cfg < 0) { perror("endpoint config"); return 2; }
    if (config(cfg, 0, 4) != 0x0ddb8086 || !(config(cfg, 4, 2) & 2)) {
        fputs("STOP: unexpected endpoint or memory decode disabled\n", stderr); return 3;
    }
    close(cfg);
    guard();
    FILE *resources = fopen(EP "/resource", "r");
    uint64_t start = 0, finish = 0, flags = 0;
    if (!resources) return 2;
    for (unsigned i = 0; i <= 2; i++)
        if (fscanf(resources, "%" SCNx64 " %" SCNx64 " %" SCNx64,
                   &start, &finish, &flags) != 3) return 2;
    fclose(resources);
    if (!start || finish < start || finish - start + 1 < MAP_SIZE ||
        !(flags & 0x200) || (flags & (0x20000000 | 0x10000000))) {
        fputs("STOP: BAR2 is not an assigned enabled memory resource\n", stderr); return 3;
    }
    int fd = open(EP "/resource2", O_RDWR | O_SYNC);
    if (fd < 0) { perror("BAR2 resource2"); return 3; }
    struct stat st;
    if (fstat(fd, &st) || st.st_size < MAP_SIZE) return 3;
    void *mapping = mmap(NULL, MAP_SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    close(fd);
    if (mapping == MAP_FAILED) { perror("mmap BAR2"); return 3; }
    volatile uint64_t *bar = mapping;
    guard();
    uint64_t identity = bar[0]; io_fence(); guard();
    uint64_t abi = bar[2]; io_fence(); guard();
    uint64_t size = bar[3]; io_fence(); guard();
    if (identity != UINT64_C(0x43415043584c0001) ||
        abi != UINT64_C(0x5343524154434801) || size != WORDS * 8) {
        fputs("STOP: dedicated scratch ABI not present; no writes\n", stderr); return 3;
    }
    volatile uint64_t *scratch = bar + SCRATCH / 8;
    uint64_t saved[WORDS];
    for (unsigned i = 0; i < WORDS; i++) { guard(); saved[i] = scratch[i]; }
    guard();
    uint64_t bytes_before = bar[4], writes_before = bar[5];
    io_fence(); guard();
    int failed = 0;
    double elapsed = 0;
    for (unsigned long batch = 0; batch < batches; batch++) {
        guard();
        double begin = now();
        for (unsigned i = 0; i < WORDS; i++)
            scratch[i] = UINT64_C(0xa55a3cc35aa5c33c) ^ (batch * WORDS + i);
        io_fence();
        guard();
        uint64_t drain = scratch[WORDS - 1];
        io_fence();
        elapsed += now() - begin;
        guard();
        if (drain != (UINT64_C(0xa55a3cc35aa5c33c) ^ (batch * WORDS + WORDS - 1))) {
            failed = 1; break;
        }
    }
    if (!failed)
        for (unsigned i = 0; i < WORDS; i++) {
            guard();
            if (scratch[i] != (UINT64_C(0xa55a3cc35aa5c33c) ^ ((batches - 1) * WORDS + i)))
                failed = 1;
        }
    guard();
    uint64_t bytes_after = bar[4], writes_after = bar[5];
    io_fence(); guard();
    if (bytes_after - bytes_before != batches * WORDS * 8 ||
        writes_after - writes_before != batches * WORDS) failed = 1;
    printf("batches=%lu bytes_accepted=%" PRIu64 " writes_accepted=%" PRIu64
           " seconds=%.9f guarded_UC_write_drain_MBps=%.6f verified=%s\n",
           batches, bytes_after - bytes_before, writes_after - writes_before,
           elapsed, elapsed > 0 ? batches * WORDS * 8 / elapsed / 1e6 : 0,
           failed ? "false" : "true");
    // Restore only while the root remains healthy; counter reads are side-effect free.
    for (unsigned i = 0; i < WORDS; i++) { guard(); scratch[i] = saved[i]; }
    io_fence(); guard();
    for (unsigned i = 0; i < WORDS; i++) {
        guard();
        if (scratch[i] != saved[i]) failed = 1;
    }
    io_fence(); guard();
    puts(failed ? "FAIL: scratch verification" : "PASS: scratch data, device counters, restoration");
    munmap(mapping, MAP_SIZE);
    close(root_fd);
    return failed ? 1 : 0;
}
