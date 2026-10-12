/* SPDX-License-Identifier: GPL-2.0-only */
/* Privileged ABI-2 policy setup. Quiesce users and flush their dirty cache
 * lines before pause/revoke; device drain cannot drain CPU caches.
 * Build: cc -O2 -Wall -Wextra -Werror -o capcxl-memory-ctl capcxl_memory_ctl.c
 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

#define CSR_BASE 0x1c0000
#define CSR_LENGTH 0x4000
#define ID 0x0ff0
#define POLICY 0x3000
#define SAT 0x1000
#define SAT_COUNT 256
#define MAGIC UINT64_C(0x43415043584c0002)
static volatile uint8_t *bar;
static FILE *journal;

static void die(const char *s)
{
        fprintf(stderr, "%s: %s\n", s, strerror(errno));
        exit(1);
}

static void require(bool ok, const char *s)
{
        if (!ok) {
                fprintf(stderr, "FAIL: %s; memory admission must remain paused\n", s);
                exit(1);
        }
}

static uint64_t number(const char *s)
{
        char *end;
        errno = 0;
        uint64_t value = strtoull(s, &end, 0);
        require(!errno && s[0] && s[0] != '-' && !*end, "invalid number");
        return value;
}

static void intent(const char *op, unsigned offset, uint64_t value)
{
        fprintf(journal, "{\"event\":\"INTENT\",\"op\":\"%s\",\"offset\":%u,\"value\":\"0x%016" PRIx64 "\"}\n",
                op, CSR_BASE + offset, value);
        if (fflush(journal) || fsync(fileno(journal))) die("journal sync");
}

static uint64_t rd(unsigned offset)
{
        intent("read64", offset, 0);
        uint64_t v = *(volatile uint64_t *)(bar + offset);
        fprintf(journal, "{\"event\":\"READ\",\"offset\":%u,\"value\":\"0x%016" PRIx64 "\"}\n", CSR_BASE + offset, v);
        return v;
}

static void wr(unsigned offset, uint64_t value)
{
        intent("write64", offset, value);
        *(volatile uint64_t *)(bar + offset) = value;
        __sync_synchronize();
}

static void exact(unsigned offset, uint64_t value)
{
        require(rd(offset) == value, "register readback mismatch");
}

static uint64_t pci_attr(const char *bdf, const char *attr)
{
        char path[160], text[64];
        snprintf(path, sizeof(path), "/sys/bus/pci/devices/%s/%s", bdf, attr);
        FILE *f = fopen(path, "r");
        if (!f) die(path);
        require(fgets(text, sizeof(text), f) != NULL, "PCI identity unavailable");
        fclose(f);
        text[strcspn(text, "\n")] = 0;
        return number(text);
}

static void pause_and_drain(void)
{
        wr(POLICY, 5); /* pause, clear the sticky rejected-update bit */
        for (int i = 0; i < 1000; i++) {
                uint64_t state = rd(POLICY);
                require(state != UINT64_MAX && (state & 1), "pause did not latch");
                if (state & 2) return;
                struct timespec delay = { .tv_nsec = 1000000 };
                nanosleep(&delay, NULL);
        }
        require(false, "request drain timed out");
}

int main(int argc, char **argv)
{
        bool grant = argc > 2 && !strcmp(argv[2], "grant");
        bool pause = argc > 2 && !strcmp(argv[2], "pause");
        bool revoke = argc > 2 && !strcmp(argv[2], "revoke");
        bool status = argc > 2 && !strcmp(argv[2], "status");
        if ((!grant && argc != 4) || (grant && argc != 6) ||
            !(grant || pause || revoke || status)) {
                fprintf(stderr, "Usage: %s BDF status|pause|revoke JOURNAL\n"
                                "       %s BDF grant HPA SIZE JOURNAL\n", argv[0], argv[0]);
                return 2;
        }
        const char *bdf = argv[1];
        require(strlen(bdf) == 12 && strspn(bdf, "0123456789abcdefABCDEF:.") == 12 && bdf[11] == '0',
                "only the PF0 PCI function is supported");
        require(pci_attr(bdf, "vendor") == 0x8086 && pci_attr(bdf, "device") == 0x0ddb &&
                pci_attr(bdf, "class") == 0x050210 && pci_attr(bdf, "revision") == 3,
                "PCI identity is not native CapCXL ABI 2");
        journal = fopen(argv[argc - 1], "a");
        if (!journal) die("open journal");
        char path[160];
        snprintf(path, sizeof(path), "/run/lock/capcxl-%s.lock", bdf);
        int lockfd = open(path, O_CREAT | O_RDWR, 0600);
        if (lockfd < 0 || flock(lockfd, LOCK_EX | LOCK_NB)) die("policy lock");
        snprintf(path, sizeof(path), "/sys/bus/pci/devices/%s/resource0", bdf);
        int fd = open(path, status ? O_RDONLY | O_SYNC : O_RDWR | O_SYNC);
        if (fd < 0) die("open BAR0");
        bar = mmap(NULL, CSR_LENGTH, status ? PROT_READ : PROT_READ | PROT_WRITE,
                   MAP_SHARED, fd, CSR_BASE);
        if (bar == MAP_FAILED) die("map BAR0");
        require(rd(ID) == MAGIC && (rd(ID + 8) & 0x1f) == 0x1f, "ABI identity/capabilities mismatch");
        if (!status) pause_and_drain();
        if (grant || revoke) {
                /* Remove previous SAT grants first, while admission is paused. */
                for (unsigned i = 0; i < SAT_COUNT; i++) wr(SAT + 32 * i, 0);
                for (unsigned i = 0; i < SAT_COUNT; i++) exact(SAT + 32 * i, 0);
                if (revoke) {
                        for (unsigned i = 0; i < 4; i++) wr(POLICY + 32 + 8 * i, 0);
                        for (unsigned i = 0; i < 4; i++) exact(POLICY + 32 + 8 * i, 0);
                } else {
                        uint64_t base = number(argv[3]), size = number(argv[4]);
                        require(size && size <= rd(POLICY + 8) && base < (UINT64_C(1) << 52) &&
                                size <= (UINT64_C(1) << 52) - base && !(base & 63) && !(size & 63),
                                "invalid grant bounds");
                        require((rd(POLICY) & 0x1f) == 0x1b, "HDM or DDR not ready, or update error");
                        exact(POLICY + 16, base);
                        exact(POLICY + 24, size);
                        /* One root-owned context, R/W, matching epoch 1.
                         * This valid bit describes trusted CSR metadata; it is
                         * not a CHERI tag recovered from an x86 pointer.
                         */
                        uint64_t cap[4] = { base, base + size, UINT64_C(0x200000002), 0x16 };
                        for (unsigned i = 0; i < 4; i++) wr(POLICY + 32 + 8 * i, cap[i]);
                        for (unsigned i = 0; i < 4; i++) exact(POLICY + 32 + 8 * i, cap[i]);
                        unsigned entry = SAT + 32 * (SAT_COUNT - 1);
                        wr(entry + 8, base); exact(entry + 8, base);
                        wr(entry + 16, size); exact(entry + 16, size);
                        uint64_t meta = (UINT64_C(1) << 48) | (UINT64_C(3) << 29) | (UINT64_C(1) << 28);
                        wr(entry, meta); exact(entry, meta);
                        require((rd(POLICY) & 0x1f) == 0x1b, "grant configuration did not remain drained");
                        wr(POLICY, 0);
                        require((rd(POLICY) & 0x1d) == 0x18, "resume failed");
                }
        }
        uint64_t state = rd(POLICY), capacity = rd(POLICY + 8);
        uint64_t base = rd(POLICY + 16), size = rd(POLICY + 24);
        uint64_t diagnostic = rd(POLICY + 64);
        printf("{\"status\":%" PRIu64 ",\"capacity\":%" PRIu64 ",\"hpa\":%" PRIu64 ",\"size\":%" PRIu64,
               state, capacity, base, size);
        if ((diagnostic >> 32) == UINT64_C(0x20261011) &&
            ((diagnostic >> 16) & 0xffff) == 1) {
                printf(",\"ddr_diagnostics_version\":1,\"ddr\":[");
                for (unsigned c = 0; c < 2; c++) {
                        unsigned bits = (diagnostic >> (5 * c)) & 31;
                        printf("%s{\"channel\":%u,\"raw\":%u,\"cal_failed\":%s,"
                               "\"cal_success\":%s,\"reset_done\":%s,\"pll_locked\":%s,\"init_done\":%s}",
                               c ? "," : "", c, bits, bits & 1 ? "true" : "false",
                               bits & 2 ? "true" : "false", bits & 4 ? "true" : "false",
                               bits & 8 ? "true" : "false", bits & 16 ? "true" : "false");
                }
                uint64_t trace = rd(POLICY + 72);
                printf("],\"cafu_transactions\":%" PRIu64 ",\"cafu_last_address\":%" PRIu64
                       ",\"cafu_last_read\":%s,\"cafu_last_write\":%s",
                       trace >> 32, trace & UINT64_C(0x3fffff),
                       trace & (UINT64_C(1) << 22) ? "true" : "false",
                       trace & (UINT64_C(1) << 23) ? "true" : "false");
        }
        printf("}\n");
        require(!(state & 4), "a policy update was rejected");
        if (fflush(journal) || fsync(fileno(journal))) die("journal sync");
        munmap((void *)bar, CSR_LENGTH);
        close(fd); close(lockfd); fclose(journal);
        return 0;
}
