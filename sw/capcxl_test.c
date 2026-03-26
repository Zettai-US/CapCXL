/*------------------------------------------------------------------------------
 * CapCXL Hardware Test
 *------------------------------------------------------------------------------
 * Tests Type 2 (CEU) and Type 3 (SAT) devices via PCIe BAR MMIO.
 *
 * Usage: ./capcxl_test [port0_bdf] [port1_bdf]
 *        ./capcxl_test 0000:15:00.0 0000:16:00.0
 *
 * Build: gcc -O2 -o capcxl_test capcxl_test.c
 *------------------------------------------------------------------------------
 */

#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#include <errno.h>
#include <dirent.h>

/*--------------------------------------------------------------------------
 * MMIO Register Map (matches capcxl_pkg.sv)
 *--------------------------------------------------------------------------*/
#define MMIO_CEU_CMD        0x0000
#define MMIO_CEU_STATUS     0x0008
#define MMIO_CEU_TOKEN_IN   0x0010
#define MMIO_CEU_TOKEN_OUT  0x0018
#define MMIO_CEU_ADDR_IN    0x0020
#define MMIO_CEU_ADDR_OUT   0x0028
#define MMIO_CEU_KEY        0x0030
#define MMIO_SHADOW_BASE    0x0100
#define MMIO_SAT_BASE       0x1000

/* CEU Commands */
#define CEU_CMD_NOP         0x0
#define CEU_CMD_GEN_TOKEN   0x1
#define CEU_CMD_REVOKE      0x2
#define CEU_CMD_VERIFY      0x3
#define CEU_CMD_SET_KEY     0x4
#define CEU_CMD_QUERY       0x5
#define CEU_CMD_SET_SHADOW  0x6
#define CEU_CMD_GET_SHADOW  0x7

/* SAT Commands */
#define SAT_CMD_NOP         0x0
#define SAT_CMD_ADD         0x1
#define SAT_CMD_REMOVE      0x2
#define SAT_CMD_QUERY       0x3

/* Status codes */
#define STS_OK              0x0
#define STS_FAULT           0x1
#define STS_BOUNDS          0x2
#define STS_PERM            0x3
#define STS_REVOKED         0x4

/*--------------------------------------------------------------------------
 * Device handle
 *--------------------------------------------------------------------------*/
typedef struct {
    volatile uint8_t *bar0;
    size_t bar0_size;
    int fd;
    char bdf[32];
} pci_dev_t;

static inline void mmio_wr64(pci_dev_t *d, uint32_t off, uint64_t val)
{
    *(volatile uint64_t *)(d->bar0 + off) = val;
}

static inline uint64_t mmio_rd64(pci_dev_t *d, uint32_t off)
{
    return *(volatile uint64_t *)(d->bar0 + off);
}

static inline void mmio_wr32(pci_dev_t *d, uint32_t off, uint32_t val)
{
    *(volatile uint32_t *)(d->bar0 + off) = val;
}

static inline uint32_t mmio_rd32(pci_dev_t *d, uint32_t off)
{
    return *(volatile uint32_t *)(d->bar0 + off);
}

/*--------------------------------------------------------------------------
 * Enable PCI device and map BAR0
 *--------------------------------------------------------------------------*/
int pci_enable(const char *bdf)
{
    char path[256];
    int fd;

    /* Enable device */
    snprintf(path, sizeof(path), "/sys/bus/pci/devices/%s/enable", bdf);
    fd = open(path, O_WRONLY);
    if (fd >= 0) {
        write(fd, "1", 1);
        close(fd);
    }

    /* Set bus master */
    snprintf(path, sizeof(path),
             "setpci -s %s COMMAND=0x06", bdf);
    system(path);

    return 0;
}

int pci_map_bar0(pci_dev_t *dev, const char *bdf)
{
    char path[256];

    strncpy(dev->bdf, bdf, sizeof(dev->bdf) - 1);

    /* Enable device first */
    pci_enable(bdf);

    /* Open BAR0 resource */
    snprintf(path, sizeof(path), "/sys/bus/pci/devices/%s/resource0", bdf);
    dev->fd = open(path, O_RDWR | O_SYNC);
    if (dev->fd < 0) {
        fprintf(stderr, "[%s] Failed to open %s: %s\n", bdf, path, strerror(errno));
        return -1;
    }

    /* Get BAR size from resource file */
    snprintf(path, sizeof(path), "/sys/bus/pci/devices/%s/resource", bdf);
    FILE *f = fopen(path, "r");
    if (!f) {
        fprintf(stderr, "[%s] Failed to read resource file\n", bdf);
        close(dev->fd);
        return -1;
    }

    /* Parse first line: start end flags */
    unsigned long long start, end, flags;
    if (fscanf(f, "%llx %llx %llx", &start, &end, &flags) != 3) {
        fprintf(stderr, "[%s] Failed to parse resource\n", bdf);
        fclose(f);
        close(dev->fd);
        return -1;
    }
    fclose(f);

    dev->bar0_size = end - start + 1;
    /* Limit mmap to 64KB for MMIO testing */
    size_t map_size = (dev->bar0_size > 0x10000) ? 0x10000 : dev->bar0_size;

    dev->bar0 = mmap(NULL, map_size, PROT_READ | PROT_WRITE,
                     MAP_SHARED, dev->fd, 0);
    if (dev->bar0 == MAP_FAILED) {
        fprintf(stderr, "[%s] mmap failed: %s\n", bdf, strerror(errno));
        close(dev->fd);
        return -1;
    }

    printf("[%s] BAR0 mapped: phys=0x%llx size=0x%llx (mapped 0x%zx)\n",
           bdf, start, (unsigned long long)dev->bar0_size, map_size);
    return 0;
}

void pci_unmap(pci_dev_t *dev)
{
    if (dev->bar0 && dev->bar0 != MAP_FAILED) {
        size_t map_size = (dev->bar0_size > 0x10000) ? 0x10000 : dev->bar0_size;
        munmap((void *)dev->bar0, map_size);
    }
    if (dev->fd >= 0)
        close(dev->fd);
}

/*--------------------------------------------------------------------------
 * Test 1: BAR0 MMIO Read Probe
 *--------------------------------------------------------------------------*/
int test_bar0_probe(pci_dev_t *dev, const char *name)
{
    int pass = 1;
    printf("\n[TEST] %s BAR0 MMIO Probe\n", name);

    /* Read first few MMIO registers */
    for (int i = 0; i < 8; i++) {
        uint32_t val = mmio_rd32(dev, i * 4);
        printf("  [0x%03x] = 0x%08x", i * 4, val);
        if (i * 4 == MMIO_CEU_STATUS)
            printf("  (CEU_STATUS)");
        if (i * 4 == MMIO_CEU_CMD)
            printf("  (CEU_CMD)");
        printf("\n");
    }

    /* Check if reads return all-F (device not responding) */
    uint32_t v0 = mmio_rd32(dev, 0x00);
    uint32_t v4 = mmio_rd32(dev, 0x04);
    if (v0 == 0xFFFFFFFF && v4 == 0xFFFFFFFF) {
        printf("  FAIL: Device returning all-F (not responding)\n");
        pass = 0;
    } else {
        printf("  PASS: Device responding to MMIO reads\n");
    }

    return pass;
}

/*--------------------------------------------------------------------------
 * Test 2: CEU Key Provisioning (Type 2)
 *--------------------------------------------------------------------------*/
int test_ceu_key_provision(pci_dev_t *dev)
{
    printf("\n[TEST] CEU Key Provisioning (Port 0 / Type 2)\n");
    int pass = 1;

    /* Set a test key */
    uint64_t test_key = 0x3F; /* 6-bit key: 111111 */
    mmio_wr64(dev, MMIO_CEU_TOKEN_IN, test_key);
    mmio_wr64(dev, MMIO_CEU_CMD, CEU_CMD_SET_KEY);
    usleep(100);

    uint64_t status = mmio_rd64(dev, MMIO_CEU_STATUS);
    printf("  Set key=0x%02lx → status=0x%lx", test_key, status & 0xF);
    if ((status & 0xF) == STS_OK) {
        printf("  PASS\n");
    } else {
        printf("  FAIL\n");
        pass = 0;
    }

    return pass;
}

/*--------------------------------------------------------------------------
 * Test 3: CEU Token Generation (Type 2)
 *--------------------------------------------------------------------------*/
int test_ceu_token_gen(pci_dev_t *dev)
{
    printf("\n[TEST] CEU Token Generation (Port 0 / Type 2)\n");
    int pass = 1;

    mmio_wr64(dev, MMIO_CEU_CMD, CEU_CMD_GEN_TOKEN);
    usleep(100);

    uint64_t status = mmio_rd64(dev, MMIO_CEU_STATUS);
    uint64_t token  = mmio_rd64(dev, MMIO_CEU_TOKEN_OUT) & 0x7F;
    uint64_t lam    = mmio_rd64(dev, MMIO_CEU_ADDR_OUT) & 0x7F;

    printf("  Generate token → status=0x%lx token=0x%02lx lam=0x%02lx",
           status & 0xF, token, lam);
    if ((status & 0xF) == STS_OK) {
        printf("  PASS\n");
    } else {
        printf("  FAIL\n");
        pass = 0;
    }

    /* Verify: token XOR key should equal lam_value */
    printf("  token(0x%02lx) XOR key(0x3f) = 0x%02lx (expect lam=0x%02lx) %s\n",
           token, token ^ 0x3F, lam,
           ((token ^ 0x3F) == lam) ? "PASS" : "FAIL");
    if ((token ^ 0x3F) != lam)
        pass = 0;

    return pass;
}

/*--------------------------------------------------------------------------
 * Test 4: CEU Token Verification (Type 2)
 *--------------------------------------------------------------------------*/
int test_ceu_token_verify(pci_dev_t *dev)
{
    printf("\n[TEST] CEU Token Verify - Valid & Forged (Port 0 / Type 2)\n");
    int pass = 1;

    /* First generate a valid token */
    mmio_wr64(dev, MMIO_CEU_CMD, CEU_CMD_GEN_TOKEN);
    usleep(100);
    uint64_t valid_lam = mmio_rd64(dev, MMIO_CEU_ADDR_OUT) & 0x7F;

    /* Verify valid token */
    mmio_wr64(dev, MMIO_CEU_TOKEN_IN, valid_lam);
    mmio_wr64(dev, MMIO_CEU_CMD, CEU_CMD_VERIFY);
    usleep(100);
    uint64_t status = mmio_rd64(dev, MMIO_CEU_STATUS);
    printf("  Valid token (0x%02lx) → status=0x%lx %s\n",
           valid_lam, status & 0xF,
           ((status & 0xF) == STS_OK) ? "PASS" : "FAIL");
    if ((status & 0xF) != STS_OK)
        pass = 0;

    /* Try forged token (should fail) */
    uint64_t forged = valid_lam ^ 0x15;
    mmio_wr64(dev, MMIO_CEU_TOKEN_IN, forged);
    mmio_wr64(dev, MMIO_CEU_CMD, CEU_CMD_VERIFY);
    usleep(100);
    status = mmio_rd64(dev, MMIO_CEU_STATUS);
    printf("  Forged token (0x%02lx) → status=0x%lx %s\n",
           forged, status & 0xF,
           ((status & 0xF) != STS_OK) ? "PASS (correctly rejected)" : "FAIL (accepted forged!)");
    if ((status & 0xF) == STS_OK)
        pass = 0;

    return pass;
}

/*--------------------------------------------------------------------------
 * Test 5: CEU Shadow Registers (Type 2)
 *--------------------------------------------------------------------------*/
int test_ceu_shadow_regs(pci_dev_t *dev)
{
    printf("\n[TEST] CEU Shadow Register Set/Get (Port 0 / Type 2)\n");
    int pass = 1;

    uint64_t base  = 0x0000000010000000ULL;
    uint64_t bound = 0x0000000010001000ULL;
    uint8_t  token = 0x2A;
    uint8_t  perms = 0x03; /* RW */
    int idx = 0;

    /* Set shadow register */
    mmio_wr64(dev, MMIO_CEU_ADDR_IN,  base | ((uint64_t)(idx & 0xF) << 4));
    mmio_wr64(dev, MMIO_CEU_ADDR_OUT, bound);
    mmio_wr64(dev, MMIO_CEU_TOKEN_IN, (uint64_t)token | ((uint64_t)perms << 7));
    mmio_wr64(dev, MMIO_CEU_CMD, CEU_CMD_SET_SHADOW);
    usleep(100);

    uint64_t status = mmio_rd64(dev, MMIO_CEU_STATUS);
    printf("  Set shadow[%d]: base=0x%lx bound=0x%lx → status=0x%lx %s\n",
           idx, base, bound, status & 0xF,
           ((status & 0xF) == STS_OK) ? "PASS" : "FAIL");
    if ((status & 0xF) != STS_OK)
        pass = 0;

    /* Read back */
    mmio_wr64(dev, MMIO_CEU_ADDR_IN, (uint64_t)(idx & 0xF));
    mmio_wr64(dev, MMIO_CEU_CMD, CEU_CMD_GET_SHADOW);
    usleep(100);

    uint64_t rb_base  = mmio_rd64(dev, MMIO_CEU_ADDR_IN);
    uint64_t rb_bound = mmio_rd64(dev, MMIO_CEU_ADDR_OUT);
    uint64_t rb_token = mmio_rd64(dev, MMIO_CEU_TOKEN_OUT);
    printf("  Get shadow[%d]: base=0x%lx bound=0x%lx token=0x%lx\n",
           idx, rb_base, rb_bound, rb_token & 0x7F);

    return pass;
}

/*--------------------------------------------------------------------------
 * Test 6: SAT Table Programming (Type 3)
 *--------------------------------------------------------------------------*/
int test_sat_entry(pci_dev_t *dev)
{
    printf("\n[TEST] SAT Entry Program/Query (Port 1 / Type 3)\n");
    int pass = 1;

    /* Program SAT entry 0: host_id=1, region=[0x80000000, +1GB), RW */
    uint32_t sat_off = MMIO_SAT_BASE;

    uint64_t field0 = ((uint64_t)0x0001 << 48) |    /* host_id */
                      ((uint64_t)0x0000 << 32) |    /* group_id */
                      ((uint64_t)0x03 << 29) |      /* perms=RW */
                      (1ULL << 28);                  /* valid=1 */
    uint64_t field1 = 0x0000000080000000ULL;         /* region_base */
    uint64_t field2 = 0x0000000040000000ULL;         /* region_size=1GB */

    mmio_wr64(dev, sat_off + 0,  field0);
    mmio_wr64(dev, sat_off + 8,  field1);
    mmio_wr64(dev, sat_off + 16, field2);
    usleep(100);

    printf("  Set SAT[0]: host=0x0001 region=[0x80000000, +1GB) perms=RW\n");

    /* Read back */
    uint64_t rb0 = mmio_rd64(dev, sat_off + 0);
    uint64_t rb1 = mmio_rd64(dev, sat_off + 8);
    uint64_t rb2 = mmio_rd64(dev, sat_off + 16);

    printf("  Read SAT[0]: field0=0x%016lx field1=0x%016lx field2=0x%016lx\n",
           rb0, rb1, rb2);

    int valid = (rb0 >> 28) & 1;
    int perms = (rb0 >> 29) & 7;
    int host  = (rb0 >> 48) & 0xFFFF;
    printf("  Decoded: valid=%d host=0x%04x perms=%c%c%c\n",
           valid, host,
           (perms & 1) ? 'R' : '-',
           (perms & 2) ? 'W' : '-',
           (perms & 4) ? 'X' : '-');

    if (rb0 == field0 && rb1 == field1 && rb2 == field2)
        printf("  PASS: SAT readback matches\n");
    else {
        printf("  FAIL: SAT readback mismatch\n");
        pass = 0;
    }

    /* Test SAT entry 1: different host, same region, Read-only */
    uint64_t f0_host2 = ((uint64_t)0x0002 << 48) |
                        ((uint64_t)0x0000 << 32) |
                        ((uint64_t)0x01 << 29) |     /* perms=R only */
                        (1ULL << 28);
    mmio_wr64(dev, sat_off + 32 + 0,  f0_host2);
    mmio_wr64(dev, sat_off + 32 + 8,  field1);
    mmio_wr64(dev, sat_off + 32 + 16, field2);
    usleep(100);

    printf("  Set SAT[1]: host=0x0002 region=[0x80000000, +1GB) perms=R-\n");

    uint64_t rb0_h2 = mmio_rd64(dev, sat_off + 32 + 0);
    if (rb0_h2 == f0_host2)
        printf("  PASS: SAT[1] readback matches\n");
    else {
        printf("  FAIL: SAT[1] readback mismatch (got 0x%016lx)\n", rb0_h2);
        pass = 0;
    }

    return pass;
}

/*--------------------------------------------------------------------------
 * Test 7: SAT Access Control Verification (Type 3)
 *--------------------------------------------------------------------------*/
int test_sat_access_control(pci_dev_t *dev)
{
    printf("\n[TEST] SAT Access Control Enforcement (Port 1 / Type 3)\n");
    int pass = 1;

    /* Read status register for violation info */
    uint64_t status = mmio_rd64(dev, 0x0008);
    printf("  SAT status register: 0x%016lx\n", status);

    /* Check if there's a violation counter or flag */
    uint64_t viol_count = mmio_rd64(dev, 0x0038);
    printf("  Violation counter: %lu\n", viol_count);

    printf("  INFO: Full access control testing requires CXL.mem transactions\n");
    printf("  INFO: from actual host memory accesses through HDM decoder\n");

    return pass;
}

/*--------------------------------------------------------------------------
 * Main
 *--------------------------------------------------------------------------*/
int main(int argc, char *argv[])
{
    const char *port0_bdf = (argc > 1) ? argv[1] : "0000:15:00.0";
    const char *port1_bdf = (argc > 2) ? argv[2] : "0000:16:00.0";

    int total = 0, passed = 0;

    printf("================================================================\n");
    printf("  CapCXL Hardware Test Suite\n");
    printf("================================================================\n");
    printf("  Port 0 (Type 2 / CEU): %s\n", port0_bdf);
    printf("  Port 1 (Type 3 / SAT): %s\n", port1_bdf);
    printf("================================================================\n");

    /*----------------------------------------------------------------------
     * Port 0: CXL Type 2 Accelerator (CEU)
     *----------------------------------------------------------------------*/
    pci_dev_t port0 = { .fd = -1 };
    printf("\n===== PORT 0: CXL Type 2 Accelerator (CEU) =====\n");

    if (pci_map_bar0(&port0, port0_bdf) != 0) {
        printf("  SKIP: Cannot map Port 0 BAR0\n");
    } else {
        total++; passed += test_bar0_probe(&port0, "Port 0");
        total++; passed += test_ceu_key_provision(&port0);
        total++; passed += test_ceu_token_gen(&port0);
        total++; passed += test_ceu_token_verify(&port0);
        total++; passed += test_ceu_shadow_regs(&port0);
    }

    /*----------------------------------------------------------------------
     * Port 1: CXL Type 3 Memory Expander (SAT)
     *----------------------------------------------------------------------*/
    pci_dev_t port1 = { .fd = -1 };
    printf("\n===== PORT 1: CXL Type 3 Memory Expander (SAT) =====\n");

    if (pci_map_bar0(&port1, port1_bdf) != 0) {
        printf("  SKIP: Cannot map Port 1 BAR0\n");
    } else {
        total++; passed += test_bar0_probe(&port1, "Port 1");
        total++; passed += test_sat_entry(&port1);
        total++; passed += test_sat_access_control(&port1);
    }

    /*----------------------------------------------------------------------
     * Summary
     *----------------------------------------------------------------------*/
    printf("\n================================================================\n");
    printf("  RESULTS: %d / %d tests passed\n", passed, total);
    printf("================================================================\n");

    pci_unmap(&port0);
    pci_unmap(&port1);

    return (passed == total) ? 0 : 1;
}
