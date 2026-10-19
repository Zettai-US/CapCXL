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
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define CSR_BASE 0x1c0000
#define CSR_LENGTH 0x4000
#define ID 0x0ff0
#define POLICY 0x3000
#define SAT 0x1000
#define SAT_COUNT 256
#define MAGIC UINT64_C(0x43415043584c0002)
#define MAGIC_V3 UINT64_C(0x43415043584c0003)
#define MAGIC_V4 UINT64_C(0x43415043584c0004)
#define OBJECT 0x800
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

static void object_command(unsigned command, uint64_t object, uint64_t low, uint64_t high)
{
        exact(OBJECT, UINT64_C(0x434f424a00000001));
        exact(OBJECT + 0x10, UINT64_C(34359738368));
        exact(OBJECT + 0x18, UINT64_C(33317453824));
        require(object < UINT64_C(32536576), "object index out of range");
        uint64_t seq = rd(OBJECT + 0x50);
        require(!(rd(OBJECT + 8) & 0x59), "object engine busy or faulted");
        wr(OBJECT + 0x30, object); exact(OBJECT + 0x30, object);
        wr(OBJECT + 0x38, low); exact(OBJECT + 0x38, low);
        wr(OBJECT + 0x40, high); exact(OBJECT + 0x40, high);
        wr(OBJECT + 0x48, command);
        for (unsigned i = 0; i < 30000; i++) {
                uint64_t status = rd(OBJECT + 8);
                require(!(status & 0x78), "object metadata operation failed");
                if (rd(OBJECT + 0x50) == seq + 1) {
                        /* Completion may arrive between the status and
                         * sequence reads. Re-read status after observing it. */
                        exact(OBJECT + 8, 6);
                        require(rd(OBJECT + 0x60) == rd(OBJECT + 0x70) &&
                                rd(OBJECT + 0x68) == rd(OBJECT + 0x78), "metadata replicas differ");
                        return;
                }
                struct timespec delay = { .tv_nsec = 10000000 };
                nanosleep(&delay, NULL);
        }
        require(false, "object metadata command timed out");
}

int main(int argc, char **argv)
{
        bool grant = argc > 2 && !strcmp(argv[2], "grant");
        bool pause = argc > 2 && !strcmp(argv[2], "pause");
        bool revoke = argc > 2 && !strcmp(argv[2], "revoke");
        bool status = argc > 2 && !strcmp(argv[2], "status");
        bool object_init = argc > 2 && !strcmp(argv[2], "object-init");
        bool object_set = argc > 2 && !strcmp(argv[2], "object-set");
        bool object_read = argc > 2 && !strcmp(argv[2], "object-read");
        bool object_check = argc > 2 && !strcmp(argv[2], "object-check");
        bool object_invalidate = argc > 2 && !strcmp(argv[2], "object-invalidate");
        bool resume = argc > 2 && !strcmp(argv[2], "resume");
        unsigned expected_argc = grant ? 6 : object_set ? 10 : object_check ? 8 : object_read ? 5 : 4;
        if ((unsigned)argc != expected_argc ||
            !(grant || pause || revoke || status || object_init || object_set || object_read || object_check || object_invalidate || resume)) {
                fprintf(stderr, "Usage: %s BDF status|pause|revoke JOURNAL\n"
                                "       %s BDF grant HPA SIZE JOURNAL\n"
                                "       %s BDF object-init|object-invalidate|resume JOURNAL\n"
                                "       %s BDF object-set OBJECT HOST RIGHTS LOWER UPPER GENERATION JOURNAL\n"
                                "       %s BDF object-read OBJECT JOURNAL\n"
                                "       %s BDF object-check OBJECT HOST WRITE OFFSET JOURNAL\n",
                                argv[0], argv[0], argv[0], argv[0], argv[0], argv[0]);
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
        const char *inherited_lock = getenv("CAPCXL_POLICY_LOCK_FD");
        int lockfd;
        if (inherited_lock) {
                struct stat expected_lock, actual_lock;
                uint64_t value = number(inherited_lock);
                require(value <= INT32_MAX, "invalid inherited policy lock fd");
                lockfd = (int)value;
                require(!stat(path, &expected_lock) && !fstat(lockfd, &actual_lock) &&
                        expected_lock.st_dev == actual_lock.st_dev && expected_lock.st_ino == actual_lock.st_ino,
                        "inherited policy lock belongs to another file");
        } else lockfd = open(path, O_CREAT | O_RDWR, 0600);
        if (lockfd < 0 || flock(lockfd, LOCK_EX | LOCK_NB)) die("policy lock");
        snprintf(path, sizeof(path), "/sys/bus/pci/devices/%s/resource0", bdf);
        int fd = open(path, status ? O_RDONLY | O_SYNC : O_RDWR | O_SYNC);
        if (fd < 0) die("open BAR0");
        bar = mmap(NULL, CSR_LENGTH, status ? PROT_READ : PROT_READ | PROT_WRITE,
                   MAP_SHARED, fd, CSR_BASE);
        if (bar == MAP_FAILED) die("map BAR0");
        uint64_t magic = rd(ID);
        bool window_abi = magic == MAGIC_V4;
        bool object_abi = magic == MAGIC_V3 || window_abi;
        require((magic == MAGIC || object_abi) && (rd(ID + 8) & 0x1f) == 0x1f,
                "ABI identity/capabilities mismatch");
        if (object_abi) require(rd(ID + 8) & 0x40, "missing object directory capability");
        if (window_abi) {
                require(rd(ID + 8) & 0x80, "missing native mapping-window capability");
                if (!status) {
                        const char *setup = getenv("CAPCXL_WINDOW_SETUP");
                        require(setup && !strcmp(setup, "1"),
                                "ABI 4 setup requires CAPCXL_WINDOW_SETUP=1; normal mutations belong to the window driver");
                        require(access("/sys/module/capcxl_windows", F_OK) != 0,
                                "unload the window driver after revoking all grants before changing base policy");
                        require(!resume, "ABI 4 admission is resumed by the window driver after minting a grant");
                }
        }
        if (object_init || object_set || object_read || object_check || object_invalidate)
                require(object_abi, "object commands require ABI 3");
        if (!status) pause_and_drain();
        if (object_init || object_set || object_read || object_check || object_invalidate) {
                uint64_t object = object_set || object_read || object_check ? number(argv[3]) : 0;
                uint64_t host = object_set || object_check ? number(argv[4]) : 1;
                uint64_t rights = object_set ? number(argv[5]) : 3;
                uint64_t lower = object_set ? number(argv[6]) : object_check ? number(argv[6]) : 0;
                uint64_t upper = object_set ? number(argv[7]) : 1024;
                uint64_t generation = object_set ? number(argv[8]) : 1;
                require(host <= 65535 && rights <= 3 && lower < 1024 && upper <= 1024 &&
                        lower < upper && !(lower & 63) && !(upper & 63) && generation <= UINT32_MAX,
                        "invalid object descriptor");
                uint64_t low = (rights ? UINT64_C(1)<<25 : 0) | rights<<26 | host<<28 | lower<<44 | upper<<54;
                uint64_t high = upper>>10 | generation<<1;
                if (object_check) {
                        require(number(argv[5]) <= 1, "WRITE must be 0 or 1");
                        low = number(argv[5])<<27 | host<<28 | lower<<44;
                        high = 0;
                }
                object_command(object_init ? 1 : object_set ? 2 : object_invalidate ? 3 : object_check ? 5 : 4,
                               object, low, high);
                /* Deliberately remain paused. Caller reviews readback/probes
                 * and explicitly resumes after both replicas are verified. */
        }
        if (grant || revoke) {
                /* Remove previous SAT grants first, while admission is paused. */
                for (unsigned i = 0; i < SAT_COUNT; i++) wr(SAT + 32 * i, 0);
                for (unsigned i = 0; i < SAT_COUNT; i++) exact(SAT + 32 * i, 0);
                if (revoke) {
                        for (unsigned i = 0; i < 4; i++) wr(POLICY + 32 + 8 * i, 0);
                        for (unsigned i = 0; i < 4; i++) exact(POLICY + 32 + 8 * i, 0);
                } else {
                        if (object_abi) exact(OBJECT + 8, 6);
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
                        if (!window_abi) {
                                wr(POLICY, 0);
                                require((rd(POLICY) & 0x1d) == 0x18, "resume failed");
                        }
                }
        }
        if (resume) {
                if (object_abi) exact(OBJECT + 8, 6);
                require((rd(POLICY) & 0x1f) == 0x1b, "policy not paused, drained and ready");
                uint64_t resume_hpa=rd(POLICY+16), resume_size=rd(POLICY+24);
                exact(POLICY+32,resume_hpa); exact(POLICY+40,resume_hpa+resume_size);
                exact(POLICY+48,UINT64_C(0x200000002)); exact(POLICY+56,0x16);
                for(unsigned i=0;i<SAT_COUNT-1;i++) exact(SAT+32*i,0);
                exact(SAT+32*(SAT_COUNT-1),(UINT64_C(1)<<48)|(UINT64_C(3)<<29)|(UINT64_C(1)<<28));
                exact(SAT+32*(SAT_COUNT-1)+8,resume_hpa); exact(SAT+32*(SAT_COUNT-1)+16,resume_size);
                wr(POLICY, 0);
        }
        uint64_t state = rd(POLICY), capacity = rd(POLICY + 8);
        uint64_t base = rd(POLICY + 16), size = rd(POLICY + 24);
        uint64_t diagnostic = rd(POLICY + 64);
        printf("{\"status\":%" PRIu64 ",\"capacity\":%" PRIu64 ",\"hpa\":%" PRIu64 ",\"size\":%" PRIu64,
               state, capacity, base, size);
        if (object_abi) {
                printf(",\"abi\":%u,\"payload_bytes\":%" PRIu64 ",\"object_status\":%" PRIu64
                       ",\"object_readback\":[%" PRIu64 ",%" PRIu64 ",%" PRIu64 ",%" PRIu64 "]",
                       window_abi ? 4U : 3U, rd(OBJECT+0x18), rd(OBJECT+8), rd(OBJECT+0x60), rd(OBJECT+0x68),
                       rd(OBJECT+0x70), rd(OBJECT+0x78));
                printf(",\"retired_dpa_page\":%" PRIu64 ",\"spare_dpa_page\":%" PRIu64,
                       rd(OBJECT+0xe0), rd(OBJECT+0xe8));
                printf(",\"object_counters\":[");
                for(unsigned c=0;c<2;c++) {
                        unsigned o=OBJECT+0x80+c*0x30;
                        printf("%s{\"lookups\":%" PRIu64 ",\"hits\":%" PRIu64 ",\"misses\":%" PRIu64
                               ",\"fills\":%" PRIu64 ",\"denied\":%" PRIu64 ",\"invalidations\":%" PRIu64 "}",
                               c ? "," : "",rd(o),rd(o+8),rd(o+16),rd(o+24),rd(o+32),rd(o+40));
                }
                printf("]");
        }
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
