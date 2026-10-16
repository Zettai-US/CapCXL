/* SPDX-License-Identifier: GPL-2.0-only */
/* Destructive storage preflight on ABI 2 ONLY. No hardware CEU claim. */
#define main benchmark_original_main
#include "capcxl_memory_bench.c"
#undef main

#define RAW_BYTES UINT64_C(34359738368)
#define PAYLOAD_BYTES UINT64_C(33317453824)
#define OBJECT_COUNT UINT64_C(32536576)

static __uint128_t descriptor(uint64_t object, unsigned pattern)
{
        uint64_t state = object ^ ((uint64_t)pattern << 40) ^ UINT64_C(20261016);
        uint64_t random = random64(&state);
        unsigned valid=1, rights=3, host=1, lower=0, upper=1024, generation=1;
        if (pattern) {
                valid=random&1; rights=(random>>1)&3; host=(random>>3)&65535;
                lower=((random>>19)&7)*64; upper=lower+(((random>>22)&7)+1)*64;
                generation=(uint32_t)(random64(&state));
        }
        __uint128_t record=(__uint128_t)object | (__uint128_t)valid<<25 |
                (__uint128_t)rights<<26 | (__uint128_t)host<<28 |
                (__uint128_t)lower<<44 | (__uint128_t)upper<<54 | (__uint128_t)generation<<65;
        uint32_t crc=0;
        for (int bit=96;bit>=0;bit--) {
                unsigned feedback=(crc>>30) ^ (unsigned)((record>>bit)&1);
                crc=(crc<<1)&UINT32_C(0x7fffffff);
                if (feedback) crc^=UINT32_C(0x04c11db7);
        }
        return record | (__uint128_t)crc<<97;
}

int main(int argc,char **argv)
{
        if (argc!=4 || (strcmp(argv[1],"--dram") && strcmp(argv[1],"/dev/dax0.0"))) {
                fprintf(stderr,"Usage: %s --dram|/dev/dax0.0 PASSES JOURNAL\n",argv[0]);return 2;
        }
        uint64_t requested=number(argv[2]);
        if (!requested || requested>8) fail("passes must be 1..8");
        unsigned passes=(unsigned)requested;
        if ((uint64_t)(descriptor(0,0)>>64)!=UINT64_C(0xc6ef689400000003) ||
            (uint64_t)(descriptor(1,0)>>64)!=UINT64_C(0xcf6d53fa00000003) ||
            (uint64_t)(descriptor(OBJECT_COUNT-1,0)>>64)!=UINT64_C(0x58813cba00000003))
                fail("independent CRC vectors");
        bool dram=!strcmp(argv[1],"--dram");
        int fd=-1;
        if (!dram) {
                char state[2048];
                FILE *f=fopen("/sys/bus/pci/devices/0000:3b:00.0/ceu_check","r");
                if (!f || !fgets(state,sizeof(state),f)) fail("current CEU audit");
                fclose(f);
                if (!strstr(state,"\"abi\":2") || !strstr(state,"\"scope\":\"context_range\"") ||
                    !strstr(state,"\"state\":\"ready\"") || !strstr(state,"\"bytes\":34359738368"))
                        fail("storage preflight requires ready raw-32-GiB ABI 2; never run on ABI 3");
                fd=open(argv[1],O_RDWR|O_CLOEXEC|O_NOFOLLOW);
                struct stat st;
                if(fd<0 || fstat(fd,&st) || !S_ISCHR(st.st_mode) || flock(fd,LOCK_EX|LOCK_NB))
                        fail("exclusive DAX open");
        }
        bytes=RAW_BYTES; words=bytes/8;
        journal=fopen(argv[3],"wx");if(!journal) fail("journal");
        signal(SIGBUS,fatal_signal);signal(SIGSEGV,fatal_signal);
        event("INTENT_METADATA_STORAGE_MAP");
        memory=mmap(NULL,bytes,PROT_READ|PROT_WRITE,dram ? MAP_PRIVATE|MAP_ANONYMOUS : MAP_SHARED,fd,0);
        if(memory==MAP_FAILED) fail("mmap");
        const size_t start=PAYLOAD_BYTES/8, length=OBJECT_COUNT*4;
        for(iteration=0;iteration<passes;iteration++) {
                event("INTENT_METADATA_PATTERN_WRITE");
                for(uint64_t object=0;object<OBJECT_COUNT;object++) {
                        __uint128_t value=descriptor(object,iteration);
                        size_t word=start+(object/4)*16+(object%4)*2;
                        for(unsigned stripe=0;stripe<2;stripe++) {
                                memory[word+stripe*8]=(uint64_t)value;
                                memory[word+stripe*8+1]=(uint64_t)(value>>64);
                        }
                }
                _mm_mfence();
                for(size_t i=0;i<length;i+=8) _mm_clflush((const void *)(memory+start+i));
                _mm_mfence();
                event("INTENT_METADATA_PATTERN_READBACK");
                for(uint64_t object=0;object<OBJECT_COUNT;object++) {
                        __uint128_t value=descriptor(object,iteration);
                        size_t word=start+(object/4)*16+(object%4)*2;
                        for(unsigned stripe=0;stripe<2;stripe++) for(unsigned part=0;part<2;part++) {
                                uint64_t expected=(uint64_t)(value>>(part*64));
                                uint64_t actual=memory[word+stripe*8+part];
                                if(actual!=expected) {
                                        fprintf(stderr,"METADATA_STORAGE_MISMATCH pattern=%u object=%" PRIu64
                                                " stripe=%u offset=%zu expected=%" PRIu64 " actual=%" PRIu64 "\n",
                                                iteration,object,stripe,(word+stripe*8+part)*8,expected,actual);
                                        event("METADATA_STORAGE_FAILED");return 1;
                                }
                        }
                }
                event("METADATA_PATTERN_PASS");
        }
        event("METADATA_STORAGE_PASS");
        printf("{\"passed\":true,\"hardware\":%s,\"raw_bytes\":%" PRIu64
               ",\"begin\":%" PRIu64 ",\"end\":%" PRIu64 ",\"records_per_replica\":%" PRIu64
               ",\"replicas\":2,\"passes\":%u,\"checked_bytes\":%" PRIu64
               ",\"scope\":\"Backing-store patterns only; no object-CEU hardware execution\"}\n",
               dram ? "false" : "true",RAW_BYTES,PAYLOAD_BYTES,PAYLOAD_BYTES+OBJECT_COUNT*32,
               OBJECT_COUNT,passes,OBJECT_COUNT*32*passes);
        munmap((void *)memory,bytes);if(fd>=0)close(fd);fclose(journal);return 0;
}
