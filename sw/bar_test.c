/* Quick BAR MMIO test for CapCXL PF0 (CEU) and PF1 (SAT) */
#define _DEFAULT_SOURCE

#include <stdio.h>
#include <stdint.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#include <string.h>
#include <stdlib.h>
#include <errno.h>

#define BAR_SIZE  (64*1024)  /* Map 64KB of BAR0 */
#define DEFAULT_PF0_BDF "0000:15:00.0"
#define DEFAULT_PF1_BDF "0000:15:00.1"

/* CEU MMIO offsets */
#define CEU_CMD       0x0000
#define CEU_STATUS    0x0008
#define CEU_TOKEN_IN  0x0010
#define CEU_TOKEN_OUT 0x0018
#define CEU_ADDR_IN   0x0020
#define CEU_ADDR_OUT  0x0028
#define CEU_KEY       0x0030
#define CAP_TOKEN_MASK 0x3FULL

/* SAT MMIO offsets */
#define SAT_BASE      0x1000

static volatile uint64_t *map_bar(const char *sysfs_resource, size_t sz)
{
    int fd = open(sysfs_resource, O_RDWR | O_SYNC);
    if (fd < 0) { perror(sysfs_resource); return NULL; }
    void *p = mmap(NULL, sz, PROT_READ|PROT_WRITE, MAP_SHARED, fd, 0);
    close(fd);
    return (p == MAP_FAILED) ? NULL : (volatile uint64_t *)p;
}

static int safe_bdf(const char *bdf)
{
    if (!bdf || !*bdf)
        return 0;

    for (const char *p = bdf; *p; ++p) {
        if ((*p >= '0' && *p <= '9') ||
            (*p >= 'a' && *p <= 'f') ||
            (*p >= 'A' && *p <= 'F') ||
            *p == ':' || *p == '.')
            continue;
        return 0;
    }
    return 1;
}

static void derive_pf1_bdf(const char *pf0, char *out, size_t out_sz)
{
    snprintf(out, out_sz, "%s", DEFAULT_PF1_BDF);
    if (!safe_bdf(pf0))
        return;

    snprintf(out, out_sz, "%s", pf0);
    char *dot = strrchr(out, '.');
    if (dot && dot[1] && !dot[2])
        dot[1] = '1';
}

static void make_resource_path(char *out, size_t out_sz, const char *bdf,
                               unsigned resource)
{
    snprintf(out, out_sz, "/sys/bus/pci/devices/%s/resource%u", bdf, resource);
}

static void enable_device(const char *bdf)
{
    char path[256];
    snprintf(path, sizeof(path), "/sys/bus/pci/devices/%s/enable", bdf);

    int fd = open(path, O_WRONLY);
    if (fd >= 0) {
        ssize_t wrote = write(fd, "1\n", 2);
        (void)wrote;
        close(fd);
    }

    if (safe_bdf(bdf)) {
        char cmd[128];
        snprintf(cmd, sizeof(cmd), "setpci -s %s COMMAND=0x06 2>/dev/null", bdf);
        int rc = system(cmd);
        (void)rc;
    }
}

static inline uint64_t rd64(volatile uint64_t *bar, uint32_t off)
{
    return *(volatile uint64_t *)((uint8_t *)bar + off);
}

static inline void wr64(volatile uint64_t *bar, uint32_t off, uint64_t val)
{
    *(volatile uint64_t *)((uint8_t *)bar + off) = val;
}

int main(void)
{
    const char *pf0_bdf = getenv("CAPCXL_PF0_BDF");
    const char *pf1_bdf = getenv("CAPCXL_PF1_BDF");
    unsigned pf0_resource = 0;
    unsigned pf1_resource = 0;
    char derived_pf1[32];
    char pf0_path[256];
    char pf1_path[256];

    if (!pf0_bdf || !*pf0_bdf)
        pf0_bdf = DEFAULT_PF0_BDF;
    if (!pf1_bdf || !*pf1_bdf) {
        derive_pf1_bdf(pf0_bdf, derived_pf1, sizeof(derived_pf1));
        pf1_bdf = derived_pf1;
    }

    const char *pf0_res_env = getenv("CAPCXL_PF0_RESOURCE");
    const char *pf1_res_env = getenv("CAPCXL_PF1_RESOURCE");
    if (pf0_res_env && *pf0_res_env)
        pf0_resource = (unsigned)strtoul(pf0_res_env, NULL, 0);
    if (pf1_res_env && *pf1_res_env)
        pf1_resource = (unsigned)strtoul(pf1_res_env, NULL, 0);

    make_resource_path(pf0_path, sizeof(pf0_path), pf0_bdf, pf0_resource);
    make_resource_path(pf1_path, sizeof(pf1_path), pf1_bdf, pf1_resource);

    printf("=== CapCXL BAR MMIO Test ===\n\n");
    printf("PF0 CEU/SRAM: %s resource%u\n", pf0_bdf, pf0_resource);
    printf("PF1 SAT/mem:  %s resource%u\n\n", pf1_bdf, pf1_resource);

    /* Enable devices */
    enable_device(pf0_bdf);
    enable_device(pf1_bdf);

    /* Map PF0 BAR0 (Type 2 / CEU) */
    volatile uint64_t *pf0 = map_bar(pf0_path, BAR_SIZE);
    if (!pf0) { printf("Failed to map PF0 BAR0\n"); return 1; }
    printf("[PF0] BAR0 mapped OK\n");

    /* Map PF1 BAR0 (Type 3 / SAT) */
    volatile uint64_t *pf1 = map_bar(pf1_path, BAR_SIZE);
    if (!pf1) {
        printf("Failed to map PF1 BAR0\n");
        munmap((void *)pf0, BAR_SIZE);
        return 1;
    }
    printf("[PF1] BAR0 mapped OK\n\n");

    /* --- Test PF0: CEU Registers --- */
    printf("--- PF0: CEU Register Dump ---\n");
    printf("  CEU_CMD       [0x%04x] = 0x%016lx\n", CEU_CMD,       rd64(pf0, CEU_CMD));
    printf("  CEU_STATUS    [0x%04x] = 0x%016lx\n", CEU_STATUS,    rd64(pf0, CEU_STATUS));
    printf("  CEU_TOKEN_IN  [0x%04x] = 0x%016lx\n", CEU_TOKEN_IN,  rd64(pf0, CEU_TOKEN_IN));
    printf("  CEU_TOKEN_OUT [0x%04x] = 0x%016lx\n", CEU_TOKEN_OUT, rd64(pf0, CEU_TOKEN_OUT));
    printf("  CEU_ADDR_IN   [0x%04x] = 0x%016lx\n", CEU_ADDR_IN,   rd64(pf0, CEU_ADDR_IN));
    printf("  CEU_ADDR_OUT  [0x%04x] = 0x%016lx\n", CEU_ADDR_OUT,  rd64(pf0, CEU_ADDR_OUT));
    printf("  CEU_KEY       [0x%04x] = 0x%016lx\n", CEU_KEY,       rd64(pf0, CEU_KEY));

    /* Test: Set CEU key and verify */
    printf("\n--- PF0: CEU Key Provisioning ---\n");
    uint64_t test_key = 0x3F;
    wr64(pf0, CEU_TOKEN_IN, test_key);
    wr64(pf0, CEU_CMD, 0x4);  /* CEU_CMD_SET_KEY */
    usleep(100);
    uint64_t sts = rd64(pf0, CEU_STATUS);
    printf("  Set key=0x%02lx -> status=0x%lx %s\n",
           test_key, sts & 0xF, (sts & 0xF) == 0 ? "(OK)" : "(FAIL)");

    /* Test: Generate token */
    printf("\n--- PF0: CEU Token Generation ---\n");
    wr64(pf0, CEU_CMD, 0x1);  /* CEU_CMD_GEN_TOKEN */
    usleep(100);
    sts = rd64(pf0, CEU_STATUS);
    uint64_t tok = rd64(pf0, CEU_TOKEN_OUT) & CAP_TOKEN_MASK;
    uint64_t lam = rd64(pf0, CEU_ADDR_OUT) & CAP_TOKEN_MASK;
    printf("  Gen token -> status=0x%lx token=0x%02lx lam=0x%02lx\n",
           sts & 0xF, tok, lam);

    /* Test: Verify valid token */
    printf("\n--- PF0: CEU Token Verify ---\n");
    wr64(pf0, CEU_TOKEN_IN, lam);
    wr64(pf0, CEU_CMD, 0x3);  /* CEU_CMD_VERIFY */
    usleep(100);
    sts = rd64(pf0, CEU_STATUS);
    printf("  Valid token (0x%02lx):  status=0x%lx %s\n",
           lam, sts & 0xF, (sts & 0xF) == 0 ? "PASS" : "FAIL");

    /* Verify null-token rejection. Inline requests enforce shadow matching. */
    uint64_t null_lam = (tok ^ lam) & CAP_TOKEN_MASK;
    wr64(pf0, CEU_TOKEN_IN, null_lam);
    wr64(pf0, CEU_CMD, 0x3);
    usleep(100);
    sts = rd64(pf0, CEU_STATUS);
    printf("  Null token (0x%02lx): status=0x%lx %s\n",
           null_lam, sts & 0xF, (sts & 0xF) != 0 ? "BLOCKED (correct)" : "PASSED (bug!)");

    /* --- Test PF1: SAT Registers --- */
    printf("\n--- PF1: SAT Register Dump ---\n");
    for (int i = 0; i < 4; i++) {
        uint32_t off = SAT_BASE + i * 32;
        printf("  SAT[%d] field0 [0x%04x] = 0x%016lx\n", i, off,      rd64(pf1, off));
        printf("  SAT[%d] field1 [0x%04x] = 0x%016lx\n", i, off + 8,  rd64(pf1, off + 8));
        printf("  SAT[%d] field2 [0x%04x] = 0x%016lx\n", i, off + 16, rd64(pf1, off + 16));
    }

    /* Test: Program SAT entry */
    printf("\n--- PF1: SAT Entry Programming ---\n");
    uint64_t sat_entry0 = (0x0001ULL << 48) |   /* host_id=1 */
                          (0x0000ULL << 32) |   /* group_id=0 */
                          (0x3ULL << 29)    |   /* perms=RW */
                          (1ULL << 28);         /* valid=1 */
    wr64(pf1, SAT_BASE + 0,  sat_entry0);
    wr64(pf1, SAT_BASE + 8,  0x0000000080000000ULL);  /* region base */
    wr64(pf1, SAT_BASE + 16, 0x0000000040000000ULL);  /* region size = 1GB */
    usleep(100);

    /* Read back */
    uint64_t rb0 = rd64(pf1, SAT_BASE + 0);
    uint64_t rb1 = rd64(pf1, SAT_BASE + 8);
    uint64_t rb2 = rd64(pf1, SAT_BASE + 16);
    printf("  Wrote SAT[0]: host=0x0001, region=[0x80000000, +1GB), perms=RW\n");
    printf("  Readback: 0x%016lx 0x%016lx 0x%016lx\n", rb0, rb1, rb2);
    printf("  Match: %s\n",
           (rb0 == sat_entry0 && rb1 == 0x80000000ULL && rb2 == 0x40000000ULL) ?
           "YES" : "NO (expected with HDM response placeholder)");

    /* Cleanup */
    munmap((void *)pf0, BAR_SIZE);
    munmap((void *)pf1, BAR_SIZE);

    printf("\n=== CapCXL Test Complete ===\n");
    return 0;
}
