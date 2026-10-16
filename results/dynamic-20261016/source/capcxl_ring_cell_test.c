/* Targeted destructive follow-up after a retained pointer-ring mismatch. */
#define main benchmark_original_main
#include "capcxl_memory_bench.c"
#undef main

int main(int argc, char **argv)
{
        if (argc != 6) {
                fprintf(stderr, "Usage: %s /dev/daxN.M BYTES OFFSET PASSES JOURNAL\n", argv[0]);
                return 2;
        }
        bytes=number(argv[2]); words=bytes/8;
        size_t offset=number(argv[3]), passes=number(argv[4]);
        if (bytes > UINT64_C(0x800000000) || bytes%2097152 || offset%64 ||
            offset < 4096 || offset+4096 > bytes || !passes || passes > 100000)
                fail("invalid cell-test extent");
        int fd=open(argv[1],O_RDWR|O_CLOEXEC|O_NOFOLLOW);
        struct stat st;
        if(fd<0 || fstat(fd,&st) || !S_ISCHR(st.st_mode) || flock(fd,LOCK_EX|LOCK_NB))
                fail("exclusive DAX open");
        journal=fopen(argv[5],"wx"); if(!journal) fail("journal");
        memory=mmap(NULL,bytes,PROT_READ|PROT_WRITE,MAP_SHARED,fd,0);
        if(memory==MAP_FAILED) fail("mmap");
        event("INTENT_TARGETED_CELL_TEST");
        uint64_t expected[1024], seed=UINT64_C(20261016);
        size_t start=(offset-4096)/8;
        for(iteration=0;iteration<passes;iteration++) {
                for(size_t i=0;i<1024;i++) {
                        uint64_t v;
                        if(iteration<64) v=UINT64_C(1)<<iteration;
                        else if(iteration<128) v=~(UINT64_C(1)<<(iteration-64));
                        else v=random64(&seed);
                        expected[i]=v; memory[start+i]=v;
                }
                _mm_mfence();
                for(size_t i=0;i<1024;i+=8) _mm_clflush((const void *)(memory+start+i));
                _mm_mfence();
                for(size_t i=0;i<1024;i++) if(memory[start+i]!=expected[i]) {
                        fprintf(stderr,"CELL_MISMATCH iteration=%u offset=%zu expected=%" PRIu64 " actual=%" PRIu64 "\n",
                                iteration,(start+i)*8,expected[i],memory[start+i]);
                        event("CELL_MISMATCH"); return 1;
                }
        }
        event("TARGETED_CELL_PASS");
        printf("TARGETED_CELL_PASS begin=%zu end=%zu passes=%zu checked_bytes=%zu\n",
               start*8,(start+1024)*8,passes,passes*8192);
        munmap((void *)memory,bytes); close(fd); fclose(journal); return 0;
}
