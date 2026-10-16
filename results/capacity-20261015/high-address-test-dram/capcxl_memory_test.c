/* SPDX-License-Identifier: GPL-2.0-only */
/* Destructive test of an exclusively allocated, offline devdax region.
 * CPU cache lines are flushed between write and read phases. The timed rates
 * include flush / pattern checking costs and are not raw link bandwidth.
 * Build: cc -O2 -pthread -Wall -Wextra -Werror -o capcxl-memory-test capcxl_memory_test.c
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <pthread.h>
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
static size_t bytes;
static FILE *journal;
static unsigned pass;
static bool writing;
static pthread_mutex_t log_lock = PTHREAD_MUTEX_INITIALIZER;
struct worker { size_t begin, end; unsigned id; bool failed; };

static void fail(const char *message)
{
        fprintf(stderr, "FAIL: %s (%s)\n", message, strerror(errno));
        exit(1);
}

static uint64_t number(const char *s)
{
        char *end;
        errno = 0;
        uint64_t n = strtoull(s, &end, 0);
        if (errno || !*s || *s == '-' || *end) fail("invalid number");
        return n;
}

static void hardware_signal(int sig)
{
        static const char msg[] = "FAIL: SIGBUS/SIGSEGV during memory access\n";
        ssize_t ignored = write(STDERR_FILENO, msg, sizeof(msg) - 1);
        (void)ignored;
        _exit(128 + sig);
}

static void event(const char *kind, unsigned id, size_t begin, size_t end)
{
        pthread_mutex_lock(&log_lock);
        fprintf(journal, "{\"event\":\"%s\",\"pass\":%u,\"thread\":%u,\"begin\":%zu,\"end\":%zu}\n",
                kind, pass, id, begin, end);
        if (fflush(journal) || fsync(fileno(journal))) fail("journal sync");
        pthread_mutex_unlock(&log_lock);
}

static uint64_t pattern(size_t word)
{
        if (pass == 0) return UINT64_C(1) << (word & 63);
        if (pass == 1) return ~(UINT64_C(1) << (word & 63));
        uint64_t x = word + UINT64_C(0x9e3779b97f4a7c15) * (pass / 2);
        x = (x ^ (x >> 30)) * UINT64_C(0xbf58476d1ce4e5b9);
        x = (x ^ (x >> 27)) * UINT64_C(0x94d049bb133111eb);
        x ^= x >> 31;
        return pass & 1 ? ~x : x;
}

static void flush(size_t begin, size_t end)
{
        _mm_mfence();
        for (size_t i = begin; i < end; i += 64)
                _mm_clflush((const void *)((const volatile uint8_t *)memory + i));
        _mm_mfence();
}

static void *worker(void *arg)
{
        struct worker *w = arg;
        /* Journal the next 16 MiB before touching it; a fatal host fault leaves
         * the last intended range on disk rather than in a stdout buffer. */
        for (size_t begin = w->begin; begin < w->end; begin += 16 * 1024 * 1024) {
                size_t end = begin + 16 * 1024 * 1024;
                if (end > w->end) end = w->end;
                event(writing ? "INTENT_WRITE_FLUSH" : "INTENT_READ_CHECK", w->id, begin, end);
                for (size_t i = begin / 8; i < end / 8; i++) {
                        uint64_t expected = pattern(i);
                        if (writing) memory[i] = expected;
                        else {
                                uint64_t actual = memory[i];
                                if (actual != expected) {
                                        fprintf(stderr, "MISMATCH pass=%u offset=%#zx expected=%016" PRIx64 " actual=%016" PRIx64 "\n",
                                                pass, i * 8, expected, actual);
                                        w->failed = true;
                                        event("MISMATCH", w->id, i * 8, i * 8 + 8);
                                        return NULL;
                                }
                        }
                }
                if (writing) flush(begin, end);
        }
        return NULL;
}

static double now(void)
{
        struct timespec t;
        if (clock_gettime(CLOCK_MONOTONIC, &t)) fail("clock_gettime");
        return t.tv_sec + t.tv_nsec * 1e-9;
}

static void subword_test_at(size_t offset)
{
        uint8_t expected[128];
        volatile uint8_t *region = (volatile uint8_t *)memory + offset;
        for (unsigned i = 0; i < sizeof(expected); i++) expected[i] = region[i];
        for (unsigned i = 0; i < sizeof(expected); i++) {
                event("INTENT_SUBWORD", 0, offset + i, offset + i + 1);
                expected[i] ^= (uint8_t)(i * 37 + 1);
                region[i] = expected[i];
                flush(offset, offset + sizeof(expected));
                for (unsigned j = 0; j < sizeof(expected); j++)
                        if (region[j] != expected[j]) fail("subword neighbor mismatch");
        }
        event("SUBWORD_PASS", 0, offset, offset + sizeof(expected));
}

static void subword_test(void)
{
        subword_test_at(0);
        /* Exercise partial writes on both sides of each large address-bit
         * transition, including the old 4 GiB limit and the new high bits. */
        for (size_t boundary = 1UL << 20; boundary < bytes; boundary <<= 1)
                if (boundary <= bytes - 64) subword_test_at(boundary - 64);
        if (bytes > 128) subword_test_at(bytes - 128);
}

int main(int argc, char **argv)
{
        if (argc != 6) {
                fprintf(stderr, "Usage: %s /dev/daxN.M BYTES THREADS PASSES JOURNAL\n"
                                "       %s --self-test|--self-test-corrupt BYTES THREADS PASSES JOURNAL\n",
                        argv[0], argv[0]);
                return 2;
        }
        bool corrupt = !strcmp(argv[1], "--self-test-corrupt");
        bool selftest = corrupt || !strcmp(argv[1], "--self-test");
        bytes = number(argv[2]);
        uint64_t nt = number(argv[3]), np = number(argv[4]);
        if (bytes < 128 || bytes > UINT64_C(0x800000000) || bytes % 64 ||
            nt < 1 || nt > 32 || nt * 64 > bytes || np < 4 || np > 32)
                fail("invalid size/thread/pass limit (4 or more passes required)");
        unsigned threads = nt, passes = np;
        journal = fopen(argv[5], "a");
        if (!journal) fail("open journal");
        signal(SIGBUS, hardware_signal); signal(SIGSEGV, hardware_signal);
        int fd = -1;
        size_t map_bytes = (bytes + 2 * 1024 * 1024 - 1) & ~(size_t)(2 * 1024 * 1024 - 1);
        if (!selftest) {
                if (strncmp(argv[1], "/dev/dax", 8) || strchr(argv[1] + 5, '/')) fail("expected devdax device");
                fd = open(argv[1], O_RDWR | O_CLOEXEC);
                struct stat st;
                if (fd < 0 || fstat(fd, &st) || !S_ISCHR(st.st_mode)) fail("open devdax character device");
                if (flock(fd, LOCK_EX | LOCK_NB)) fail("exclusive test lock");
                char path[160], text[64];
                snprintf(path, sizeof(path), "/sys/bus/dax/devices/%s/size", argv[1] + 5);
                FILE *f = fopen(path, "r");
                if (!f || !fgets(text, sizeof(text), f)) fail("DAX capacity unavailable");
                fclose(f); text[strcspn(text, "\n")] = 0;
                if (map_bytes > number(text)) fail("test mapping exceeds DAX capacity");
        }
        event(selftest ? "SELFTEST_MAP" : "INTENT_DEVDAX_MAP", 0, 0, map_bytes);
        memory = mmap(NULL, map_bytes, PROT_READ | PROT_WRITE,
                      selftest ? MAP_PRIVATE | MAP_ANONYMOUS : MAP_SHARED, fd, 0);
        if (memory == MAP_FAILED) fail("mmap");
        struct worker workers[32];
        pthread_t tids[32];
        for (unsigned t = 0; t < threads; t++) {
                workers[t] = (struct worker){ .begin = (bytes / 64 * t / threads) * 64,
                        .end = (bytes / 64 * (t + 1) / threads) * 64, .id = t };
        }
        for (pass = 0; pass < passes; pass++) {
                double elapsed[2];
                for (unsigned phase = 0; phase < 2; phase++) {
                        writing = phase == 0;
                        double start = now();
                        for (unsigned t = 0; t < threads; t++)
                                if (pthread_create(&tids[t], NULL, worker, &workers[t])) fail("pthread_create");
                        for (unsigned t = 0; t < threads; t++) {
                                if (pthread_join(tids[t], NULL)) fail("pthread_join");
                                if (workers[t].failed) fail("memory mismatch");
                        }
                        elapsed[phase] = now() - start;
                        if (writing && corrupt) { memory[0] ^= 1; flush(0, 64); }
                }
                printf("{\"pass\":%u,\"bytes\":%zu,\"threads\":%u,\"write_flush_seconds\":%.6f,\"read_check_seconds\":%.6f}\n",
                       pass, bytes, threads, elapsed[0], elapsed[1]);
                fflush(stdout);
                event("PATTERN_PASS", 0, 0, bytes);
        }
        subword_test();
        flush(0, bytes);
        event(selftest ? "SELFTEST_PASS" : "MEMORY_TEST_PASS", 0, 0, bytes);
        printf("%s bytes=%zu threads=%u passes=%u\n", selftest ? "SELFTEST_PASS" : "MEMORY_TEST_PASS", bytes, threads, passes);
        munmap((void *)memory, map_bytes);
        if (fd >= 0) close(fd);
        fclose(journal);
        return 0;
}
