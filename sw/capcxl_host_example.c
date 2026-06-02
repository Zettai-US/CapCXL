/*------------------------------------------------------------------------------
 * CapCXL Host-Side Example Code
 *------------------------------------------------------------------------------
 * Demonstrates how a host-side application interacts with the CapCXL FPGA:
 *
 *   1. SPDM key exchange (establishes shared secret with CEU)
 *   2. Token generation via MMIO doorbell
 *   3. LAM bit padding into virtual addresses
 *   4. Shadow register setup for base+bounds enforcement
 *   5. SAT table programming for multi-host access control
 *   6. Accessing CXL memory through the capability security layer
 *
 * This code runs on the host CPU with the CapCXL FPGA connected via CXL.
 * It requires:
 *   - Linux CXL driver (cxl_mem, cxl_accel)
 *   - MMIO BAR mapped to user space (via /dev/cxl/memN or mmap)
 *   - Intel LAM (Linear Address Masking) enabled in the CPU
 *
 * Build: gcc -O2 -o capcxl_host capcxl_host_example.c -lspdm
 *------------------------------------------------------------------------------
 */

#define _DEFAULT_SOURCE

#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>

/*--------------------------------------------------------------------------
 * CapCXL MMIO Register Map (matches capcxl_pkg.sv)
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

/* CEU Status */
#define CEU_STS_OK          0x0
#define CEU_STS_FAULT       0x1
#define CEU_STS_BOUNDS      0x2
#define CEU_STS_PERM        0x3
#define CEU_STS_REVOKED     0x4

/* LAM bit positions (must match hardware) */
#define LAM_BIT_HI          62
#define LAM_BIT_LO          57
#define LAM_TOKEN_WIDTH     (LAM_BIT_HI - LAM_BIT_LO + 1)  /* 6 bits */
#define CBIT_POS            57
#define CAP_TOKEN_WIDTH     LAM_TOKEN_WIDTH
#define XOR_KEY_WIDTH       LAM_TOKEN_WIDTH
#define CAP_TOKEN_MASK      ((1ULL << CAP_TOKEN_WIDTH) - 1)

/*--------------------------------------------------------------------------
 * MMIO access helpers
 *--------------------------------------------------------------------------*/
typedef struct {
    volatile uint64_t *base;   /* MMIO BAR base (mmap'd) */
    size_t             size;
    int                fd;
} capcxl_dev_t;

static inline void mmio_write64(capcxl_dev_t *dev, uint32_t offset, uint64_t val)
{
    *(volatile uint64_t *)((uint8_t *)dev->base + offset) = val;
}

static inline uint64_t mmio_read64(capcxl_dev_t *dev, uint32_t offset)
{
    return *(volatile uint64_t *)((uint8_t *)dev->base + offset);
}

/*--------------------------------------------------------------------------
 * 1. Open the CXL device and map MMIO BAR
 *--------------------------------------------------------------------------*/
int capcxl_open(capcxl_dev_t *dev, const char *device_path)
{
    dev->fd = open(device_path, O_RDWR | O_SYNC);
    if (dev->fd < 0) {
        perror("Failed to open CXL device");
        return -1;
    }

    /* Map the MMIO BAR (BAR2 typically for CXL Type 2 CAFU region) */
    dev->size = 64 * 1024; /* 64 KB MMIO region */
    dev->base = mmap(NULL, dev->size, PROT_READ | PROT_WRITE,
                     MAP_SHARED, dev->fd, 0);
    if (dev->base == MAP_FAILED) {
        perror("Failed to mmap MMIO BAR");
        close(dev->fd);
        return -1;
    }

    printf("[CapCXL] Device opened: %s\n", device_path);
    return 0;
}

void capcxl_close(capcxl_dev_t *dev)
{
    if (dev->base && dev->base != MAP_FAILED)
        munmap((void *)dev->base, dev->size);
    if (dev->fd >= 0)
        close(dev->fd);
}

/*--------------------------------------------------------------------------
 * 2. SPDM Key Exchange
 *--------------------------------------------------------------------------
 * In a real implementation, this uses libspdm to perform:
 *   GET_VERSION -> GET_CAPABILITIES -> NEGOTIATE_ALGORITHMS ->
 *   CHALLENGE -> KEY_EXCHANGE
 *
 * The SPDM engine in the FPGA (capcxl_spdm_engine.sv) handles the
 * responder side. After KEY_EXCHANGE completes, the derived key is
 * automatically loaded into the CEU's XOR secret register.
 *
 * This example shows the conceptual flow. For production, use libspdm.
 *--------------------------------------------------------------------------*/
int capcxl_spdm_key_exchange(capcxl_dev_t *dev)
{
    printf("[SPDM] Starting key exchange with CapCXL device...\n");

    /*
     * In a real system, the SPDM protocol runs over the CXL DOE mailbox:
     *
     *   // 1. Send GET_VERSION via DOE
     *   spdm_send_request(doe_fd, SPDM_GET_VERSION, ...);
     *   spdm_receive_response(doe_fd, &version_rsp);
     *
     *   // 2. Send GET_CAPABILITIES
     *   spdm_send_request(doe_fd, SPDM_GET_CAPABILITIES, ...);
     *   spdm_receive_response(doe_fd, &caps_rsp);
     *
     *   // 3. NEGOTIATE_ALGORITHMS
     *   spdm_send_request(doe_fd, SPDM_NEGOTIATE_ALGORITHMS, ...);
     *   spdm_receive_response(doe_fd, &algo_rsp);
     *
     *   // 4. CHALLENGE (authenticate the device)
     *   spdm_send_request(doe_fd, SPDM_CHALLENGE, ...);
     *   spdm_receive_response(doe_fd, &challenge_rsp);
     *   verify_signature(challenge_rsp);
     *
     *   // 5. KEY_EXCHANGE (establish shared secret)
     *   spdm_send_request(doe_fd, SPDM_KEY_EXCHANGE, ...);
     *   spdm_receive_response(doe_fd, &key_rsp);
     *   shared_secret = derive_key(key_rsp);
     *
     * After KEY_EXCHANGE, the FPGA's SPDM engine automatically provisions
     * the derived key into the CEU. The host compiler uses this same
     * derived key to generate capability tokens.
     */

    /* For this example, manually set a key via MMIO (bypasses SPDM) */
    uint64_t secret_key = 0x3F; /* 6-bit key: 111111 */
    mmio_write64(dev, MMIO_CEU_TOKEN_IN, secret_key);
    mmio_write64(dev, MMIO_CEU_CMD, CEU_CMD_SET_KEY);
    usleep(100);

    uint64_t status = mmio_read64(dev, MMIO_CEU_STATUS);
    if ((status & 0xF) != CEU_STS_OK) {
        printf("[SPDM] Key exchange failed (status=0x%lx)\n", status);
        return -1;
    }

    printf("[SPDM] Key exchange complete. CEU secret key provisioned.\n");
    printf("[SPDM] Secret key: 0x%02lx (6-bit)\n", secret_key);
    return 0;
}

/*--------------------------------------------------------------------------
 * 3. Generate a capability token via MMIO doorbell
 *--------------------------------------------------------------------------*/
typedef struct {
    uint64_t token;     /* The capability token value */
    uint64_t lam_value; /* Value to encode in LAM bits (token XOR secret_key) */
} capcxl_token_t;

int capcxl_generate_token(capcxl_dev_t *dev, capcxl_token_t *tok)
{
    /* Ask CEU to generate a new token */
    mmio_write64(dev, MMIO_CEU_CMD, CEU_CMD_GEN_TOKEN);
    usleep(10);

    uint64_t status = mmio_read64(dev, MMIO_CEU_STATUS);
    if ((status & 0xF) != CEU_STS_OK) {
        printf("[CEU] Token generation failed\n");
        return -1;
    }

    tok->token     = mmio_read64(dev, MMIO_CEU_TOKEN_OUT) & CAP_TOKEN_MASK;
    tok->lam_value = mmio_read64(dev, MMIO_CEU_ADDR_OUT) & CAP_TOKEN_MASK;

    printf("[CEU] Generated token: 0x%02lx, LAM value: 0x%02lx\n",
           tok->token, tok->lam_value);
    return 0;
}

/*--------------------------------------------------------------------------
 * 4. LAM bit padding - encode capability token into a virtual address
 *--------------------------------------------------------------------------
 * Intel LAM (Linear Address Masking) allows software to store metadata
 * in the upper bits of virtual addresses (bits 62:57 for LAM57).
 *
 * The CapCXL compiler encodes the capability token into these LAM bits.
 * The CEU hardware verifies the token before allowing memory access.
 *
 * Address layout:
 *   [63]    - Sign extension / kernel bit
 *   [62:57] - LAM bits (capability token, XOR'd with secret key)
 *   [56:0]  - Real virtual address
 *
 * After CEU verification:
 *   [63:58] - Zeroed
 *   [57]    - C-bit set to 1 (capability verified)
 *   [56:0]  - Original address
 *--------------------------------------------------------------------------*/
static inline void *capcxl_pad_lam(void *addr, uint64_t lam_value)
{
    uint64_t va = (uint64_t)addr;

    /* Clear LAM bit field */
    va &= ~(((1ULL << LAM_TOKEN_WIDTH) - 1) << LAM_BIT_LO);

    /* Encode LAM value (token XOR secret_key) */
    va |= (lam_value & ((1ULL << LAM_TOKEN_WIDTH) - 1)) << LAM_BIT_LO;

    return (void *)va;
}

static inline void *capcxl_strip_lam(void *addr)
{
    uint64_t va = (uint64_t)addr;
    va &= ~(((1ULL << LAM_TOKEN_WIDTH) - 1) << LAM_BIT_LO);
    return (void *)va;
}

/*--------------------------------------------------------------------------
 * 5. Shadow register setup (base+bounds enforcement)
 *--------------------------------------------------------------------------
 * Shadow registers define per-allocation base+bounds with permissions.
 * The compiler sets these when allocating capability-protected regions.
 *
 * Each shadow register has:
 *   - base:  start of the allowed region
 *   - bound: end of the allowed region (exclusive)
 *   - token: the capability token associated with this region
 *   - perms: RWX permission bits
 *--------------------------------------------------------------------------*/
int capcxl_set_shadow_register(capcxl_dev_t *dev, int index,
                                uint64_t base, uint64_t bound,
                                uint8_t token, uint8_t perms)
{
    if (index >= 16) {
        printf("[CEU] Shadow register index %d out of range\n", index);
        return -1;
    }

    uint64_t meta = ((uint64_t)(token & CAP_TOKEN_MASK)) |
                    ((uint64_t)(perms & 0x7) << CAP_TOKEN_WIDTH) |
                    (1ULL << 12) |  /* cbit */
                    (1ULL << 13) |  /* valid */
                    ((uint64_t)(index & 0xF) << 16);

    /* Write base, bound, and token+perms+index via MMIO doorbell. */
    mmio_write64(dev, MMIO_CEU_ADDR_IN,  base);
    mmio_write64(dev, MMIO_CEU_ADDR_OUT, bound);
    mmio_write64(dev, MMIO_CEU_TOKEN_IN, meta);
    mmio_write64(dev, MMIO_CEU_CMD, CEU_CMD_SET_SHADOW);
    usleep(10);

    uint64_t status = mmio_read64(dev, MMIO_CEU_STATUS);
    if ((status & 0xF) != CEU_STS_OK) {
        printf("[CEU] Shadow register %d setup failed\n", index);
        return -1;
    }

    printf("[CEU] Shadow reg[%d]: base=0x%lx bound=0x%lx perms=%c%c%c\n",
           index, base, bound,
           (perms & 0x1) ? 'R' : '-',
           (perms & 0x2) ? 'W' : '-',
           (perms & 0x4) ? 'X' : '-');
    return 0;
}

/*--------------------------------------------------------------------------
 * 6. SAT table programming (multi-host access control, Port 1)
 *--------------------------------------------------------------------------
 * Programs a SAT entry to allow/deny a specific host access to a
 * DCD (Dynamic Capacity Device) region.
 *
 * The SAT MMIO is at offset 0x1000+ in the CAFU AVMM space.
 *--------------------------------------------------------------------------*/
int capcxl_set_sat_entry(capcxl_dev_t *dev, int index,
                          uint16_t host_id, uint16_t group_id,
                          uint64_t region_base, uint64_t region_size,
                          uint8_t perms)
{
    uint32_t sat_offset = MMIO_SAT_BASE + index * 32;

    /* Field 0: host_id[63:48] | group_id[47:32] | perms[31:29] | valid[28] */
    uint64_t field0 = ((uint64_t)host_id << 48) |
                      ((uint64_t)group_id << 32) |
                      ((uint64_t)(perms & 0x7) << 29) |
                      (1ULL << 28); /* valid=1 */
    mmio_write64(dev, sat_offset + 0, field0);
    /* Field 1: dcd_region_base */
    mmio_write64(dev, sat_offset + 8, region_base);
    /* Field 2: dcd_region_size */
    mmio_write64(dev, sat_offset + 16, region_size);

    printf("[SAT] Entry[%d]: host=0x%04x region=[0x%lx, +0x%lx) perms=%c%c%c\n",
           index, host_id, region_base, region_size,
           (perms & 0x1) ? 'R' : '-',
           (perms & 0x2) ? 'W' : '-',
           (perms & 0x4) ? 'X' : '-');
    return 0;
}

/*--------------------------------------------------------------------------
 * 7. Complete example: allocate, protect, and access CXL memory
 *--------------------------------------------------------------------------*/
int main(int argc, char *argv[])
{
    capcxl_dev_t dev = {0};
    const char *devpath = (argc > 1) ? argv[1] : "/dev/cxl/mem0";

    printf("=== CapCXL Host Example ===\n\n");

    /* Step 1: Open device */
    if (capcxl_open(&dev, devpath) != 0)
        return 1;

    /* Step 2: Establish SPDM session and provision CEU key */
    if (capcxl_spdm_key_exchange(&dev) != 0) {
        capcxl_close(&dev);
        return 1;
    }

    /* Step 3: Generate a capability token */
    capcxl_token_t tok;
    if (capcxl_generate_token(&dev, &tok) != 0) {
        capcxl_close(&dev);
        return 1;
    }

    /* Step 4: Set up shadow register for a 4KB region */
    uint64_t alloc_base = 0x0000000010000000ULL; /* Example base address */
    uint64_t alloc_size = 0x1000;                 /* 4 KB */
    capcxl_set_shadow_register(&dev, 0,
                                alloc_base,
                                alloc_base + alloc_size,
                                tok.token & CAP_TOKEN_MASK,
                                0x03 /* RW */);

    /* Step 5: Set up SAT entry for Port 1 multi-host access */
    capcxl_set_sat_entry(&dev, 0,
                          0x0001,     /* Host ID */
                          0x0000,     /* Group ID */
                          0x0000000080000000ULL, /* DCD region base */
                          0x0000000040000000ULL, /* 1 GB region */
                          0x03 /* RW */);

    /* Step 6: Access CXL memory with capability-protected address */
    printf("\n--- Accessing CXL memory with capability protection ---\n");

    /*
     * In a real system with CXL.mem mapped to the host physical address
     * space and Intel LAM enabled:
     *
     *   // The compiler emits LAM-padded addresses for capability pointers
     *   volatile uint64_t *cxl_mem = mmap_cxl_region(alloc_base, alloc_size);
     *   void *cap_ptr = capcxl_pad_lam(cxl_mem, tok.lam_value);
     *
     *   // Write through capability pointer (CEU verifies LAM token)
     *   *(volatile uint64_t *)cap_ptr = 0xDEADBEEFCAFEBABEULL;
     *
     *   // Read back (CEU verifies again)
     *   uint64_t val = *(volatile uint64_t *)cap_ptr;
     *   printf("Read back: 0x%016lx\n", val);
     *
     *   // Attempting access with wrong token causes CEU FAULT:
     *   void *bad_ptr = capcxl_pad_lam(cxl_mem, 0x15); // wrong token!
     *   // *(volatile uint64_t *)bad_ptr = 0;  // <-- would trigger FAULT IRQ
     */

    /* Demonstrate LAM padding */
    void *example_addr = (void *)alloc_base;
    void *cap_addr = capcxl_pad_lam(example_addr, tok.lam_value);
    void *stripped = capcxl_strip_lam(cap_addr);

    printf("  Original address:    0x%016lx\n", (uint64_t)example_addr);
    printf("  LAM-padded address:  0x%016lx\n", (uint64_t)cap_addr);
    printf("  LAM bits [62:57]:    0x%02llx\n",
           ((uint64_t)cap_addr >> LAM_BIT_LO) & ((1ULL << LAM_TOKEN_WIDTH) - 1));
    printf("  Stripped address:    0x%016lx\n", (uint64_t)stripped);

    /* Verify manual token check via MMIO */
    printf("\n--- Manual token verification via MMIO ---\n");
    mmio_write64(&dev, MMIO_CEU_TOKEN_IN, tok.lam_value);
    mmio_write64(&dev, MMIO_CEU_CMD, CEU_CMD_VERIFY);
    usleep(10);
    uint64_t verify_status = mmio_read64(&dev, MMIO_CEU_STATUS);
    printf("  Valid token verify:   %s (status=0x%lx)\n",
           (verify_status & 0xF) == CEU_STS_OK ? "PASS" : "FAIL",
           verify_status & 0xF);

    /*
     * CEU_CMD_VERIFY only checks token decode/revocation. Full forged-access
     * blocking happens on the inline path where token, shadow bounds, and
     * permissions are checked together. This null-token probe should fail.
     */
    uint64_t null_lam = (tok.token ^ tok.lam_value) & CAP_TOKEN_MASK;
    mmio_write64(&dev, MMIO_CEU_TOKEN_IN, null_lam);
    mmio_write64(&dev, MMIO_CEU_CMD, CEU_CMD_VERIFY);
    usleep(10);
    verify_status = mmio_read64(&dev, MMIO_CEU_STATUS);
    printf("  Null token verify:    %s (status=0x%lx)\n",
           (verify_status & 0xF) != CEU_STS_OK ? "BLOCKED" : "PASSED",
           verify_status & 0xF);

    /* Cleanup */
    capcxl_close(&dev);
    printf("\n=== CapCXL Example Complete ===\n");
    return 0;
}
