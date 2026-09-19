/* SPDX-License-Identifier: MIT */
/*
 * Host-side ABI conformance suite for the CapCXL malloc engine.
 * Runs with no FPGA: CAPCXL_MMIO points at a regular file standing in
 * for the CEU BAR so MMIO doorbell traffic is observable, and the
 * arena falls back to anonymous memory (CAPCXL_FAKE_HDM=1 keeps the
 * tag path exercised end to end).
 *
 * Build: make -C sw/runtime test_capcxl_malloc
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#include "capcxl_malloc.h"
#include "capcxl_runtime.h"

static int failures;
static int checks;
static char bar_path[64];
static char lock_name[96];
static uint8_t *bar_map;

#define CHECK(cond) do {						\
	checks++;							\
	if (!(cond)) {							\
		printf("FAIL %s:%d: %s\n", __FILE__, __LINE__, #cond);	\
		failures++;						\
	}								\
} while (0)

/* write()-based output: printf may malloc, which would break the
 * env-ordering guarantees under test. */
static void out(const char *s)
{
	(void)!write(STDOUT_FILENO, s, strlen(s));
}

/* Same function as the RTL and the engine: XOR-fold of the 4KB page
 * number down to 12 bits. */
static uint32_t meta_hash(uint64_t addr)
{
	return (uint32_t)(((addr >> 12) ^ (addr >> 24) ^ (addr >> 36)) &
			  0xfffu);
}

static uint64_t bar_read(uint32_t off)
{
	uint64_t v;

	memcpy(&v, bar_map + off, sizeof(v));
	return v;
}

static void test_malloc_zero(void)
{
	void *a = malloc(0);
	void *b = malloc(0);

	CHECK(a != NULL);
	CHECK(b != NULL);
	CHECK(a != b);
	free(a);
	free(b);
}

static void test_alignment(void)
{
	for (size_t n = 1; n <= 64; n++) {
		void *p = malloc(n);

		CHECK(p != NULL);
		CHECK(((uintptr_t)p & 0xfu) == 0);
		memset(p, 0x5a, n);
		free(p);
	}
}

static void test_usable_size(void)
{
	void *p = malloc(37);

	CHECK(p != NULL);
	CHECK(malloc_usable_size(p) >= 37);
	free(p);
}

static void test_calloc_zeroing(void)
{
	unsigned char *p = calloc(16, 16);

	CHECK(p != NULL);
	for (int i = 0; i < 256; i++)
		CHECK(p[i] == 0);
	free(p);
}

static void test_calloc_overflow(void)
{
	errno = 0;
	void *p = calloc(SIZE_MAX / 2, 4);

	CHECK(p == NULL);
	CHECK(errno == ENOMEM);
}

static void test_realloc_matrix(void)
{
	unsigned char *p = malloc(32);

	CHECK(p != NULL);
	memset(p, 0x11, 32);

	p = realloc(p, 64);
	CHECK(p != NULL);
	CHECK(malloc_usable_size(p) >= 64);
	for (int i = 0; i < 32; i++)
		CHECK(p[i] == 0x11);

	p = realloc(p, 8);
	CHECK(p != NULL);
	for (int i = 0; i < 8; i++)
		CHECK(p[i] == 0x11);

	/* realloc(p, 0) frees and returns a unique pointer (glibc). */
	void *q = realloc(p, 0);
	CHECK(q != NULL);
	free(q);

	/* realloc(NULL, n) == malloc(n). */
	void *r = realloc(NULL, 100);
	CHECK(r != NULL);
	free(r);
}

static void test_free_null(void)
{
	free(NULL);
	CHECK(1);
}

static void test_double_free_detected(void)
{
	void *p = malloc(48);

	CHECK(p != NULL);
	free(p);
	free(p); /* must not crash and must not corrupt the free list */

	void *a = malloc(48);
	void *b = malloc(48);

	CHECK(a != NULL);
	CHECK(b != NULL);
	CHECK(a != b);
	free(a);
	free(b);
}

static void test_aligned_family(void)
{
	for (size_t align = 16; align <= 4096; align <<= 1) {
		void *p = aligned_alloc(align, 100);

		CHECK(p != NULL);
		CHECK(((uintptr_t)p & (align - 1)) == 0);
		free(p);
	}

	void *q = NULL;

	CHECK(posix_memalign(&q, 64, 333) == 0);
	CHECK(q != NULL);
	CHECK(((uintptr_t)q & 63u) == 0);
	free(q);

	CHECK(posix_memalign(&q, 0, 8) == EINVAL);

	void *m = memalign(128, 77);

	CHECK(m != NULL);
	CHECK(((uintptr_t)m & 127u) == 0);
	free(m);

	void *v = valloc(99);

	CHECK(v != NULL);
	CHECK(((uintptr_t)v & 4095u) == 0);
	free(v);

	void *pv = pvalloc(99);

	CHECK(pv != NULL);
	CHECK(((uintptr_t)pv & 4095u) == 0);
	CHECK(malloc_usable_size(pv) >= 4096);
	free(pv);
}

static void test_exhaustion_falls_back_to_libc(void)
{
	/* A request far larger than the configured arena (whatever its
	 * size) must still succeed via the libc fallback. */
	size_t huge = 256UL << 20;
	void *big = malloc(huge);

	CHECK(big != NULL);
	memset(big, 1, huge);
	free(big);
}

static void test_meta_doorbell_sequence(void)
{
	/* A tagged allocation (8KB > CAPCXL_TAG_MIN) must program its CEU
	 * metadata entry before returning, and free must clear it. The
	 * fake BAR is a plain file, so the last doorbell values are
	 * directly observable. */
	uint8_t *p = malloc(8192);

	CHECK(p != NULL);
	memset(p, 7, 8192);

	uint64_t dpa_base = 0x10000000ull;
	uint64_t last_page = bar_read(0x0300u);
	uint32_t idx = meta_hash(last_page);
	uint64_t ctrl = bar_read(0x0318u); /* last MMIO_META_CTRL write */

	CHECK((ctrl >> 15 & 1u) == 1);         /* valid */
	CHECK((ctrl & 0xfffu) == idx);         /* our hash slot */
	CHECK((ctrl >> 24 & 0x3fu) != 0);      /* non-zero token */
	CHECK(bar_read(0x0308u) >= dpa_base);       /* DPA, never process VA */
	CHECK(bar_read(0x0308u) < dpa_base + (16u << 20));
	CHECK(bar_read(0x0308u) != (uintptr_t)p);
	CHECK(bar_read(0x0310u) == bar_read(0x0308u) + 8192);
	CHECK(last_page >= dpa_base);

	unsigned long tagged_before = capcxl_malloc_tagged_count();

	free(p);

	ctrl = bar_read(0x0318u);
	CHECK((ctrl >> 15 & 1u) == 0);         /* cleared */
	CHECK(capcxl_malloc_tagged_count() == tagged_before - 1);
}

static void test_interposition_smoke(void)
{
	/* strdup allocates through the linked engine here, and through
	 * the interposed malloc under LD_PRELOAD (preload_smoke.sh). */
	char *d = strdup("capcxl");

	CHECK(d != NULL);
	CHECK(strcmp(d, "capcxl") == 0);
	free(d);
}

int main(void)
{
	/* Wire the environment before any allocation happens. */
	int fd = -1;

	snprintf(bar_path, sizeof(bar_path), "/tmp/capcxl-test-bar-%ld",
		 (long)getpid());
	fd = open(bar_path, O_CREAT | O_RDWR | O_TRUNC, 0600);
	if (fd >= 0) {
		struct stat st;
		if (fstat(fd, &st) == 0)
			snprintf(lock_name, sizeof(lock_name),
				 "/shm-ceu-%llx-%llx",
				 (unsigned long long)st.st_dev,
				 (unsigned long long)st.st_ino);
		if (ftruncate(fd, 64 * 1024) == 0) {
			setenv("CAPCXL_MMIO", bar_path, 1);
			bar_map = mmap(NULL, 64 * 1024,
				       PROT_READ | PROT_WRITE, MAP_SHARED,
				       fd, 0);
			CHECK(bar_map != MAP_FAILED);
		}
		close(fd);
	}
	setenv("CAPCXL_DEBUG", "1", 1);
	setenv("CAPCXL_FAKE_HDM", "1", 1);	/* tag fallback arena */
	setenv("CAPCXL_ARENA_BYTES", "16777216", 1);
	setenv("CAPCXL_DPA_BASE", "0x10000000", 1);
	setenv("CAPCXL_TAG_MIN", "4096", 1);

	/* The load-time constructor already initialized the runtime
	 * without the fake BAR; reset so init picks up the env above. */
	__capcxl_runtime_fini();

	/* Unbuffered stdout: the first buffered printf would allocate an
	 * 8KB stdio buffer through the engine, tagging it and racing the
	 * doorbell observations below. */
	setvbuf(stdout, NULL, _IONBF, 0);

	if (__capcxl_runtime_init() != 0) {
		out("runtime init failed\n");
		return 2;
	}
	CHECK(bar_read(0x0328u) == 1); /* stale metadata flushed at attach */

	test_malloc_zero();
	test_alignment();
	test_usable_size();
	test_calloc_zeroing();
	test_calloc_overflow();
	test_realloc_matrix();
	test_free_null();
	test_double_free_detected();
	test_aligned_family();
	test_exhaustion_falls_back_to_libc();
	test_meta_doorbell_sequence();
	test_interposition_smoke();

	if (failures) {
		printf("%d/%d checks FAILED\n", failures, checks);
		return 1;
	}
	if (lock_name[0])
		shm_unlink(lock_name);
	printf("PASS: capcxl_malloc (%d checks)\n", checks);
	return 0;
}
