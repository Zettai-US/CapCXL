/* SPDX-License-Identifier: MIT */
#define _GNU_SOURCE

#include "capcxl_runtime.h"
#include "capcxl_internal.h"
#include "capcxl_malloc.h"

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
#include <pthread.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/file.h>
#include <sys/random.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#if defined(__x86_64__)
#include <asm/prctl.h>
#endif

#ifndef ARCH_ENABLE_TAGGED_ADDR
#define ARCH_ENABLE_TAGGED_ADDR 0x4002
#endif
#ifndef ARCH_GET_UNTAG_MASK
#define ARCH_GET_UNTAG_MASK 0x4001
#endif
#ifndef ARCH_GET_MAX_TAG_BITS
#define ARCH_GET_MAX_TAG_BITS 0x4003
#endif
#ifndef ARCH_REQ_XCOMP_PERM
#define ARCH_REQ_XCOMP_PERM 0x1023
#endif
#ifndef ARCH_XCOMP_TILECFG
#define ARCH_XCOMP_TILECFG 17
#endif
#ifndef ARCH_XCOMP_TILEDATA
#define ARCH_XCOMP_TILEDATA 18
#endif

#define CAPCXL_DEFAULT_PF0_BDF   "0000:15:00.0"
#define CAPCXL_DEFAULT_MMIO_PATH "/sys/bus/pci/devices/" CAPCXL_DEFAULT_PF0_BDF "/resource0"
#define CAPCXL_DEFAULT_BAR_SIZE  (64u * 1024u)
#define CAPCXL_MAX_SHADOW        64u
#define CAPCXL_MAX_REGIONS       4096u

#define MMIO_CEU_CMD        0x0000u
#define MMIO_CEU_STATUS     0x0008u
#define MMIO_CEU_TOKEN_IN   0x0010u
#define MMIO_CEU_TOKEN_OUT  0x0018u
#define MMIO_CEU_ADDR_IN    0x0020u
#define MMIO_CEU_ADDR_OUT   0x0028u
#define MMIO_FAULT_INFO     0x0040u
#define MMIO_SHADOW_BASE    0x0100u
#define MMIO_META_CFG       0x0320u
#define MMIO_META_FLUSH     0x0328u

#define CEU_CMD_GEN_TOKEN   0x1u
#define CEU_CMD_REVOKE      0x2u
#define CEU_CMD_VERIFY      0x3u
#define CEU_CMD_SET_KEY     0x4u
#define CEU_STS_OK          0x0u

typedef struct capcxl_region {
    uintptr_t raw;
    size_t size;
    uint8_t token;
    uint8_t lam;
    uint8_t shadow;
    uint8_t active;
} capcxl_region_t;

typedef struct capcxl_state {
    pthread_mutex_t lock;
    volatile uint8_t *bar;
    size_t bar_size;
    int fd;
    int lock_fd;
    int initialized;
    int hw_enabled;
    int lam_enabled;
    int amx_enabled;
    int debug;
    int require_hw;
    uint8_t key;
    uint8_t next_token;
    uint32_t next_shadow;
    uint32_t region_cursor;
    size_t min_region_size;
    capcxl_region_t regions[CAPCXL_MAX_REGIONS];
} capcxl_state_t;

static capcxl_state_t g_capcxl = {
    .lock = PTHREAD_MUTEX_INITIALIZER,
    .bar = NULL,
    .bar_size = CAPCXL_DEFAULT_BAR_SIZE,
    .fd = -1,
    .lock_fd = -1,
    .initialized = 0,
    .hw_enabled = 0,
    .lam_enabled = 0,
    .amx_enabled = 0,
    .debug = 0,
    .require_hw = 0,
    .key = 0,
    .next_token = 1,
    .next_shadow = 0,
    .region_cursor = 0,
    .min_region_size = 4096,
};

static int env_truthy(const char *name)
{
    const char *v = getenv(name);
    if (!v || !*v)
        return 0;
    return !strcmp(v, "1") || !strcasecmp(v, "true") ||
           !strcasecmp(v, "yes") || !strcasecmp(v, "on");
}

static uint64_t env_u64(const char *name, uint64_t def)
{
    const char *v = getenv(name);
    char *end = NULL;

    if (!v || !*v)
        return def;

    errno = 0;
    uint64_t out = strtoull(v, &end, 0);
    if (errno || end == v)
        return def;
    return out;
}

static void capcxl_make_mmio_path(char *out, size_t out_sz)
{
    const char *bdf = getenv("CAPCXL_PF0_BDF");
    uint64_t resource = env_u64("CAPCXL_PF0_RESOURCE", 0);

    if (!bdf || !*bdf)
        bdf = CAPCXL_DEFAULT_PF0_BDF;

    snprintf(out, out_sz, "/sys/bus/pci/devices/%s/resource%" PRIu64,
             bdf, resource);
}

static void capcxl_log(const char *fmt, ...)
{
    va_list ap;

    if (!g_capcxl.debug)
        return;

    fprintf(stderr, "[capcxl] ");
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
}

static inline uint64_t mmio_read64(uint32_t off)
{
    volatile uint64_t *p = (volatile uint64_t *)(g_capcxl.bar + off);
    return *p;
}

static inline void mmio_write64(uint32_t off, uint64_t value)
{
    volatile uint64_t *p = (volatile uint64_t *)(g_capcxl.bar + off);
    *p = value;
    __sync_synchronize();
}

static uint8_t random_token_bits(void)
{
    uint8_t x = 0;

    if (getrandom(&x, sizeof(x), 0) != (ssize_t)sizeof(x)) {
        x = (uint8_t)((getpid() ^ time(NULL) ^ (uintptr_t)&x) & 0xffu);
    }

    x &= CAPCXL_TOKEN_MASK;
    return x ? x : 1;
}

static int lam_mask_is_active(void)
{
#if defined(__x86_64__) && defined(SYS_arch_prctl)
    unsigned long mask = ~0ul;
    long rc = syscall(SYS_arch_prctl, ARCH_GET_UNTAG_MASK, &mask);
    if (rc == 0 && (mask & CAPCXL_LAM_MASK) == 0)
        return 1;
#endif
    return 0;
}

int __capcxl_runtime_enable_lam(void)
{
#if defined(__x86_64__) && defined(SYS_arch_prctl)
    unsigned long tag_bits = env_u64("CAPCXL_LAM_BITS", CAPCXL_TOKEN_WIDTH);
    unsigned long max_bits = 0;

    if (lam_mask_is_active()) {
        g_capcxl.lam_enabled = 1;
        return 0;
    }

    (void)syscall(SYS_arch_prctl, ARCH_GET_MAX_TAG_BITS, &max_bits);

    /*
     * Newer x86 kernels use ARCH_ENABLE_TAGGED_ADDR for LAM. Passing the
     * desired tag-bit count is accepted by current kernels; if the platform
     * does not support it, the runtime falls back to untagged pointers unless
     * CAPCXL_FORCE_TAGS=1 is set.
     */
    if (syscall(SYS_arch_prctl, ARCH_ENABLE_TAGGED_ADDR, tag_bits) == 0 ||
        syscall(SYS_arch_prctl, ARCH_ENABLE_TAGGED_ADDR, 0ul) == 0) {
        g_capcxl.lam_enabled = lam_mask_is_active() || 1;
        capcxl_log("LAM enabled for %lu tag bits", tag_bits);
        return 0;
    }

    capcxl_log("LAM enable failed: %s", strerror(errno));
    return -1;
#else
    return -1;
#endif
}

int __capcxl_runtime_enable_amx(void)
{
#if defined(__x86_64__) && defined(SYS_arch_prctl)
    long cfg = syscall(SYS_arch_prctl, ARCH_REQ_XCOMP_PERM, ARCH_XCOMP_TILECFG);
    long data = syscall(SYS_arch_prctl, ARCH_REQ_XCOMP_PERM, ARCH_XCOMP_TILEDATA);

    if (cfg == 0 && data == 0) {
        g_capcxl.amx_enabled = 1;
        capcxl_log("AMX tile state enabled");
        return 0;
    }

    capcxl_log("AMX enable failed: %s", strerror(errno));
    return -1;
#else
    return -1;
#endif
}

static int open_ceu_mmio_locked(void)
{
    const char *path = getenv("CAPCXL_MMIO");
    char default_path[256];
    int wants_hw = env_truthy("CAPCXL_ENABLE") || (path && *path);

    if (!wants_hw) {
        capcxl_log("hardware disabled; set CAPCXL_ENABLE=1 to program CEU");
        return 0;
    }

    if (!path || !*path) {
        capcxl_make_mmio_path(default_path, sizeof(default_path));
        path = default_path;
    }

    g_capcxl.bar_size = (size_t)env_u64("CAPCXL_BAR_SIZE", CAPCXL_DEFAULT_BAR_SIZE);
    g_capcxl.fd = open(path, O_RDWR | O_SYNC);
    if (g_capcxl.fd < 0) {
        capcxl_log("open %s failed: %s", path, strerror(errno));
        return g_capcxl.require_hw ? -1 : 0;
    }

    struct stat st;
    char lock_name[96];
    int lock_len;
    if (fstat(g_capcxl.fd, &st) != 0) {
        capcxl_log("cannot stat CEU BAR %s: %s", path, strerror(errno));
        close(g_capcxl.fd);
        g_capcxl.fd = -1;
        return g_capcxl.require_hw ? -1 : 0;
    }
    lock_len = snprintf(lock_name, sizeof(lock_name), "/shm-ceu-%llx-%llx",
                        (unsigned long long)st.st_dev,
                        (unsigned long long)st.st_ino);
    if (lock_len < 0 || (size_t)lock_len >= sizeof(lock_name)) {
        capcxl_log("CEU lock name for %s is too long", path);
        close(g_capcxl.fd);
        g_capcxl.fd = -1;
        return g_capcxl.require_hw ? -1 : 0;
    }
    g_capcxl.lock_fd = shm_open(lock_name, O_CREAT | O_RDWR, 0600);
    if (g_capcxl.lock_fd < 0 || ftruncate(g_capcxl.lock_fd, 1) != 0) {
        capcxl_log("open CEU shared lock failed: %s", strerror(errno));
        if (g_capcxl.lock_fd >= 0)
            close(g_capcxl.lock_fd);
        close(g_capcxl.fd);
        g_capcxl.lock_fd = -1;
        g_capcxl.fd = -1;
        return g_capcxl.require_hw ? -1 : 0;
    }

    void *p = mmap(NULL, g_capcxl.bar_size, PROT_READ | PROT_WRITE,
                   MAP_SHARED, g_capcxl.fd, 0);
    if (p == MAP_FAILED) {
        capcxl_log("mmap %s failed: %s", path, strerror(errno));
        close(g_capcxl.lock_fd);
        close(g_capcxl.fd);
        g_capcxl.lock_fd = -1;
        g_capcxl.fd = -1;
        return g_capcxl.require_hw ? -1 : 0;
    }

    g_capcxl.bar = (volatile uint8_t *)p;
    g_capcxl.hw_enabled = 1;
    capcxl_log("mapped CEU MMIO at %s", path);
    return 0;
}

static int program_key_locked(void)
{
    uint64_t env_key = env_u64("CAPCXL_KEY", UINT64_MAX);

    if (env_key == UINT64_MAX)
        g_capcxl.key = random_token_bits();
    else
        g_capcxl.key = (uint8_t)(env_key & CAPCXL_TOKEN_MASK);

    if (g_capcxl.key == 0)
        g_capcxl.key = 1;

    if (!g_capcxl.hw_enabled)
        return 0;

    mmio_write64(MMIO_CEU_TOKEN_IN, g_capcxl.key);
    mmio_write64(MMIO_CEU_CMD, CEU_CMD_SET_KEY);
    usleep(50);

    uint64_t sts = mmio_read64(MMIO_CEU_STATUS) & 0xfu;
    if (sts != CEU_STS_OK) {
        capcxl_log("CEU key program failed: status=0x%" PRIx64, sts);
        return g_capcxl.require_hw ? -1 : 0;
    }

    capcxl_log("CEU key provisioned with 6-bit bootstrap key 0x%02x",
               g_capcxl.key);
    return 0;
}

int __capcxl_runtime_init(void)
{
    int rc = 0;

    pthread_mutex_lock(&g_capcxl.lock);
    if (g_capcxl.initialized) {
        pthread_mutex_unlock(&g_capcxl.lock);
        return 0;
    }

    g_capcxl.debug = env_truthy("CAPCXL_DEBUG");
    g_capcxl.require_hw = env_truthy("CAPCXL_REQUIRE");
    g_capcxl.min_region_size = (size_t)env_u64("CAPCXL_MIN_REGION", 4096);
    /* malloc may have been entered by the dynamic loader before main() set
     * its environment.  Refresh the device-visible arena base at each explicit
     * runtime initialization instead of freezing a pre-main value. */
    __capcxl_malloc_set_dpa_base(env_u64("CAPCXL_DPA_BASE", 0));

    if (env_truthy("CAPCXL_ENABLE_LAM"))
        (void)__capcxl_runtime_enable_lam();

    if (env_truthy("CAPCXL_AMX"))
        (void)__capcxl_runtime_enable_amx();

    rc = open_ceu_mmio_locked();
    if (rc == 0 && g_capcxl.hw_enabled &&
        flock(g_capcxl.lock_fd, LOCK_EX) != 0)
        rc = -1;
    if (rc == 0)
        rc = program_key_locked();
    if (rc == 0 && g_capcxl.hw_enabled) {
        /* Discard metadata that may have survived a crashed owner before this
         * runtime starts publishing its own allocations. */
        mmio_write64(MMIO_META_FLUSH, 1u);
        /* CXL.mem exposes DPA to the device; virtual LAM bits do not survive
         * CPU address translation.  bit1 selects physical mode. */
        mmio_write64(MMIO_META_CFG,
                     2u | (env_truthy("CAPCXL_STRICT") ? 0u : 1u));
    }
    if (g_capcxl.hw_enabled && g_capcxl.lock_fd >= 0)
        (void)flock(g_capcxl.lock_fd, LOCK_UN);

    g_capcxl.initialized = (rc == 0);
    pthread_mutex_unlock(&g_capcxl.lock);
    return rc;
}

void __capcxl_runtime_fini(void)
{
    pthread_mutex_lock(&g_capcxl.lock);
    if (g_capcxl.bar && g_capcxl.bar != MAP_FAILED)
        munmap((void *)g_capcxl.bar, g_capcxl.bar_size);
    if (g_capcxl.fd >= 0)
        close(g_capcxl.fd);
    if (g_capcxl.lock_fd >= 0)
        close(g_capcxl.lock_fd);
    g_capcxl.bar = NULL;
    g_capcxl.fd = -1;
    g_capcxl.lock_fd = -1;
    g_capcxl.hw_enabled = 0;
    g_capcxl.initialized = 0;
    pthread_mutex_unlock(&g_capcxl.lock);
}

void *__capcxl_strip_pointer(const void *ptr)
{
    uintptr_t va = (uintptr_t)ptr;
    va &= ~(uintptr_t)CAPCXL_LAM_MASK;
    return (void *)va;
}

void *__capcxl_pad_pointer(const void *ptr, uint64_t lam_value)
{
    uintptr_t va = (uintptr_t)__capcxl_strip_pointer(ptr);
    va |= (uintptr_t)((lam_value & CAPCXL_TOKEN_MASK) << CAPCXL_LAM_BIT_LO);
    return (void *)va;
}

static uint8_t allocate_token_locked(void)
{
    for (unsigned i = 0; i < (1u << CAPCXL_TOKEN_WIDTH); ++i) {
        uint8_t token = g_capcxl.next_token++ & CAPCXL_TOKEN_MASK;
        if (g_capcxl.next_token == 0)
            g_capcxl.next_token = 1;
        if (token != 0 && token != g_capcxl.key)
            return token;
    }

    return (g_capcxl.key == 1) ? 2 : 1;
}

static void program_shadow_locked(uint8_t idx, uintptr_t base, uintptr_t bound,
                                  uint8_t token, uint8_t perms)
{
    uint64_t meta = token |
                    ((uint64_t)(perms & 0x7u) << CAPCXL_TOKEN_WIDTH) |
                    (1ull << 12) |
                    (1ull << 13);

    if (!g_capcxl.hw_enabled)
        return;

    uint32_t off = MMIO_SHADOW_BASE + (uint32_t)idx * 32u;
    mmio_write64(off + 0u, (uint64_t)base);
    mmio_write64(off + 8u, (uint64_t)bound);
    mmio_write64(off + 16u, meta);
}

static void revoke_token_locked(uint8_t lam, uint8_t shadow)
{
    if (!g_capcxl.hw_enabled)
        return;

    mmio_write64(MMIO_CEU_TOKEN_IN, lam);
    mmio_write64(MMIO_CEU_ADDR_IN, ((uint64_t)shadow & 0xffu) << 4);
    mmio_write64(MMIO_CEU_CMD, CEU_CMD_REVOKE);
}

static capcxl_region_t *find_region_locked(uintptr_t raw)
{
    for (unsigned i = 0; i < CAPCXL_MAX_REGIONS; ++i) {
        capcxl_region_t *r = &g_capcxl.regions[i];
        if (r->active && r->raw == raw)
            return r;
    }
    return NULL;
}

static capcxl_region_t *allocate_region_slot_locked(void)
{
    for (unsigned i = 0; i < CAPCXL_MAX_REGIONS; ++i) {
        capcxl_region_t *r = &g_capcxl.regions[i];
        if (!r->active)
            return r;
    }

    capcxl_region_t *r = &g_capcxl.regions[g_capcxl.region_cursor++ %
                                           CAPCXL_MAX_REGIONS];
    revoke_token_locked(r->lam, r->shadow);
    memset(r, 0, sizeof(*r));
    return r;
}

void *__capcxl_register_region(void *ptr, size_t size, uint32_t perms)
{
    uintptr_t raw;
    uint8_t token;
    uint8_t lam;
    uint8_t shadow;
    capcxl_region_t *slot;

    if (!ptr || ptr == MAP_FAILED || size == 0)
        return ptr;

    if (__capcxl_runtime_init() != 0)
        return ptr;

    if (size < g_capcxl.min_region_size)
        return ptr;

    raw = (uintptr_t)__capcxl_strip_pointer(ptr);

    pthread_mutex_lock(&g_capcxl.lock);
    token = allocate_token_locked();
    lam = (uint8_t)((token ^ g_capcxl.key) & CAPCXL_TOKEN_MASK);
    if (lam == 0) {
        token = allocate_token_locked();
        lam = (uint8_t)((token ^ g_capcxl.key) & CAPCXL_TOKEN_MASK);
    }

    shadow = token;
    slot = allocate_region_slot_locked();
    slot->raw = raw;
    slot->size = size;
    slot->token = token;
    slot->lam = lam;
    slot->shadow = shadow;
    slot->active = 1;

    program_shadow_locked(shadow, raw, raw + size, token, (uint8_t)perms);
    pthread_mutex_unlock(&g_capcxl.lock);

    return (g_capcxl.lam_enabled || env_truthy("CAPCXL_FORCE_TAGS")) ?
           __capcxl_pad_pointer((void *)raw, lam) : (void *)raw;
}

void __capcxl_revoke_region(void *ptr)
{
    uintptr_t raw;
    capcxl_region_t *r;

    if (!ptr || ptr == MAP_FAILED)
        return;

    raw = (uintptr_t)__capcxl_strip_pointer(ptr);
    pthread_mutex_lock(&g_capcxl.lock);
    r = find_region_locked(raw);
    if (r) {
        revoke_token_locked(r->lam, r->shadow);
        memset(r, 0, sizeof(*r));
    }
    pthread_mutex_unlock(&g_capcxl.lock);
}

void *__capcxl_realloc(void *ptr, size_t size)
{
    void *raw;
    void *new_raw;

    if (!ptr)
        return __capcxl_register_region(realloc(NULL, size), size, CAPCXL_PERM_RW);

    raw = __capcxl_strip_pointer(ptr);
    new_raw = realloc(raw, size);
    if (!new_raw)
        return NULL;

    __capcxl_revoke_region(ptr);
    return __capcxl_register_region(new_raw, size, CAPCXL_PERM_RW);
}

int __capcxl_runtime_stats(capcxl_runtime_stats_t *stats)
{
    uint32_t active = 0;

    if (!stats)
        return -1;

    memset(stats, 0, sizeof(*stats));
    pthread_mutex_lock(&g_capcxl.lock);
    for (unsigned i = 0; i < CAPCXL_MAX_REGIONS; ++i) {
        if (g_capcxl.regions[i].active)
            active++;
    }

    stats->initialized = g_capcxl.initialized;
    stats->hw_enabled = g_capcxl.hw_enabled;
    stats->lam_enabled = g_capcxl.lam_enabled;
    stats->amx_enabled = g_capcxl.amx_enabled;
    stats->active_regions = active;
    stats->shadow_slots = CAPCXL_MAX_SHADOW;
    stats->tagged_regions = capcxl_malloc_tagged_count();
    if (g_capcxl.hw_enabled) {
        stats->ceu_status = mmio_read64(MMIO_CEU_STATUS);
        stats->fault_info = mmio_read64(MMIO_FAULT_INFO);
    }
    pthread_mutex_unlock(&g_capcxl.lock);
    return 0;
}

/* --- internal engine interface (capcxl_internal.h) ------------------- */

int __capcxl_hw_enabled(void)
{
    return g_capcxl.hw_enabled;
}

uint8_t __capcxl_hw_key(void)
{
    return g_capcxl.key;
}

uint8_t __capcxl_hw_token_alloc(void)
{
    uint8_t token;

    pthread_mutex_lock(&g_capcxl.lock);
    token = allocate_token_locked();
    pthread_mutex_unlock(&g_capcxl.lock);
    return token;
}

void __capcxl_hw_token_free(uint8_t token)
{
    /* revoke_token_locked XORs TOKEN_IN with the key, so hand it the
     * LAM value to revoke the token itself. */
    uint8_t lam = (uint8_t)(token ^ g_capcxl.key);

    pthread_mutex_lock(&g_capcxl.lock);
    revoke_token_locked(lam, token);
    pthread_mutex_unlock(&g_capcxl.lock);
}

int __capcxl_hw_program_meta(uint32_t idx, uint64_t page, uint64_t base,
                             uint64_t bound, uint8_t token, uint8_t perms)
{
    if (!g_capcxl.hw_enabled)
        return 0;

    pthread_mutex_lock(&g_capcxl.lock);
    if (flock(g_capcxl.lock_fd, LOCK_EX) != 0) {
        pthread_mutex_unlock(&g_capcxl.lock);
        return -1;
    }
    mmio_write64(CAPCXL_MMIO_META_PAGE, page);
    mmio_write64(CAPCXL_MMIO_META_BASE, base);
    mmio_write64(CAPCXL_MMIO_META_BOUND, bound);
    mmio_write64(CAPCXL_MMIO_META_CTRL,
                 CAPCXL_META_CTRL(idx, 1, perms & 0x7u, token));

    uint64_t sts = mmio_read64(MMIO_CEU_STATUS) & 0xfu;

    (void)flock(g_capcxl.lock_fd, LOCK_UN);
    pthread_mutex_unlock(&g_capcxl.lock);

    return (sts == CEU_STS_OK) ? 0 : -1;
}

void __capcxl_hw_clear_meta(uint32_t idx)
{
    if (!g_capcxl.hw_enabled)
        return;
    pthread_mutex_lock(&g_capcxl.lock);
    if (flock(g_capcxl.lock_fd, LOCK_EX) != 0) {
        pthread_mutex_unlock(&g_capcxl.lock);
        return;
    }
    mmio_write64(CAPCXL_MMIO_META_CTRL, CAPCXL_META_CTRL(idx, 0, 0, 0));
    (void)flock(g_capcxl.lock_fd, LOCK_UN);
    pthread_mutex_unlock(&g_capcxl.lock);
}

__attribute__((constructor))
static void capcxl_constructor(void)
{
    if (!env_truthy("CAPCXL_NO_AUTO_INIT"))
        (void)__capcxl_runtime_init();
}

__attribute__((destructor))
static void capcxl_destructor(void)
{
    __capcxl_runtime_fini();
}
