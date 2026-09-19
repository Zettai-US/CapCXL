/* SPDX-License-Identifier: MIT */
/*
 * CapCXL malloc engine: libc allocation surface over a CXL HDM arena.
 *
 * Layout per allocation (CHERI convention - metadata outside bounds):
 *
 *   offset 0            32B
 *   +-------------------+-----------------------------+
 *   | header            | user data                   |
 *   +-------------------+-----------------------------+
 *                        ^ returned pointer, 16B-aligned
 *
 * Tagged allocations (default: malloc'd blocks >= CAPCXL_TAG_MIN with
 * default 16B alignment) reserve one CEU metadata entry for every DPA
 * page touched by the object.  The runtime never exposes process virtual
 * addresses to the Type-3 CEU.  Entries are cleared before reuse.  On a
 * hash collision or CEU programming failure allocations continue untagged,
 * or fail closed with CAPCXL_REQUIRE=1.
 */
#define _GNU_SOURCE

#include "capcxl_malloc.h"

#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include "capcxl_internal.h"
#include "capcxl_runtime.h"

#define CHUNK_MAGIC       0x434d4131u   /* "CMA1" */
#define CHUNK_MAGIC_FREED 0x46524545u   /* "FREE" */
#define PAGE_SIZE         4096u
#define SLAB_PAGES        64u
#define CLASS_MAX         2048u
#define CLASS_COUNT       8u            /* 16,32,...,2048 */

#define HDR_TAGGED (1u << 0)
#define HDR_LIBC   (1u << 1)
#define HDR_IDX_SHIFT 4
#define HDR_IDX_MASK  0xfffu
#define HDR_LAM_SHIFT 16
#define HDR_LAM_MASK  0x3ful

typedef struct capcxl_chunk_header {
    uint32_t magic;
    uint32_t flags;     /* HDR_* | meta idx in [15:4] | lam in [21:16] */
    uint64_t size;      /* requested size */
    uint32_t npages;    /* page-path allocations only */
    uint32_t rsv;
    uint64_t block_base; /* page-block start (may differ from user-32
                          * for over-aligned interior pointers) */
} capcxl_chunk_header_t;

/* 32 bytes: user pointer = chunk + 32 stays 16B-aligned (CHERI
 * capability alignment). */
_Static_assert(sizeof(capcxl_chunk_header_t) == 32,
               "chunk header must be 32 bytes");

typedef struct capcxl_page_block {
    uint32_t magic;     /* CHUNK_MAGIC */
    uint32_t npages;
    struct capcxl_page_block *next;
} capcxl_page_block_t;

static struct {
    pthread_mutex_t lock;
    int initialized;
    int passthrough;        /* CAPCXL_MALLOC=off */
    uint8_t *arena_base;
    size_t arena_size;
    size_t arena_bump;
    _Atomic uint64_t dpa_base; /* device DPA corresponding to arena_base */
    void *small_free[CLASS_COUNT];
    capcxl_page_block_t *pages_free;
    uint8_t hash_used[CAPCXL_META_TABLE_DEPTH / 8];
    unsigned long tagged_count;
} g = {
    .lock = PTHREAD_MUTEX_INITIALIZER,
};

/* Tag-policy knobs are read lazily (not snapshotted at engine init):
 * the load-time constructor may run before the program finishes its
 * own env setup, and the CEU BAR only appears once the runtime binds
 * the device. See hw_taggable()/fail_closed() below. */

/* glibc's real allocator, used for pointers that predate the preload
 * and for the exhaustion fallback. */
extern void *__libc_malloc(size_t);
extern void __libc_free(void *);
extern void *__libc_realloc(void *, size_t);
extern void *__libc_calloc(size_t, size_t);

static int env_is(const char *name, const char *want)
{
    const char *v = getenv(name);

    return v && !strcmp(v, want);
}

static size_t env_sz(const char *name, size_t def)
{
    const char *v = getenv(name);

    return v ? (size_t)strtoull(v, NULL, 0) : def;
}

/* Tag-policy knobs are read lazily (not snapshotted at engine init):
 * the load-time constructor may run before the program finishes its
 * own env setup, and the CEU BAR only appears once the runtime binds
 * the device. */
static int hw_taggable(void)
{
    return __capcxl_hw_enabled() || env_is("CAPCXL_FAKE_HDM", "1");
}

static int fail_closed(void)
{
    return env_is("CAPCXL_REQUIRE", "1");
}

static size_t class_of(size_t n)
{
    size_t sc = 0;

    while ((16ul << sc) < n)
        sc++;
    return sc;
}

/* Must match meta_hash in rtl/capability_extension_unit.sv: XOR-fold of
 * the 4KB page number down to META_IDX_WIDTH bits. */
static uint32_t meta_hash(uint64_t addr)
{
    return (uint32_t)(((addr >> 12) ^ (addr >> 24) ^ (addr >> 36)) &
                      (CAPCXL_META_TABLE_DEPTH - 1));
}

static int hash_reserve_locked(uint32_t h)
{
    if (g.hash_used[h >> 3] & (1u << (h & 7u)))
        return -1;
    g.hash_used[h >> 3] |= (uint8_t)(1u << (h & 7u));
    return 0;
}

static void hash_release_locked(uint32_t h)
{
    g.hash_used[h >> 3] &= (uint8_t)~(1u << (h & 7u));
}

/* Membership test that never dereferences p: pointers outside the
 * arena belong to libc (allocated pre-preload by ld.so, or by the
 * exhaustion fallback) and must not have their header probed. */
static int in_arena(void *p)
{
    uintptr_t a = (uintptr_t)p;

    return g.arena_base && a >= (uintptr_t)g.arena_base &&
           a < (uintptr_t)g.arena_base + g.arena_bump;
}

static void engine_init_locked(void)
{
    size_t want = env_sz("CAPCXL_ARENA_BYTES", 64ul << 20);

    g.passthrough = env_is("CAPCXL_MALLOC", "off");
    if (g.passthrough)
        return;

    const char *dax = getenv("CAPCXL_DAX_PATH");

    if (!dax || !*dax)
        dax = "/dev/dax0.0";
    if (!env_is("CAPCXL_MALLOC", "dram")) {
        int fd = open(dax, O_RDWR);

        if (fd >= 0) {
            off_t end = lseek(fd, 0, SEEK_END);
            void *p;

            if (end > 0 && (size_t)end < want)
                want = (size_t)end;
            p = mmap(NULL, want, PROT_READ | PROT_WRITE, MAP_SHARED,
                     fd, 0);
            close(fd);
            if (p != MAP_FAILED) {
                g.arena_base = p;
                g.arena_size = want;
            }
        }
    }

    if (!g.arena_base) {
        void *p = mmap(NULL, want, PROT_READ | PROT_WRITE,
                       MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);

        if (p == MAP_FAILED)
            return;
        g.arena_base = p;
        g.arena_size = want;
    }

    atomic_store_explicit(&g.dpa_base,
                          (uint64_t)env_sz("CAPCXL_DPA_BASE", 0),
                          memory_order_release);

    g.initialized = 1;
}

/* All helpers below expect g.lock held where noted. */

static void *arena_take_pages_locked(size_t npages)
{
    capcxl_page_block_t **pp = &g.pages_free;

    while (*pp) {
        capcxl_page_block_t *b = *pp;

        if (b->npages == npages) {
            *pp = b->next;
            return (uint8_t *)b;
        }
        if (b->npages > npages) {
            /* split: keep the tail as a free block, hand out the head */
            capcxl_page_block_t *tail =
                (capcxl_page_block_t *)((uint8_t *)b +
                                        npages * PAGE_SIZE);

            tail->magic = CHUNK_MAGIC;
            tail->npages = (uint32_t)(b->npages - npages);
            tail->next = b->next;
            *pp = tail;
            return (uint8_t *)b;
        }
        pp = &b->next;
    }

    if (g.arena_bump + npages * PAGE_SIZE > g.arena_size)
        return NULL;
    uint8_t *p = g.arena_base + g.arena_bump;

    g.arena_bump += npages * PAGE_SIZE;
    return p;
}

static void arena_give_pages_locked(void *p, size_t npages)
{
    capcxl_page_block_t *b = p;

    b->magic = CHUNK_MAGIC;
    b->npages = (uint32_t)npages;
    b->next = g.pages_free;
    g.pages_free = b;
}

static void *chunk_setup(void *raw, size_t size, size_t npages,
                         uint32_t flags, uint32_t meta_idx, uint32_t lam)
{
    capcxl_chunk_header_t *h = raw;

    h->magic = CHUNK_MAGIC;
    h->flags = flags | (meta_idx << HDR_IDX_SHIFT) |
               ((lam & HDR_LAM_MASK) << HDR_LAM_SHIFT);
    h->size = size;
    h->npages = (uint32_t)npages;
    h->rsv = 0;
    h->block_base = (uint64_t)(uintptr_t)raw;
    return (uint8_t *)raw + sizeof(*h);
}

/* Returns NULL (caller continues untagged, or fails closed) when the
 * token budget is exhausted, the hash slot is taken, or the CEU
 * rejects the programming. */
static int object_dpa(void *pages, size_t size, uint64_t *first_page,
                      uint64_t *base, uint64_t *bound)
{
    uint64_t arena_off = (uint64_t)((uint8_t *)pages - g.arena_base);
    uint64_t dpa_base = atomic_load_explicit(&g.dpa_base,
                                             memory_order_acquire);

    if (arena_off > UINT64_MAX - dpa_base)
        return -1;
    *first_page = (dpa_base + arena_off) &
                  ~(uint64_t)(PAGE_SIZE - 1);
    *base = dpa_base + arena_off + sizeof(capcxl_chunk_header_t);
    if (size > UINT64_MAX - *base)
        return -1;
    *bound = *base + size;
    return 0;
}

static void release_object_hashes_locked(uint64_t first_page,
                                         uint64_t bound)
{
    uint64_t last_page = (bound - 1u) & ~(uint64_t)(PAGE_SIZE - 1u);

    for (uint64_t page = first_page;; page += PAGE_SIZE) {
        hash_release_locked(meta_hash(page));
        if (page == last_page)
            break;
    }
}

static void clear_object_meta_locked(uint64_t first_page, uint64_t bound)
{
    uint64_t last_page = (bound - 1u) & ~(uint64_t)(PAGE_SIZE - 1u);

    for (uint64_t page = first_page;; page += PAGE_SIZE) {
        __capcxl_hw_clear_meta(meta_hash(page));
        if (page == last_page)
            break;
    }
}

static void *tag_pages(void *pages, size_t size, size_t npages)
{
    uint8_t token = __capcxl_hw_token_alloc();
    uint64_t first_page, base, bound;
    uint64_t page;
    int rc = -1;

    if (!token || object_dpa(pages, size, &first_page, &base, &bound) != 0) {
        if (token)
            __capcxl_hw_token_free(token);
        return NULL;
    }

    uint64_t last_page = (bound - 1u) & ~(uint64_t)(PAGE_SIZE - 1u);
    for (page = first_page;; page += PAGE_SIZE) {
        if (hash_reserve_locked(meta_hash(page)) != 0)
            goto release_reserved;
        if (page == last_page)
            break;
    }

    uint32_t lam = (uint32_t)(token ^ __capcxl_hw_key());

    for (page = first_page;; page += PAGE_SIZE) {
        rc = __capcxl_hw_program_meta(meta_hash(page), page, base, bound,
                                      token, CAPCXL_PERM_RW);
        if (rc != 0)
            goto clear_programmed;
        if (page == last_page)
            break;
    }

    g.tagged_count++;
    return chunk_setup(pages, size, npages, HDR_TAGGED,
                       meta_hash(first_page), lam);

clear_programmed:
    clear_object_meta_locked(first_page, bound);
    release_object_hashes_locked(first_page, bound);
    __capcxl_hw_token_free(token);
    return NULL;

release_reserved:
    while (page != first_page) {
        page -= PAGE_SIZE;
        hash_release_locked(meta_hash(page));
    }
    __capcxl_hw_token_free(token);
    return NULL;
}

static void *eng_malloc_aligned(size_t n, size_t align)
{
    void *ret = NULL;

    if (!g.initialized)
        engine_init_locked();
    if (g.passthrough)
        return __libc_malloc(n);

    pthread_mutex_lock(&g.lock);
    if (n == 0)
        n = 1;

    if (n <= CLASS_MAX && align <= 16) {
        size_t sc = class_of(n);
        size_t csz = 16ul << sc;
        size_t stride = csz + sizeof(capcxl_chunk_header_t);
        void *raw = g.small_free[sc];

        if (raw) {
            g.small_free[sc] =
                (void *)(uintptr_t)((capcxl_chunk_header_t *)raw)
                    ->block_base;
        } else {
            raw = arena_take_pages_locked(SLAB_PAGES);
            if (raw) {
                for (size_t off = stride;
                     off + stride <= SLAB_PAGES * PAGE_SIZE;
                     off += stride) {
                    capcxl_chunk_header_t *slot =
                        (capcxl_chunk_header_t *)((uint8_t *)raw + off);

                    slot->block_base = (uint64_t)(uintptr_t)g.small_free[sc];
                    g.small_free[sc] = slot;
                }
            }
        }
        if (raw) {
            ret = chunk_setup(raw, n, 0, 0, 0, 0);
        } else {
            /* Arena too small even for a slab: libc fallback. */
            ret = fail_closed() ? NULL : __libc_malloc(n);
            if (!ret)
                errno = ENOMEM;
        }
        pthread_mutex_unlock(&g.lock);
        return ret;
    }

    /* page-granular path (also serves alignment > 16) */
    size_t need = n + sizeof(capcxl_chunk_header_t) + align;
    size_t npages = (need + PAGE_SIZE - 1) / PAGE_SIZE;
    uint8_t *pages = arena_take_pages_locked(npages);

    if (!pages) {
        /* Exhaustion: libc fallback (untagged) or fail closed. */
        ret = fail_closed() ? NULL : __libc_malloc(n);
        if (!ret)
            errno = ENOMEM;
        pthread_mutex_unlock(&g.lock);
        return ret;
    }

    if (hw_taggable() && align <= 16 &&
        n >= env_sz("CAPCXL_TAG_MIN", PAGE_SIZE)) {
        ret = tag_pages(pages, n, npages);
        if (ret) {
            pthread_mutex_unlock(&g.lock);
            return ret;
        }
        if (fail_closed()) {
            /* Tagging failed under fail-closed policy. */
            arena_give_pages_locked(pages, npages);
            errno = ENOMEM;
            pthread_mutex_unlock(&g.lock);
            return NULL;
        }
    }

    uint8_t *user = (uint8_t *)pages + sizeof(capcxl_chunk_header_t);

    if (align > 16) {
        uintptr_t aligned = ((uintptr_t)user + align - 1) &
                            ~(uintptr_t)(align - 1);

        user = (uint8_t *)aligned;
    }
    ret = chunk_setup(pages, n, npages, 0, 0, 0);
    /* Over-aligned interior pointer: re-home the header directly
     * below the user pointer so free() finds it. */
    if ((uint8_t *)ret != user) {
        capcxl_chunk_header_t *h = (capcxl_chunk_header_t *)pages;

        memmove((uint8_t *)user - sizeof(*h), h, sizeof(*h));
        ret = user;
    }
    pthread_mutex_unlock(&g.lock);
    return ret;
}

static void eng_free(void *p)
{
    capcxl_chunk_header_t *h;

    if (!p)
        return;

    if (!g.initialized)
        engine_init_locked();
    if (g.passthrough || !in_arena(p)) {
        /* predates the engine, came from the libc fallback, or was
         * allocated by ld.so/libc internals: never probe its header */
        __libc_free(p);
        return;
    }

    h = (capcxl_chunk_header_t *)((uint8_t *)p -
                                  sizeof(capcxl_chunk_header_t));

    if (h->magic == CHUNK_MAGIC_FREED) {
        /* double free: the object was already revoked/released */
        return;
    }
    if (h->magic != CHUNK_MAGIC) {
        __libc_free(p);
        return;
    }

    pthread_mutex_lock(&g.lock);
    h->magic = CHUNK_MAGIC_FREED;

    if (h->flags & HDR_TAGGED) {
        uint32_t lam = (h->flags >> HDR_LAM_SHIFT) & HDR_LAM_MASK;
        uint64_t first_page, base, bound;

        /* Clear the hardware reservation before any reuse. */
        if (object_dpa((void *)(uintptr_t)h->block_base, h->size,
                       &first_page, &base, &bound) == 0) {
            clear_object_meta_locked(first_page, bound);
            release_object_hashes_locked(first_page, bound);
        }
        __capcxl_hw_token_free((uint8_t)(lam ^ __capcxl_hw_key()));
        if (g.tagged_count)
            g.tagged_count--;
        arena_give_pages_locked((void *)(uintptr_t)h->block_base,
                                h->npages);
        pthread_mutex_unlock(&g.lock);
        return;
    }

    size_t n = h->size;

    if (n <= CLASS_MAX && h->npages == 0) {
        size_t sc = class_of(n);

        h->magic = CHUNK_MAGIC;
        h->block_base = (uint64_t)(uintptr_t)g.small_free[sc];
        g.small_free[sc] = h;
    } else {
        arena_give_pages_locked((void *)(uintptr_t)h->block_base,
                                h->npages ? h->npages : 1);
    }
    pthread_mutex_unlock(&g.lock);
}

static void *eng_realloc(void *p, size_t n)
{
    capcxl_chunk_header_t *h;

    if (!p)
        return eng_malloc_aligned(n, 16);
    if (n == 0) {
        eng_free(p);
        return eng_malloc_aligned(1, 16);
    }

    if (!g.initialized)
        engine_init_locked();
    if (g.passthrough || !in_arena(p))
        return __libc_realloc(p, n);

    h = (capcxl_chunk_header_t *)((uint8_t *)p -
                                  sizeof(capcxl_chunk_header_t));

    if (h->magic == CHUNK_MAGIC_FREED)
        return NULL;
    if (h->magic != CHUNK_MAGIC)
        return __libc_realloc(p, n);

    size_t old = h->size;

    if (h->flags & HDR_TAGGED) {
        /* Tagged objects always move: the CEU entry bounds are exact,
         * so neither growth nor shrink may keep stale bounds. */
    } else if (old <= CLASS_MAX && n <= CLASS_MAX &&
               class_of(old) == class_of(n)) {
        pthread_mutex_lock(&g.lock);
        h->size = n;
        pthread_mutex_unlock(&g.lock);
        return p;
    } else if (old > CLASS_MAX && n > old && h->npages > 0) {
        size_t new_np = (n + sizeof(capcxl_chunk_header_t) +
                         PAGE_SIZE - 1) / PAGE_SIZE;

        if (new_np <= h->npages) {
            pthread_mutex_lock(&g.lock);
            h->size = n;
            pthread_mutex_unlock(&g.lock);
            return p;
        }
    }

    void *np = eng_malloc_aligned(n, 16);

    if (!np)
        return NULL;
    memcpy(np, p, old < n ? old : n);
    eng_free(p);
    return np;
}

/* --- libc surface ---------------------------------------------------- */

void *malloc(size_t size) { return eng_malloc_aligned(size, 16); }

void *calloc(size_t nmemb, size_t size)
{
    size_t total;

    if (__builtin_mul_overflow(nmemb, size, &total)) {
        errno = ENOMEM;
        return NULL;
    }
    void *p = eng_malloc_aligned(total, 16);

    if (p)
        memset(p, 0, total);
    return p;
}

void *realloc(void *ptr, size_t size) { return eng_realloc(ptr, size); }

void free(void *ptr) { eng_free(ptr); }

void *aligned_alloc(size_t alignment, size_t size)
{
    if (!alignment || (alignment & (alignment - 1))) {
        errno = EINVAL;
        return NULL;
    }
    return eng_malloc_aligned(size, alignment);
}

int posix_memalign(void **memptr, size_t alignment, size_t size)
{
    if (!alignment || (alignment & (alignment - 1)) ||
        alignment % sizeof(void *))
        return EINVAL;
    void *p = eng_malloc_aligned(size, alignment);

    if (!p)
        return ENOMEM;
    *memptr = p;
    return 0;
}

void *memalign(size_t alignment, size_t size)
{
    return aligned_alloc(alignment ? alignment : sizeof(void *), size);
}

void *valloc(size_t size) { return eng_malloc_aligned(size, PAGE_SIZE); }

void *pvalloc(size_t size)
{
    size_t rounded = (size + PAGE_SIZE - 1) & ~(size_t)(PAGE_SIZE - 1);

    if (!rounded)
        rounded = PAGE_SIZE;
    return eng_malloc_aligned(rounded, PAGE_SIZE);
}

size_t malloc_usable_size(void *ptr)
{
    if (!ptr)
        return 0;
    if (!in_arena(ptr))
        return 0; /* libc-owned: glibc keeps this private */
    capcxl_chunk_header_t *h =
        (capcxl_chunk_header_t *)((uint8_t *)ptr -
                                  sizeof(capcxl_chunk_header_t));

    if (h->magic != CHUNK_MAGIC && h->magic != CHUNK_MAGIC_FREED)
        return 0;
    return h->size;
}

unsigned long capcxl_malloc_tagged_count(void)
{
    return g.tagged_count;
}

void __capcxl_malloc_set_dpa_base(uint64_t dpa_base)
{
    atomic_store_explicit(&g.dpa_base, dpa_base, memory_order_release);
}
