/* Read-only reconstruction of a failed memory-benchmark ring. It retains the
 * exact deterministic shuffle and prints bounded mismatch evidence. */
#define main benchmark_original_main
#include "capcxl_memory_bench.c"
#undef main

int main(int argc, char **argv)
{
        if (argc != 5) {
                fprintf(stderr, "Usage: %s /dev/daxN.M BYTES SEED JOURNAL\n", argv[0]);
                return 2;
        }
        bytes = number(argv[2]); words = bytes / 8; lines = bytes / 64;
        uint64_t state = number(argv[3]);
        if (bytes < 4096 || bytes > UINT64_C(0x800000000) || bytes % 2097152)
                fail("invalid aligned extent");
        journal = fopen(argv[4], "wx");
        if (!journal) fail("create journal");
        int fd = open(argv[1], O_RDONLY | O_CLOEXEC | O_NOFOLLOW);
        struct stat st;
        if (fd < 0 || fstat(fd, &st) || !S_ISCHR(st.st_mode) || flock(fd, LOCK_EX | LOCK_NB))
                fail("exclusive read-only DAX access");
        event("INTENT_READONLY_MAP");
        memory = mmap(NULL, bytes, PROT_READ, MAP_SHARED, fd, 0);
        if (memory == MAP_FAILED) fail("read-only mmap");
        uint32_t *order = malloc(lines * sizeof(*order));
        if (!order) fail("allocate permutation");
        for (size_t i = 0; i < lines; i++) order[i] = i;
        event("INTENT_RECONSTRUCT_SHUFFLE");
        for (size_t i = lines - 1; i > 0; i--) {
                size_t j = bounded_random(&state, i + 1);
                uint32_t t = order[i]; order[i] = order[j]; order[j] = t;
        }
        event("INTENT_READONLY_AUDIT");
        unsigned errors = 0;
        for (size_t i = 0; i < lines; i++) {
                size_t word = (size_t)order[i] * 8;
                uint64_t expected = (uint64_t)order[(i + 1) % lines] * 8;
                uint64_t actual = memory[word];
                if (actual == expected) continue;
                printf("{\"event\":\"RING_MISMATCH\",\"permutation_index\":%zu,\"byte_offset\":%zu,"
                       "\"expected\":%" PRIu64 ",\"actual\":%" PRIu64 ",\"line\":[", i, word*8, expected, actual);
                for (unsigned w = 0; w < 8; w++) printf("%s%" PRIu64, w ? "," : "", memory[word+w]);
                _mm_clflush((const void *)(memory + word)); _mm_mfence();
                printf("],\"after_flush\":%" PRIu64 "}\n", memory[word]);
                fflush(stdout);
                if (++errors == 16) break;
        }
        event(errors ? "RING_AUDIT_FAILED" : "RING_AUDIT_PASS");
        free(order); munmap((void *)memory, bytes); close(fd); fclose(journal);
        return errors ? 1 : 0;
}
