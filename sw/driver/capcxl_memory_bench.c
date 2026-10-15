/* SPDX-License-Identifier: GPL-2.0-only */
/* Destructive, single-thread devdax / ordinary-DRAM comparison kernels.
 * Requires exclusive ownership and an already validated memory grant.
 * Rates are software-kernel measurements, not raw CXL link bandwidth.
 * cc -O2 -Wall -Wextra -Werror -o capcxl-memory-bench capcxl_memory_bench.c
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <sched.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include <x86intrin.h>

static volatile uint64_t *memory;
static size_t bytes, words, lines;
static FILE *journal;
static unsigned iteration;

static void fail(const char *msg)
{
        fprintf(stderr, "FAIL: %s; errno=%d\n", msg, errno);
        exit(1);
}

static uint64_t number(const char *text)
{
        char *end;
        errno = 0;
        uint64_t value = strtoull(text, &end, 0);
        if (errno || !*text || *text == '-' || *end) fail("invalid number");
        return value;
}

static void fatal_signal(int sig)
{
        static const char msg[] = "FAIL: memory access signal\n";
        ssize_t ignored = write(STDERR_FILENO, msg, sizeof(msg) - 1);
        (void)ignored;
        _exit(128 + sig);
}

static void event(const char *phase)
{
        fprintf(journal, "{\"event\":\"%s\",\"iteration\":%u,\"bytes\":%zu}\n",
                phase, iteration, bytes);
        if (fflush(journal) || fsync(fileno(journal))) fail("journal sync");
}

static uint64_t now_ns(void)
{
        struct timespec t;
        if (clock_gettime(CLOCK_MONOTONIC_RAW, &t)) fail("clock_gettime");
        return (uint64_t)t.tv_sec * UINT64_C(1000000000) + t.tv_nsec;
}

static void flush_all(void)
{
        _mm_mfence();
        for (size_t i = 0; i < words; i += 8)
                _mm_clflush((const void *)(memory + i));
        _mm_mfence();
}

static uint64_t random64(uint64_t *state)
{
        uint64_t x = (*state += UINT64_C(0x9e3779b97f4a7c15));
        x = (x ^ (x >> 30)) * UINT64_C(0xbf58476d1ce4e5b9);
        x = (x ^ (x >> 27)) * UINT64_C(0x94d049bb133111eb);
        return x ^ (x >> 31);
}

static uint64_t bounded_random(uint64_t *state, uint64_t bound)
{
        /* Reject the short modulo bucket, preserving a uniform shuffle. */
        uint64_t x, threshold = (uint64_t)(-bound) % bound;
        do x = random64(state); while (x < threshold);
        return x % bound;
}

static uint64_t checksum(void)
{
        uint64_t sum = 0;
        for (size_t i = 0; i < words; i++) sum += memory[i];
        return sum;
}

static void result(const char *kernel, uint64_t elapsed, uint64_t accesses)
{
        if (!elapsed) fail("zero elapsed time");
        /* One dependent access loads one word from a distinct cache line.
         * Do not multiply these sparse accesses into a claimed bandwidth. */
        printf("{\"kernel\":\"%s\",\"iteration\":%u,\"working_set_bytes\":%zu,"
               "\"elapsed_ns\":%" PRIu64 ",\"accesses\":%" PRIu64,
               kernel, iteration, bytes, elapsed, accesses);
        if (accesses)
                printf(",\"mean_ns_per_dependent_load\":%.6f", (double)elapsed / accesses);
        else
                printf(",\"useful_GB_s\":%.6f", (double)bytes / elapsed);
        puts("}");
        fflush(stdout);
}

int main(int argc, char **argv)
{
        if (argc != 7) {
                fprintf(stderr, "Usage: %s --dram|/dev/daxN.M BYTES REPEATS CPU SEED JOURNAL\n", argv[0]);
                return 2;
        }
        bool dram = !strcmp(argv[1], "--dram");
        uint64_t requested = number(argv[2]), repeats = number(argv[3]);
        uint64_t cpu = number(argv[4]), seed = number(argv[5]);
        if (requested < 4096 || requested > UINT64_C(0x800000000) || requested % 64 ||
            repeats < 3 || repeats > 31 || cpu >= CPU_SETSIZE)
                fail("invalid size/repeat/CPU limits");
        bytes = requested; words = bytes / 8; lines = bytes / 64;
        cpu_set_t affinity;
        CPU_ZERO(&affinity); CPU_SET(cpu, &affinity);
        if (sched_setaffinity(0, sizeof(affinity), &affinity)) fail("CPU affinity");
        journal = fopen(argv[6], "wx");
        if (!journal) fail("create new journal (existing evidence is never appended)");
        signal(SIGBUS, fatal_signal); signal(SIGSEGV, fatal_signal);
        size_t map_bytes = (bytes + 2097151) & ~(size_t)2097151;
        int fd = -1;
        if (!dram) {
                if (strncmp(argv[1], "/dev/dax", 8) || strchr(argv[1] + 5, '/'))
                        fail("expected devdax device");
                fd = open(argv[1], O_RDWR | O_CLOEXEC | O_NOFOLLOW);
                struct stat st;
                if (fd < 0 || fstat(fd, &st) || !S_ISCHR(st.st_mode)) fail("open devdax");
                if (flock(fd, LOCK_EX | LOCK_NB)) fail("exclusive device lock");
                char path[160], text[64];
                if (snprintf(path, sizeof(path), "/sys/bus/dax/devices/%s/size", argv[1] + 5) >= (int)sizeof(path))
                        fail("device path too long");
                FILE *size_file = fopen(path, "r");
                if (!size_file || !fgets(text, sizeof(text), size_file)) fail("DAX size unavailable");
                fclose(size_file); text[strcspn(text, "\n")] = 0;
                if (map_bytes > number(text)) fail("mapping exceeds DAX capacity");
        }
        printf("{\"memory_kind\":\"%s\",\"bytes\":%zu,\"repeats\":%" PRIu64
               ",\"cpu\":%" PRIu64 ",\"seed\":%" PRIu64
               ",\"threads\":1,\"clock\":\"CLOCK_MONOTONIC_RAW\",\"cache_line_bytes\":64}\n",
               dram ? "ordinary_dram" : "devdax", bytes, repeats, cpu, seed);
        fflush(stdout);
        event(dram ? "INTENT_DRAM_MAP" : "INTENT_DEVDAX_MAP");
        memory = mmap(NULL, map_bytes, PROT_READ | PROT_WRITE,
                      dram ? MAP_PRIVATE | MAP_ANONYMOUS : MAP_SHARED, fd, 0);
        if (memory == MAP_FAILED) fail("mmap");

        event("INTENT_INITIALIZE");
        uint64_t sum_expected = 0;
        for (size_t i = 0; i < words; i++) {
                uint64_t value = UINT64_C(0x9e3779b97f4a7c15) * (i + 1);
                memory[i] = value; sum_expected += value;
        }
        for (iteration = 0; iteration < repeats; iteration++) {
                event("INTENT_COLD_SCALAR_READ");
                flush_all();
                uint64_t start = now_ns(), sum = checksum(), elapsed = now_ns() - start;
                if (sum != sum_expected) fail("read checksum mismatch");
                result("cold_scalar_read", elapsed, 0);
                event("COLD_SCALAR_READ_PASS");

                event("INTENT_CACHED_STORE_WRITEBACK");
                uint64_t value = UINT64_C(0x1234567890abcdef) ^ iteration;
                flush_all();
                start = now_ns();
                for (size_t i = 0; i < words; i++) memory[i] = value;
                flush_all();
                elapsed = now_ns() - start;
                sum_expected = value * words;
                if (checksum() != sum_expected) fail("write checksum mismatch");
                result("cached_store_and_writeback", elapsed, 0);
                event("CACHED_STORE_WRITEBACK_PASS");
        }

        /* Each line is visited exactly once before returning to the start.
         * The permutation is built in ordinary DRAM, outside timed regions. */
        event("INTENT_POINTER_RING_INITIALIZE");
        uint32_t *order = malloc(lines * sizeof(*order));
        if (!order) fail("allocate permutation");
        for (size_t i = 0; i < lines; i++) order[i] = i;
        uint64_t state = seed;
        for (size_t i = lines - 1; i > 0; i--) {
                size_t j = bounded_random(&state, i + 1);
                uint32_t t = order[i]; order[i] = order[j]; order[j] = t;
        }
        for (size_t i = 0; i < lines; i++) memory[(size_t)order[i] * 8] = (uint64_t)order[(i + 1) % lines] * 8;
        uint64_t first = (uint64_t)order[0] * 8;
        flush_all();
        for (size_t i = 0; i < lines; i++)
                if (memory[(size_t)order[i] * 8] != (uint64_t)order[(i + 1) % lines] * 8)
                        fail("pointer ring initialization readback");
        free(order);
        for (iteration = 0; iteration < repeats; iteration++) {
                event("INTENT_COLD_DEPENDENT_LOADS");
                flush_all();
                uint64_t index = first, start = now_ns();
                for (size_t i = 0; i < lines; i++) {
                        if (index >= words || index % 8) fail("corrupt pointer ring");
                        index = memory[index];
                }
                uint64_t elapsed = now_ns() - start;
                if (index != first) fail("pointer ring failed to return to start");
                result("cold_dependent_loads_with_bounds_check", elapsed, lines);
                event("COLD_DEPENDENT_LOADS_PASS");
        }
        event("BENCHMARK_PASS");
        flush_all();
        if (munmap((void *)memory, map_bytes)) fail("munmap");
        if (fd >= 0) close(fd);
        fclose(journal);
        return 0;
}
