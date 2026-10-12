#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <immintrin.h>
#include <inttypes.h>
#include <pthread.h>
#include <sched.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

/* Run only through run_guarded.py on the accepted idle DAX device. */
static uint64_t *memory;
static size_t bytes = 512ul << 20;
static pthread_barrier_t barrier;
struct job { unsigned index, threads; uint64_t sum; };

static void check(int ok, const char *what) {
    if (!ok) { fprintf(stderr, "%s: errno=%d\n", what, errno); exit(1); }
}
static uint64_t now(void) {
    struct timespec t;
    check(!clock_gettime(CLOCK_MONOTONIC_RAW, &t), "clock");
    return (uint64_t)t.tv_sec*1000000000+t.tv_nsec;
}
static void *reader(void *ptr) {
    struct job *j=ptr;
    cpu_set_t mask;
    CPU_ZERO(&mask); CPU_SET(2+j->index,&mask);
    check(!pthread_setaffinity_np(pthread_self(),sizeof(mask),&mask),"affinity");
    size_t words=bytes/8, begin=words*j->index/j->threads, end=words*(j->index+1)/j->threads;
    __m256i a=_mm256_setzero_si256(), b=a, c=a, d=a;
    pthread_barrier_wait(&barrier);
    for (size_t i=begin;i<end;i+=16) {
        a=_mm256_add_epi64(a,_mm256_load_si256((__m256i *)(memory+i)));
        b=_mm256_add_epi64(b,_mm256_load_si256((__m256i *)(memory+i+4)));
        c=_mm256_add_epi64(c,_mm256_load_si256((__m256i *)(memory+i+8)));
        d=_mm256_add_epi64(d,_mm256_load_si256((__m256i *)(memory+i+12)));
    }
    uint64_t lanes[4];
    _mm256_storeu_si256((__m256i *)lanes,_mm256_add_epi64(_mm256_add_epi64(a,b),_mm256_add_epi64(c,d)));
    j->sum=lanes[0]+lanes[1]+lanes[2]+lanes[3];
    return NULL;
}
int main(void) {
    const char *backend=getenv("CAPCXL_BACKEND");
    check(backend && !strcmp(backend,"dax"),"DAX guarded launcher required");
    for (unsigned tier=0;tier<2;tier++) {
        int fd=tier ? open("/dev/dax0.0",O_RDWR|O_CLOEXEC) : -1;
        check(!tier || fd>=0,"open DAX");
        memory=mmap(NULL,bytes,PROT_READ|PROT_WRITE,
                    tier ? MAP_SHARED : MAP_PRIVATE|MAP_ANONYMOUS,fd,0);
        check(memory!=MAP_FAILED,"map");
        for (size_t i=0;i<bytes/8;i++) memory[i]=1;
        for (unsigned n=1;n<=8;n*=2) for (unsigned rep=0;rep<3;rep++) {
            for (size_t i=0;i<bytes;i+=64) _mm_clflush((char *)memory+i);
            _mm_mfence();
            pthread_t th[8]; struct job jobs[8];
            check(!pthread_barrier_init(&barrier,NULL,n+1),"barrier");
            for (unsigned i=0;i<n;i++) {
                jobs[i]=(struct job){.index=i,.threads=n,.sum=0};
                check(!pthread_create(th+i,NULL,reader,jobs+i),"pthread_create");
            }
            uint64_t start=now(), sum=0;
            pthread_barrier_wait(&barrier);
            for (unsigned i=0;i<n;i++) { check(!pthread_join(th[i],NULL),"join"); sum+=jobs[i].sum; }
            uint64_t elapsed=now()-start;
            check(sum==bytes/8,"read checksum");
            pthread_barrier_destroy(&barrier);
            printf("{\"tier\":\"%s\",\"threads\":%u,\"repeat\":%u,\"bytes\":%zu,\"ns\":%" PRIu64 ",\"GB_s\":%.9f,\"checksum\":%" PRIu64 "}\n",
                   tier ? "dax" : "dram",n,rep,bytes,elapsed,(double)bytes/elapsed,sum);
            fflush(stdout);
        }
        check(!munmap(memory,bytes),"unmap"); if(fd>=0)close(fd);
    }
    return 0;
}
